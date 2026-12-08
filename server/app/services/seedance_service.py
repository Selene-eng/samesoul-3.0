from __future__ import annotations

from datetime import datetime, timezone
from uuid import uuid4
import json
import threading
import time
from urllib.parse import quote
from typing import Any
import httpx
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.core.config import settings
from app.core.database import SessionLocal
from app.models.entities import GeneratedMediaRecord, VideoGenerationTaskRecord
from app.schemas.api_schemas import GeneratedMediaSchema, VideoTaskResponseSchema
from app.services.seedance_validator import SeedanceValidationError, normalize_seedance_payload

_ACTIVE_POLLERS: set[str] = set()
_POLLER_LOCK = threading.Lock()
_CANCEL_LOCK = threading.Lock()


class VideoTaskCancellationError(RuntimeError):
    pass


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def resolve_ark_api_key(override_key: str | None = None) -> str:
    return (override_key or settings.ark_api_key or "").strip()


def _friendly_ark_error(raw_err: str) -> str:
    lower = raw_err.lower()
    if any(k in lower for k in ("unexpected_eof", "ssl:", "ssl handshake", "connection reset", "connection refused")):
        return "连接视频服务时中断，未能取得任务编号。请稍后重试；如果持续出现，请检查本机网络或代理。"
    if any(k in raw_err for k in ("人脸", "肖像")) or any(k in lower for k in ("portrait", "face")):
        return "火山方舟合规限制：Seedance 2.5/2.0 不支持直接上传未授权真人人脸参考图或视频，请改用虚拟形象、风景器物图或纯文本提示词。"
    if any(k in lower for k in ("modelnotopen", "notactivated", "not open")):
        return f"当前账号尚未在火山方舟控制台开通该 Seedance 模型服务（原始返回：{raw_err[:140]}）。"
    if any(k in lower for k in ("overdue", "insufficient", "balance", "arrears")):
        return f"火山方舟账户余额或专属资源包不足（需余额 > 200 元或开通资源包，原始返回：{raw_err[:140]}）。"
    return raw_err[:260]


def _ark_http_client(timeout: float = 20.0) -> httpx.Client:
    """直连服务；只在建连失败时重试一次，不重试已发送的生成请求。"""
    return httpx.Client(timeout=timeout, follow_redirects=True, trust_env=False,
                        transport=httpx.HTTPTransport(retries=1, trust_env=False))


def _download_to_media_store(url: str, subdir: str, filename: str) -> str | None:
    if not url or not url.startswith(("http://", "https://")):
        return None
    target_path = settings.media_store_dir / subdir / filename
    try:
        with _ark_http_client(timeout=25.0) as client:
            resp = client.get(url)
            resp.raise_for_status()
            target_path.write_bytes(resp.content)
        base = settings.public_server_base_url.rstrip("/")
        return f"{base}/media/{subdir}/{filename}"
    except Exception:
        return None


def _background_cache_media_files(local_task_id: str, remote_vid: str | None, remote_lf: str | None, ext: str) -> None:
    local_vid = _download_to_media_store(remote_vid, "videos", f"{local_task_id}.{ext}") if remote_vid else None
    local_lf = _download_to_media_store(remote_lf, "frames", f"{local_task_id}.jpg") if remote_lf else None
    if not local_vid and not local_lf:
        return
    with SessionLocal() as db:
        rec = db.get(VideoGenerationTaskRecord, local_task_id)
        if rec is None:
            return
        if local_vid:
            rec.video_url = local_vid
        if local_lf:
            rec.last_frame_url = local_lf
        if rec.media_id:
            mrec = db.get(GeneratedMediaRecord, rec.media_id)
            if mrec is not None:
                if local_vid:
                    mrec.network_url = local_vid
                if local_lf:
                    mrec.last_frame_url = local_lf
        db.commit()


