from __future__ import annotations

import hashlib
from typing import Any

VALID_RATIOS = {"16:9", "4:3", "1:1", "3:4", "9:16", "21:9", "adaptive"}
VALID_RESOLUTIONS = {"480p", "720p", "1080p", "4k"}
VALID_OMNI_TYPES = {"auto", "reference", "edit", "extend"}
VALID_OUTPUT_FORMATS = {"mp4", "mov"}


class SeedanceValidationError(ValueError):
    """当输入素材违反 Seedance 2.5/2.0 互斥约束时抛出的可读校验异常。"""


def is_seedance_25(model_id: str) -> bool:
    m = model_id.lower()
    return "2-5" in m or "2.5" in m


def is_light_tier_model(model_id: str) -> bool:
    m = model_id.lower()
    return any(tag in m for tag in ("flash", "fast", "mini"))


def make_safety_identifier(user_id: str) -> str:
    return hashlib.sha256(f"samesoul:{user_id}".encode("utf-8")).hexdigest()[:32]


def normalize_seedance_payload(
    *,
    model: str,
    prompt: str = "",
    first_frame_url: str | None = None,
    last_frame_url: str | None = None,
    reference_images: list[str] | None = None,
    reference_videos: list[str] | None = None,
    reference_audios: list[str] | None = None,
    draft_task_id: str | None = None,
    omni_reference_task_type: str | None = None,
    resolution: str = "720p",
    ratio: str = "9:16",
    duration: int = 5,
    generate_audio: bool = True,
    watermark: bool = False,
    output_format: str = "mp4",
    return_last_frame: bool = True,
    draft: bool = False,
    enable_web_search: bool = False,
    callback_url: str | None = None,
    priority: int = 0,
    user_id: str = "default_user",
) -> tuple[dict[str, Any], str]:
    """
    严格按照火山方舟 Seedance 2.5 / 2.0 官方参数约束组装并归一化请求体。
    返回 `(request_body_dict, inferred_task_mode)`。
    """
    ref_imgs = [u.strip() for u in (reference_images or []) if u and u.strip()]
    ref_vids = [u.strip() for u in (reference_videos or []) if u and u.strip()]
    ref_auds = [u.strip() for u in (reference_audios or []) if u and u.strip()]
    ff = (first_frame_url or "").strip() or None
    lf = (last_frame_url or "").strip() or None
    dt_id = (draft_task_id or "").strip() or None
    clean_prompt = (prompt or "").strip()
    if len(clean_prompt) > 500:
        clean_prompt = clean_prompt[:500]

    is_v25 = is_seedance_25(model)
    is_light = is_light_tier_model(model)

    # ---------- 场景 A：基于 Draft 样片任务 ID 转正式视频 ----------
    if dt_id:
        content_items: list[dict[str, Any]] = [
            {"type": "draft_task", "draft_task": {"id": dt_id}},
        ]
        res_norm = resolution.lower() if resolution.lower() in VALID_RESOLUTIONS else "720p"
        if is_light and res_norm in ("1080p", "4k"):
            res_norm = "720p"
        if res_norm == "480p":
            res_norm = "720p"
        body: dict[str, Any] = {
            "model": model,
            "content": content_items,
            "resolution": res_norm,
            "watermark": bool(watermark),
            "return_last_frame": bool(return_last_frame),
            "safety_identifier": make_safety_identifier(user_id),
        }
        if is_v25 and output_format in VALID_OUTPUT_FORMATS:
            body["output_format"] = output_format
        if callback_url:
            body["callback_url"] = callback_url
        return body, "draft_promote"

    # ---------- 校验互斥场景：首尾帧 vs 全模态参考不可混用 ----------
    has_frames = bool(ff or lf)
    has_omni_refs = bool(ref_imgs or ref_vids or ref_auds)
    if lf and not ff:
        raise SeedanceValidationError("传入尾帧图片 (last_frame) 时必须同时传入首帧图片 (first_frame)。")
    if has_frames and has_omni_refs:
        raise SeedanceValidationError(
            "图生视频（首帧/首尾帧）与全模态参考（参考图/参考视频/参考音频）属于互斥场景，不可混传。"
        )

    # ---------- 校验数量上限 ----------
    max_imgs = 30 if (is_v25 and not is_light) else (10 if is_v25 else 9)
    max_vids = 10 if (is_v25 and not is_light) else (5 if is_v25 else 3)
    max_auds = 10 if (is_v25 and not is_light) else (5 if is_v25 else 3)
    if len(ref_imgs) > max_imgs:
        raise SeedanceValidationError(f"当前模型 {model} 最多支持 {max_imgs} 张参考图片（实际传入 {len(ref_imgs)} 张）。")
    if len(ref_vids) > max_vids:
        raise SeedanceValidationError(f"当前模型 {model} 最多支持 {max_vids} 段参考视频（实际传入 {len(ref_vids)} 段）。")
    if len(ref_auds) > max_auds:
        raise SeedanceValidationError(f"当前模型 {model} 最多支持 {max_auds} 段参考音频（实际传入 {len(ref_auds)} 段）。")
    if not is_v25 and ref_auds and not (ref_imgs or ref_vids):
        raise SeedanceValidationError("Seedance 2.0 系列不支持单独传入音频，请至少搭配 1 张参考图片或 1 段参考视频。")

    # ---------- 判定任务子类型 ----------
    explicit_omni = (omni_reference_task_type or "").strip().lower() or None
    if explicit_omni and explicit_omni not in VALID_OMNI_TYPES:
        raise SeedanceValidationError(f"非法的 omni_reference_task_type: {explicit_omni}")

    if explicit_omni in ("edit", "extend"):
        if not ref_vids:
            raise SeedanceValidationError(f"视频{'编辑' if explicit_omni == 'edit' else '延长'}任务必须至少包含 1 个参考视频 (reference_video)。")
        task_mode = explicit_omni
    elif has_omni_refs:
        task_mode = explicit_omni if explicit_omni in ("reference", "edit", "extend") else "reference"
    elif ff and lf:
        task_mode = "i2v_first_last"
    elif ff:
        task_mode = "i2v_first"
    else:
        if not clean_prompt:
            raise SeedanceValidationError("文生视频任务必须提供非空的文本提示词 (prompt)。")
        task_mode = "t2v"

    # ---------- 组装 content 数组 ----------
    content: list[dict[str, Any]] = []
    if clean_prompt:
        content.append({"type": "text", "text": clean_prompt})

    if task_mode == "i2v_first" and ff:
        content.append({"type": "image_url", "image_url": {"url": ff}, "role": "first_frame"})
    elif task_mode == "i2v_first_last" and ff and lf:
        content.append({"type": "image_url", "image_url": {"url": ff}, "role": "first_frame"})
        content.append({"type": "image_url", "image_url": {"url": lf}, "role": "last_frame"})
    elif task_mode in ("reference", "edit", "extend"):
        for img in ref_imgs:
            content.append({"type": "image_url", "image_url": {"url": img}, "role": "reference_image"})
        for vid in ref_vids:
            content.append({"type": "video_url", "video_url": {"url": vid}, "role": "reference_video"})
        for aud in ref_auds:
            content.append({"type": "audio_url", "audio_url": {"url": aud}, "role": "reference_audio"})

    # ---------- 强校验与自动修正 resolution / ratio / duration ----------
    res_norm = (resolution or "720p").lower()
    if res_norm not in VALID_RESOLUTIONS:
        res_norm = "720p"
    if draft:
        # 官方文档规定：开启样片模式后仅支持生成 480p 分辨率的 Draft 视频
        res_norm = "480p"
    elif is_light and res_norm in ("1080p", "4k"):
        res_norm = "720p"

    ratio_norm = (ratio or "adaptive").lower()
    if ratio_norm not in VALID_RATIOS:
        ratio_norm = "adaptive"

    # Seedance 2.5 强约束：首帧/首尾帧、视频编辑、视频延长任务仅支持 ratio="adaptive"
    if is_v25 and task_mode in ("i2v_first", "i2v_first_last", "edit", "extend"):
        ratio_norm = "adaptive"

    # 时长强约束：Seedance 2.5 视频编辑任务 duration 必须为 -1；其余 [4, 30]（2.5）或 [4, 15]（2.0）或 -1
    max_dur = 30 if is_v25 else 15
    if task_mode == "edit":
        dur_norm = -1
    elif duration == -1:
        dur_norm = -1
    else:
        dur_norm = max(4, min(int(duration), max_dur))

    payload: dict[str, Any] = {
        "model": model,
        "content": content,
        "resolution": res_norm,
        "ratio": ratio_norm,
        "duration": dur_norm,
        "generate_audio": bool(generate_audio),
        "watermark": bool(watermark),
        "return_last_frame": False if draft else bool(return_last_frame),
        "safety_identifier": make_safety_identifier(user_id),
    }

    if is_v25:
        fmt_norm = output_format.lower() if output_format.lower() in VALID_OUTPUT_FORMATS else "mp4"
        payload["output_format"] = fmt_norm
        if task_mode in ("reference", "edit", "extend"):
            payload["omni_reference_task_type"] = task_mode
        if draft and not is_light:
            payload["draft"] = True

    if priority and 0 <= int(priority) <= 9:
        payload["priority"] = int(priority)
    if enable_web_search:
        payload["tools"] = [{"type": "web_search"}]
    if callback_url:
        payload["callback_url"] = callback_url

    return payload, ("draft" if payload.get("draft") else task_mode)