def _sync_ark_task_dict_to_db(
    db: Session,
    task_rec: VideoGenerationTaskRecord,
    ark_data: dict[str, Any],
) -> None:
    status = str(ark_data.get("status") or task_rec.status).lower()
    if task_rec.status == "cancelled" and status in ("queued", "running"):
        return  # 取消确认后，忽略并发轮询先发后到的旧状态。
    task_rec.status = status
    task_rec.updated_at = _utc_now()

    if ark_data.get("duration") is not None:
        try:
            d_val = int(ark_data["duration"])
            if d_val > 0:
                task_rec.duration = d_val
        except (TypeError, ValueError):
            pass

    if ark_data.get("ratio"):
        task_rec.ratio = str(ark_data["ratio"])
    if ark_data.get("resolution"):
        task_rec.resolution = str(ark_data["resolution"])

    usage = ark_data.get("usage") or {}
    if isinstance(usage, dict) and usage.get("completion_tokens"):
        task_rec.completion_tokens = int(usage["completion_tokens"])

    media_rec = db.get(GeneratedMediaRecord, task_rec.media_id) if task_rec.media_id else None

    if status == "succeeded":
        content_obj = ark_data.get("content") or {}
        remote_vid = content_obj.get("video_url") or content_obj.get("file_url")
        remote_lf = content_obj.get("last_frame_url")
        if not remote_vid or not str(remote_vid).startswith(("https://", "http://")):
            task_rec.status = "failed"
            task_rec.error_message = "视频服务返回完成，但未提供可播放的视频地址。"
            if media_rec is not None:
                media_rec.status = "failed"
                media_rec.error_message = task_rec.error_message
            db.commit()
            return
        need_bg_cache = False
        ext = "mov" if task_rec.output_format == "mov" else "mp4"
        if remote_vid:
            task_rec.remote_video_url = str(remote_vid)
            if not (task_rec.video_url and task_rec.video_url.startswith(settings.public_server_base_url)):
                task_rec.video_url = str(remote_vid)
                need_bg_cache = True
        if remote_lf and not (task_rec.last_frame_url and task_rec.last_frame_url.startswith(settings.public_server_base_url)):
            task_rec.last_frame_url = str(remote_lf)
            need_bg_cache = True

        if media_rec is not None:
            media_rec.status = "succeeded"
            media_rec.network_url = task_rec.video_url
            media_rec.last_frame_url = task_rec.last_frame_url
            media_rec.duration_seconds = max(1, task_rec.duration)
            media_rec.ratio = task_rec.ratio
            media_rec.resolution = task_rec.resolution
            media_rec.created_label = (
                "刚刚 · Seedance 样片" if task_rec.is_draft else "刚刚 · Seedance 2.5 生成"
            )
        db.commit()
        if need_bg_cache:
            threading.Thread(
                target=_background_cache_media_files,
                args=(task_rec.id, str(remote_vid) if remote_vid else None, str(remote_lf) if remote_lf else None, ext),
                daemon=True,
            ).start()
        return
    elif status == "cancelled":
        if media_rec is not None:
            media_rec.status = "cancelled"
            media_rec.created_label = "已取消排队"
    elif status in ("failed", "expired"):
        err_obj = ark_data.get("error")
        err_str = (
            f"{err_obj.get('code', '')}: {err_obj.get('message', '')}"
            if isinstance(err_obj, dict)
            else str(err_obj or f"任务状态：{status}")
        )
        friendly = _friendly_ark_error(err_str)
        task_rec.error_message = friendly
        if media_rec is not None:
            media_rec.status = status
            media_rec.error_message = friendly
    else:
        if media_rec is not None:
            media_rec.status = status

    db.commit()


def _poll_ark_video_task_worker(local_task_id: str, ark_task_id: str, api_key: str) -> None:
    try:
        url = f"{settings.ark_base_url.rstrip('/')}/contents/generations/tasks/{ark_task_id}"
        headers = {"Authorization": f"Bearer {api_key}"}
        deadline = time.monotonic() + 25 * 60
        attempt = 0

        while time.monotonic() < deadline:
            attempt += 1
            sleep_sec = 4.0 if attempt <= 8 else 7.0
            time.sleep(sleep_sec)
            try:
                with _ark_http_client(timeout=15.0) as client:
                    resp = client.get(url, headers=headers)
                    if resp.status_code >= 400:
                        continue
                    ark_data = resp.json()
            except Exception:
                continue

            with SessionLocal() as db:
                rec = db.get(VideoGenerationTaskRecord, local_task_id)
                if rec is None:
                    return
                _sync_ark_task_dict_to_db(db, rec, ark_data)
                if rec.status in ("succeeded", "failed", "expired", "cancelled"):
                    return
    finally:
        with _POLLER_LOCK:
            _ACTIVE_POLLERS.discard(local_task_id)


def _ensure_background_poller(local_task_id: str, ark_task_id: str, api_key: str) -> None:
    if not ark_task_id or not api_key:
        return
    with _POLLER_LOCK:
        if local_task_id in _ACTIVE_POLLERS:
            return
        _ACTIVE_POLLERS.add(local_task_id)
    t = threading.Thread(
        target=_poll_ark_video_task_worker,
        args=(local_task_id, ark_task_id, api_key),
        daemon=True,
        name=f"seedance-poll-{local_task_id}",
    )
    t.start()


def task_record_to_schema(rec: VideoGenerationTaskRecord) -> VideoTaskResponseSchema:
    return VideoTaskResponseSchema(
        task_id=rec.id,
        ark_task_id=rec.ark_task_id,
        media_id=rec.media_id,
        model=rec.model,
        task_mode=rec.task_mode,
        status=rec.status,
        prompt=rec.prompt,
        video_url=rec.video_url,
        last_frame_url=rec.last_frame_url,
        duration=rec.duration,
        ratio=rec.ratio,
        resolution=rec.resolution,
        output_format=rec.output_format,
        generate_audio=rec.generate_audio,
        is_draft=rec.is_draft,
        completion_tokens=rec.completion_tokens,
        error_message=rec.error_message,
    )


def media_record_to_schema(rec: GeneratedMediaRecord) -> GeneratedMediaSchema:
    return GeneratedMediaSchema(
        id=rec.id,
        is_video=rec.is_video,
        title=rec.title,
        prompt=rec.prompt,
        art_preset=rec.art_preset,
        created_time=rec.created_label,
        duration_seconds=rec.duration_seconds,
        network_url=rec.network_url,
        last_frame_url=rec.last_frame_url,
        task_id=rec.task_id,
        ark_task_id=rec.ark_task_id,
        status=rec.status or "succeeded",
        is_draft=bool(rec.is_draft),
        has_audio=bool(rec.has_audio),
        ratio=rec.ratio,
        resolution=rec.resolution,
        error_message=rec.error_message,
    )


def submit_seedance_video_task(
    db: Session,
    *,
    session_id: str = "main",
    prompt: str = "",
    art_preset: str = "empress_heroine",
    requested_model: str | None = None,
    first_frame_url: str | None = None,
    last_frame_url: str | None = None,
    reference_images: list[str] | None = None,
    reference_videos: list[str] | None = None,
    reference_audios: list[str] | None = None,
    draft_task_id: str | None = None,
    omni_reference_task_type: str | None = None,
    resolution: str | None = None,
    ratio: str | None = None,
    duration: int | None = None,
    generate_audio: bool | None = None,
    watermark: bool | None = None,
    output_format: str = "mp4",
    return_last_frame: bool = True,
    draft: bool = False,
    enable_web_search: bool = False,
    priority: int = 0,
    user_id: str = "default_user",
    override_api_key: str | None = None,
) -> tuple[VideoGenerationTaskRecord, GeneratedMediaRecord]:
    """
    创建火山方舟 Seedance 2.5 / 2.0 异步视频生成任务：
    1. 执行参数强校验与自动归一化；
    2. 自动按模型优先级链调用 `POST /contents/generations/tasks`；
    3. 持久化任务表与影音库记录，并启动后台非阻塞轮询下载器。
    """
    ts = uuid4().hex
    local_task_id = f"vtask_{ts}"
    media_id = f"med_{ts}"

    res_val = resolution or settings.seedance_default_resolution
    ratio_val = ratio or settings.seedance_default_ratio
    dur_val = duration if duration is not None else settings.seedance_default_duration
    aud_val = generate_audio if generate_audio is not None else settings.seedance_default_audio
    wm_val = watermark if watermark is not None else settings.seedance_default_watermark

    callback = (
        f"{settings.public_webhook_base_url.rstrip('/')}/v1/webhooks/ark/seedance"
        if settings.public_webhook_base_url.strip()
        else None
    )

    candidates: list[str] = []
    for m in [
        requested_model or settings.seedance_model,
        *[x.strip() for x in settings.seedance_fallback_models.split(",") if x.strip()],
    ]:
        if m and m not in candidates:
            candidates.append(m)

    api_key = resolve_ark_api_key(override_api_key)

    # 先对首选模型做一次同步护栏校验（若违反互斥规则立即向调用方报错）
    chosen_model = candidates[0]
    chosen_payload, inferred_mode = normalize_seedance_payload(
        model=chosen_model,
        prompt=prompt,
        first_frame_url=first_frame_url,
        last_frame_url=last_frame_url,
        reference_images=reference_images,
        reference_videos=reference_videos,
        reference_audios=reference_audios,
        draft_task_id=draft_task_id,
        omni_reference_task_type=omni_reference_task_type,
        resolution=res_val,
        ratio=ratio_val,
        duration=dur_val,
        generate_audio=aud_val,
        watermark=wm_val,
        output_format=output_format,
        return_last_frame=return_last_frame,
        draft=draft,
        enable_web_search=enable_web_search,
        callback_url=callback,
        priority=priority,
        user_id=user_id,
    )

    ark_task_id: str | None = None
    last_error: str | None = None if api_key else "视频生成服务尚未配置：请设置火山方舟 ARK_API_KEY 后重试。"

    if api_key:
        create_url = f"{settings.ark_base_url.rstrip('/')}/contents/generations/tasks"
        headers = {
            "Content-Type": "application/json",
            "Authorization": f"Bearer {api_key}",
        }
        for cand_model in candidates:
            try:
                cand_payload, cand_mode = normalize_seedance_payload(
                    model=cand_model,
                    prompt=prompt,
                    first_frame_url=first_frame_url,
                    last_frame_url=last_frame_url,
                    reference_images=reference_images,
                    reference_videos=reference_videos,
                    reference_audios=reference_audios,
                    draft_task_id=draft_task_id,
                    omni_reference_task_type=omni_reference_task_type,
                    resolution=res_val,
                    ratio=ratio_val,
                    duration=dur_val,
                    generate_audio=aud_val,
                    watermark=wm_val,
                    output_format=output_format,
                    return_last_frame=return_last_frame,
                    draft=draft,
                    enable_web_search=enable_web_search,
                    callback_url=callback,
                    priority=priority,
                    user_id=user_id,
                )
                with _ark_http_client(timeout=20.0) as client:
                    resp = client.post(create_url, headers=headers, json=cand_payload)
                if resp.status_code in (200, 201):
                    resp_json = resp.json()
                    ark_task_id = str(resp_json.get("id") or "").strip() or None
                    if not ark_task_id:
                        last_error = "视频服务未返回任务编号，提交未成功。"
                        break
                    chosen_model = cand_model
                    chosen_payload = cand_payload
                    inferred_mode = cand_mode
                    last_error = None
                    break
                err_txt = resp.text
                last_error = _friendly_ark_error(err_txt)
                # 若仅因当前型号未开通或不存在，继续尝试链中下一款 Seedance 模型
                if any(
                    code in err_txt.lower()
                    for code in ("modelnotopen", "notactivated", "notfound", "invalidendpointormodel")
                ):
                    continue
                break
            except SeedanceValidationError:
                raise
            except httpx.ConnectError as exc:
                last_error = _friendly_ark_error(str(exc))
                if last_error == str(exc)[:260]:
                    last_error = "暂时无法连接视频服务，未能取得任务编号。请检查网络后重试。"
                break
            except (httpx.ReadTimeout, httpx.ReadError, httpx.RemoteProtocolError):
                last_error = "视频服务响应中断，暂未确认提交结果。请先检查服务商任务列表，避免重复生成。"
                break
            except Exception as exc:
                last_error = _friendly_ark_error(str(exc))
                break

    display_prompt = prompt.strip() or (f"样片转正式片 ({draft_task_id})" if draft_task_id else "Seedance 视频创作")
    init_status = "queued" if ark_task_id else "failed"

    task_rec = VideoGenerationTaskRecord(
        id=local_task_id,
        ark_task_id=ark_task_id,
        media_id=media_id,
        session_id=session_id,
        model=chosen_model,
        task_mode=inferred_mode,
        status=init_status,
        prompt=display_prompt,
        request_payload_json=json.dumps(chosen_payload, ensure_ascii=False),
        duration=int(chosen_payload.get("duration", 5)) if int(chosen_payload.get("duration", 5)) > 0 else 6,
        ratio=str(chosen_payload.get("ratio", "9:16")),
        resolution=str(chosen_payload.get("resolution", "720p")),
        output_format=str(chosen_payload.get("output_format", "mp4")),
        generate_audio=bool(chosen_payload.get("generate_audio", True)),
        is_draft=bool(chosen_payload.get("draft", False)),
        draft_source_ark_id=draft_task_id,
        error_message=last_error,
    )

    media_rec = GeneratedMediaRecord(
        id=media_id,
        is_video=True,
        title=f"{'Seedance 样片' if task_rec.is_draft else 'AI 短视频'} · {display_prompt[:28]}",
        prompt=display_prompt,
        art_preset=art_preset,
        duration_seconds=max(4, task_rec.duration),
        network_url=None,
        task_id=local_task_id,
        ark_task_id=ark_task_id,
        status=init_status,
        is_draft=task_rec.is_draft,
        has_audio=task_rec.generate_audio,
        ratio=task_rec.ratio,
        resolution=task_rec.resolution,
        error_message=last_error,
        created_label="视频排队中" if ark_task_id else "视频提交失败",
    )

    db.add(task_rec)
    db.add(media_rec)
    db.commit()

    if ark_task_id and api_key:
        _ensure_background_poller(local_task_id, ark_task_id, api_key)

    return task_rec, media_rec


def refresh_seedance_task_once(
    db: Session,
    task_id_or_ark_id: str,
    override_api_key: str | None = None,
) -> VideoGenerationTaskRecord | None:
    """查询单个视频任务状态；若仍在排队/运行中则即时向方舟拉取一次最新状态。"""
    rec = db.get(VideoGenerationTaskRecord, task_id_or_ark_id)
    if rec is None:
        rec = db.scalar(
            select(VideoGenerationTaskRecord).where(VideoGenerationTaskRecord.ark_task_id == task_id_or_ark_id)
        )
    if rec is None:
        return None

    api_key = resolve_ark_api_key(override_api_key)
    if rec.ark_task_id and api_key and rec.status in ("queued", "running"):
        try:
            url = f"{settings.ark_base_url.rstrip('/')}/contents/generations/tasks/{rec.ark_task_id}"
            with _ark_http_client(timeout=10.0) as client:
                resp = client.get(url, headers={"Authorization": f"Bearer {api_key}"})
                if resp.status_code == 200:
                    _sync_ark_task_dict_to_db(db, rec, resp.json())
        except Exception:
            pass
        if rec.status in ("queued", "running"):
            _ensure_background_poller(rec.id, rec.ark_task_id, api_key)
    return rec


def apply_ark_webhook_payload(db: Session, payload: dict[str, Any]) -> bool:
    """接收火山方舟 callback_url 异步回调通知（5 秒内幂等更新状态）。"""
    ark_id = str(payload.get("id") or "").strip()
    if not ark_id:
        return False
    rec = db.scalar(select(VideoGenerationTaskRecord).where(VideoGenerationTaskRecord.ark_task_id == ark_id))
    if rec is None:
        return False
    _sync_ark_task_dict_to_db(db, rec, payload)
    return True


def cancel_seedance_video_task(db: Session, task_id: str) -> tuple[VideoGenerationTaskRecord, bool, str]:
    """仅取消仍在排队的任务，确认 cancelled 后才更新本地；不主动删除终态记录。

    官方 DELETE 在 queued 时取消，在终态时删除记录，因此必须先向服务商查最新状态。
    串行化取消请求，避免连续点击对同一已取消任务再次执行 DELETE。
    """
    with _CANCEL_LOCK:
        rec = db.get(VideoGenerationTaskRecord, task_id)
        if rec is None:
            raise LookupError("视频任务不存在。")
        db.refresh(rec)

        def outcome() -> tuple[VideoGenerationTaskRecord, bool, str]:
            if rec.status == "cancelled":
                return rec, True, "视频已取消排队。"
            if rec.status == "running":
                return rec, False, "视频已开始生成，当前视频服务不支持中途取消。"
            if rec.status == "succeeded":
                return rec, False, "视频已生成完成，成片已保留。"
            return rec, False, "视频任务已结束，无需取消。"

        if rec.status not in ("queued", "running"):
            return outcome()
        if not rec.ark_task_id:
            raise VideoTaskCancellationError("该任务没有服务商任务编号，无法确认取消结果。")
        api_key = resolve_ark_api_key()
        if not api_key:
            raise VideoTaskCancellationError("视频服务未配置，无法发送取消请求。")
        url = f"{settings.ark_base_url.rstrip('/')}/contents/generations/tasks/{quote(rec.ark_task_id, safe='')}"
        headers = {"Authorization": f"Bearer {api_key}"}
        try:
            with _ark_http_client(timeout=12.0) as client:
                before = client.get(url, headers=headers)
                before.raise_for_status()
                before_data = before.json()
                if not isinstance(before_data, dict) or before_data.get("status") not in ("queued", "running", "succeeded", "failed", "expired", "cancelled"):
                    raise ValueError("无法确认服务商当前状态")
                _sync_ark_task_dict_to_db(db, rec, before_data)
                if rec.status != "queued":
                    return outcome()
                deleted = client.delete(url, headers=headers)
                # 无论取消响应是否成功，均重新查询；任务可能在请求途中转成 running。
                after = client.get(url, headers=headers)
                after.raise_for_status()
                _sync_ark_task_dict_to_db(db, rec, after.json())
                if rec.status == "cancelled":
                    return outcome()
                if rec.status != "queued":
                    return outcome()
                deleted.raise_for_status()
        except (httpx.HTTPError, ValueError, TypeError) as exc:
            raise VideoTaskCancellationError("暂未确认取消成功，请刷新任务状态后再试。") from exc
        return rec, False, "取消请求已发送，服务商尚未确认，任务仍在排队。"


def generate_seedream_image(prompt: str, override_api_key: str | None = None) -> str | None:
    """
    沿用 samesoul-djh2 ArkImageClient 规范调用火山方舟 Seedream 5.0 Pro 2K 生图并落盘至 `/media/images/`：
    - 默认 `doubao-seedream-5-0-pro-260628`，自动降级 `doubao-seedream-5-0-flash-260915`
    - 透明/抠图/无损场景自动切 `png`，其余走 `jpeg`；分辨率 `2K`
    """
    api_key = (override_api_key or settings.media_image_api_key or settings.ark_api_key or "").strip()
    api_url = settings.media_image_api_url.strip()
    if not api_key or not api_url:
        return None

    low_p = prompt.lower()
    want_png = any(k in low_p for k in ("透明", "抠图", "去背景", "png", "无损"))
    out_fmt = "png" if want_png else (settings.samesoul_image_gen_output_format or "jpeg")
    ext = "png" if out_fmt == "png" else "jpg"
    model_chain: list[str] = []
    for m in (settings.samesoul_image_gen_model, settings.media_image_model, "doubao-seedream-5-0-flash-260915"):
        if m and m not in model_chain:
            model_chain.append(m)

    for model_id in model_chain:
        try:
            with _ark_http_client(timeout=28.0) as client:
                resp = client.post(
                    api_url,
                    headers={"Content-Type": "application/json", "Authorization": f"Bearer {api_key}"},
                    json={
                        "model": model_id,
                        "prompt": prompt,
                        "size": settings.samesoul_image_gen_size or "2K",
                        "response_format": "url",
                        "output_format": out_fmt,
                        "watermark": True,
                    },
                )
                if resp.status_code != 200:
                    continue
                data = resp.json().get("data") or []
                if not data:
                    continue
                img_url = data[0].get("url")
                if not img_url:
                    continue
                fname = f"img_{int(time.time() * 1000)}.{ext}"
                return _download_to_media_store(str(img_url), "images", fname) or str(img_url)
        except Exception:
            continue
    return None
