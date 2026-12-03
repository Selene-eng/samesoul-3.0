from __future__ import annotations

from collections.abc import Iterator
from dataclasses import dataclass
import json
import re
from typing import Any
import httpx
from app.core.config import settings

# 1:1 对齐 samesoul-djh2 AutoRouteCatalog.java 九维能力画像
# (vision, longctx, coding, debugging, reasoning, agent, knowledge, speed, creative)
DIMENSIONS = ("vision", "longctx", "coding", "debugging", "reasoning", "agent", "knowledge", "speed", "creative")

MODEL_IDS: tuple[str, ...] = (
    "qwen4-max",
    "qwen3.7-plus",
    "deepseek-v4-pro",
    "deepseek-v4.1-flash",
    "kimi-k3.1-pro",
    "ZHIPU/GLM-5.3",
    "doubao-seed-evolving",
)

MODEL_PROFILE: dict[str, dict[str, float]] = {
    "qwen4-max": dict(zip(DIMENSIONS, (9.0, 9.0, 8.8, 8.4, 9.0, 9.6, 9.3, 6.5, 8.5))),
    "qwen3.7-plus": dict(zip(DIMENSIONS, (9.7, 7.0, 6.6, 6.4, 6.9, 6.2, 7.6, 7.6, 7.0))),
    "deepseek-v4-pro": dict(zip(DIMENSIONS, (3.0, 9.7, 8.6, 8.4, 9.7, 8.2, 8.8, 5.5, 8.0))),
    "deepseek-v4.1-flash": dict(zip(DIMENSIONS, (3.0, 8.5, 7.8, 7.4, 7.5, 7.0, 7.9, 9.7, 7.6))),
    "kimi-k3.1-pro": dict(zip(DIMENSIONS, (9.0, 9.6, 9.5, 9.7, 9.4, 9.2, 9.0, 6.5, 8.2))),
    "ZHIPU/GLM-5.3": dict(zip(DIMENSIONS, (3.0, 9.9, 9.4, 8.8, 9.2, 9.3, 8.7, 5.5, 7.8))),
    "doubao-seed-evolving": dict(zip(DIMENSIONS, (3.0, 9.5, 9.3, 8.8, 9.0, 9.5, 9.6, 6.0, 8.0))),
}

TASK_WEIGHTS: dict[str, dict[str, float]] = {
    "fast": {"speed": 0.85, "creative": 0.15},
    "image": {"vision": 1.0},
    "doc": {"longctx": 0.7, "knowledge": 0.15, "speed": 0.15},
    "agent": {"agent": 0.6, "reasoning": 0.25, "speed": 0.15},
    "debug": {"debugging": 0.75, "coding": 0.25},
    "code": {"coding": 0.7, "knowledge": 0.2, "debugging": 0.1},
    "math": {"reasoning": 0.8, "knowledge": 0.2},
    "longtext": {"longctx": 0.75, "coding": 0.15, "reasoning": 0.1},
    "rag": {"knowledge": 0.55, "longctx": 0.25, "speed": 0.2},
    "encyclopedia": {"knowledge": 0.75, "speed": 0.25},
    "creative": {"creative": 0.65, "knowledge": 0.2, "speed": 0.15},
    "personal": {"speed": 0.5, "creative": 0.4, "knowledge": 0.1},
    "general": {"creative": 0.55, "knowledge": 0.3, "speed": 0.15},
}

DISPLAY_NAMES: dict[str, str] = {
    "kimi-k3.1-pro": "Kimi-K3.1-Pro",
    "kimi-k3": "Kimi-K3",
    "qwen4-max": "千问4-Max",
    "qwen3.8-max": "千问3.8-Max",
    "qwen3.7-plus": "千问3.7-Plus",
    "qwen-plus": "千问-Plus",
    "qwen-vl-plus": "千问VL-Plus",
    "qwen-vl-max": "千问VL-Max",
    "deepseek-v4-pro": "DeepSeek-V4-Pro",
    "deepseek-v4.1-flash": "DeepSeek-V4.1-Flash",
    "ZHIPU/GLM-5.3": "GLM-5.3",
    "glm-5.2": "GLM-5.2",
    "doubao-seed-evolving": "Doubao-Seed-Evolving",
    "doubao-seed-2-1-pro-260915": "Doubao-Seed-2.1-Pro",
}


@dataclass(frozen=True)
class ProviderEndpointSpec:
    provider_name: str
    model_id: str
    display_name: str
    completions_url: str
    api_key: str
    disable_thinking: bool = True
    thinking_locked: bool = False
    omit_temperature: bool = False
    thinking_style: str = "none"  # "reasoning_effort" | "enable_thinking" | "ark_object" | "none"


def _strip_think_tags(text: str) -> str:
    return re.sub(r"<think>.*?</think>", "", text, flags=re.DOTALL).strip()


def classify_route_category(user_text: str) -> str:
    t = user_text.strip()
    lower = t.lower()
    if any(k in t for k in ("你是谁", "介绍一下自己", "你叫什么", "什么模型", "哪个模型")):
        return "identity"
    if len(t) <= 6 and not any(k in t for k in ("为什么", "怎么", "代码", "算")):
        return "fast"
    if any(k in lower for k in ("报错", "bug", "exception", "traceback", "排查", "修复")):
        return "debug"
    if any(k in lower for k in ("python", "dart", "java", "sql", "代码", "函数", "算法", "正则")):
        return "code"
    if any(k in t for k in ("证明", "方程", "概率", "微积分", "推导", "等于多少", "利率")):
        return "math"
    if len(t) >= 800 or "全文" in t or "长文" in t:
        return "longtext"
    if any(k in t for k in ("写一首", "故事", "小说", "诗歌", "剧本", "润色", "文案")):
        return "creative"
    if any(k in t for k in ("订个票", "订票", "机票", "火车票", "规划", "安排", "执行")):
        return "agent"
    if any(k in t for k in ("是什么", "为什么", "历史", "原理", "科普", "区别")):
        return "encyclopedia"
    return "general"


def ranked_models_for_category(category: str) -> list[str]:
    pinned = "qwen4-max" if category == "identity" else None
    weights = TASK_WEIGHTS.get("general" if pinned else category, TASK_WEIGHTS["general"])

    def _score(mid: str) -> float:
        prof = MODEL_PROFILE.get(mid, {})
        return sum(w * prof.get(dim, 0.0) for dim, w in weights.items())

    ranked = sorted(MODEL_IDS, key=_score, reverse=True)
    if pinned and pinned in ranked:
        ranked.remove(pinned)
        ranked.insert(0, pinned)
    return ranked


def _norm_completions_url(base_url: str) -> str:
    b = base_url.strip().rstrip("/")
    if b.endswith("/chat/completions"):
        return b
    return f"{b}/chat/completions"


def resolve_provider_spec(model_id: str) -> ProviderEndpointSpec | None:
    """按 samesoul-djh2 application.yml 的 providers 注册表将模型 ID 映射到对应网关、密钥与参数规范。"""
    m = model_id.strip()
    m_low = m.lower()
    disp = DISPLAY_NAMES.get(m, m)

    # 1. Moonshot (kimi-k3.1-pro / kimi-k3 / kimi-k2.6)
    if m_low.startswith("kimi"):
        key = settings.samesoul_llm_api_key.strip()
        if not key:
            return None
        base = settings.samesoul_llm_base_url or "https://api.moonshot.cn/v1"
        return ProviderEndpointSpec(
            provider_name="moonshot",
            model_id=m,
            display_name=disp,
            completions_url=_norm_completions_url(base),
            api_key=key,
            disable_thinking=True,
            thinking_locked=True,
            omit_temperature=True,
            thinking_style="reasoning_effort",
        )

    # 2. Qwen4 专属入口 (qwen4-max)
    if m_low.startswith("qwen4"):
        key = settings.resolved_dashscope_key
        if not key:
            return None
        return ProviderEndpointSpec(
            provider_name="qwen4",
            model_id=m,
            display_name=disp,
            completions_url=_norm_completions_url(settings.samesoul_llm_qwen4_base_url),
            api_key=key,
            disable_thinking=True,
            thinking_locked=False,
            omit_temperature=True,
            thinking_style="enable_thinking",
        )

    # 3. 智谱直供百炼通道 (ZHIPU/GLM-5.3)
    if m.startswith("ZHIPU/") or m_low.startswith("glm-5.3"):
        key = settings.resolved_dashscope_key
        if not key:
            return None
        return ProviderEndpointSpec(
            provider_name="bailian-glm",
            model_id=m,
            display_name=disp,
            completions_url=_norm_completions_url(settings.samesoul_llm_dashscope_base_url),
            api_key=key,
            disable_thinking=True,
            thinking_locked=True,
            omit_temperature=True,
            thinking_style="reasoning_effort",
        )

    # 4. 火山方舟 Ark (doubao-seed-evolving / doubao-seed-2-1-pro-260915)
    if m_low.startswith("doubao"):
        key = settings.ark_api_key.strip()
        if not key:
            return None
        return ProviderEndpointSpec(
            provider_name="ark",
            model_id=m,
            display_name=disp,
            completions_url=_norm_completions_url(settings.ark_base_url),
            api_key=key,
            disable_thinking=True,
            thinking_locked=False,
            omit_temperature=False,
            thinking_style="ark_object",
        )

    # 5. 阿里云百炼 DashScope (qwen-plus / qwen3.8-max / qwen3.7-plus / deepseek-v4-pro / deepseek-v4.1-flash / qwen-vl-plus)
    if any(m_low.startswith(p) for p in ("qwen", "deepseek", "glm")):
        key = settings.resolved_dashscope_key
        if not key:
            return None
        is_vl = "-vl" in m_low
        return ProviderEndpointSpec(
            provider_name="dashscope",
            model_id=m,
            display_name=disp,
            completions_url=_norm_completions_url(settings.samesoul_llm_dashscope_base_url),
            api_key=key,
            disable_thinking=True,
            thinking_locked=False,
            omit_temperature=False,
            thinking_style="none" if is_vl else "enable_thinking",
        )

    return None


def build_candidate_specs(
    user_text: str,
    requested_model: str | None = None,
    override_base_url: str | None = None,
    override_api_key: str | None = None,
) -> list[ProviderEndpointSpec]:
    """
    构建带跨供应商自动容灾降级的候选模型序列（对齐 samesoul-djh2 AutoModelSelector + moderation-fallback）：
    - 若客户端显式传入自定义网关与 Key，置顶该网关；
    - 默认优先采用 `.env.runtime.local` 主通道模型 (`kimi-k3.1-pro`) 与 `AutoRouteCatalog` 最优候选，
      并追加百炼 (`qwen-plus` / `deepseek-v4.1-flash`) 与火山方舟 (`doubao-seed-evolving` / `doubao-seed-2-1-pro-260915`) 跨厂容灾链。
    """
    specs: list[ProviderEndpointSpec] = []
    seen: set[str] = set()

    def _push(spec: ProviderEndpointSpec | None) -> None:
        if spec and spec.api_key and spec.model_id not in seen:
            seen.add(spec.model_id)
            specs.append(spec)

    req_m = (requested_model or "").strip()
    custom_key = (override_api_key or "").strip()
    custom_url = (override_base_url or "").strip()

    if custom_key and custom_url and req_m and req_m.lower() != "auto":
        is_moon = "moonshot" in custom_url
        is_volc = "volces.com" in custom_url
        is_dash = "dashscope" in custom_url or "qianwen" in custom_url
        _push(
            ProviderEndpointSpec(
                provider_name="custom",
                model_id=req_m,
                display_name=DISPLAY_NAMES.get(req_m, req_m),
                completions_url=_norm_completions_url(custom_url),
                api_key=custom_key,
                disable_thinking=True,
                thinking_locked=is_moon,
                omit_temperature=is_moon,
                thinking_style="reasoning_effort" if is_moon else ("ark_object" if is_volc else ("enable_thinking" if is_dash else "none")),
            )
        )

    if req_m and req_m.lower() != "auto":
        _push(resolve_provider_spec(req_m))

    # 优先沿用 samesoul-djh2 .env.runtime.local 明确指定的强模型主通道 (kimi-k3.1-pro)
    if settings.samesoul_strong_model:
        _push(resolve_provider_spec(settings.samesoul_strong_model))

    if settings.samesoul_chat_auto_route_enabled:
        cat = classify_route_category(user_text)
        for mid in ranked_models_for_category(cat):
            _push(resolve_provider_spec(mid))

    # 保底跨通道高稳候选（百炼 qwen-plus + 方舟 doubao-seed-2-1-pro-260915）
    for fallback_mid in ("qwen-plus", "doubao-seed-evolving", "doubao-seed-2-1-pro-260915", "kimi-k3"):
        _push(resolve_provider_spec(fallback_mid))

    return specs


def _build_request_body(
    spec: ProviderEndpointSpec,
    messages: list[dict[str, Any]],
    tools: list[dict[str, Any]] | None = None,
    stream: bool = False,
) -> dict[str, Any]:
    body: dict[str, Any] = {
        "model": spec.model_id,
        "messages": messages,
        "stream": stream,
    }
    if not spec.omit_temperature:
        body["temperature"] = 0.5

    if spec.disable_thinking:
        if spec.thinking_style == "reasoning_effort":
            body["reasoning_effort"] = "low"
        elif spec.thinking_style == "enable_thinking":
            body["enable_thinking"] = False
        elif spec.thinking_style == "ark_object":
            body["thinking"] = {"type": "disabled"}

    if tools:
        body["tools"] = tools
        body["tool_choice"] = "auto"

    return body


def _is_domestic_endpoint(url: str) -> bool:
    return any(
        d in url
        for d in ("moonshot.cn", "aliyuncs.com", "qianwenaiapi.com", "volces.com", "bochaai.com", "qweatherapi.com")
    )


def complete_djh2_llm(
    *,
    user_text: str,
    messages: list[dict[str, Any]],
    tools: list[dict[str, Any]] | None = None,
    requested_model: str | None = None,
    override_base_url: str | None = None,
    override_api_key: str | None = None,
) -> dict[str, Any] | None:
    """
    同步调用 samesoul-djh2 多模型网关（支持 Tool Calling 与跨厂自动降级重试）。
    返回 `{"spec": ProviderEndpointSpec, "content": str, "tool_calls": list[dict]}`。
    """
    candidates = build_candidate_specs(
        user_text=user_text,
        requested_model=requested_model,
        override_base_url=override_base_url,
        override_api_key=override_api_key,
    )
    for spec in candidates:
        body = _build_request_body(spec, messages, tools=tools, stream=False)
        headers = {
            "Content-Type": "application/json",
            "Authorization": f"Bearer {spec.api_key}",
        }
        use_direct = _is_domestic_endpoint(spec.completions_url)
        try:
            with httpx.Client(timeout=24.0, trust_env=not use_direct) as client:
                resp = client.post(spec.completions_url, headers=headers, json=body)
                # 兼容部分模型不接受 enable_thinking / reasoning_effort 参数：剥离后即时重试一次
                if resp.status_code == 400 and any(k in resp.text.lower() for k in ("thinking", "reasoning_effort")):
                    body.pop("enable_thinking", None)
                    body.pop("reasoning_effort", None)
                    body.pop("thinking", None)
                    resp = client.post(spec.completions_url, headers=headers, json=body)
                if resp.status_code >= 400:
                    continue
                data = resp.json()
                choices = data.get("choices") or []
                if not choices:
                    continue
                msg = choices[0].get("message") or {}
                raw_tcs = msg.get("tool_calls") or []
                parsed_tcs: list[dict[str, Any]] = []
                for tc in raw_tcs:
                    fn = tc.get("function") or {}
                    try:
                        fn_args = json.loads(fn.get("arguments") or "{}")
                    except json.JSONDecodeError:
                        fn_args = {}
                    parsed_tcs.append(
                        {"name": fn.get("name", ""), "args": fn_args, "id": tc.get("id", "call_1")}
                    )
                content = _strip_think_tags(msg.get("content") or "")
                return {
                    "spec": spec,
                    "content": content,
                    "tool_calls": parsed_tcs,
                }
        except Exception:
            continue
    return None


def stream_djh2_llm_tokens(
    *,
    user_text: str,
    messages: list[dict[str, Any]],
    requested_model: str | None = None,
    override_base_url: str | None = None,
    override_api_key: str | None = None,
) -> tuple[ProviderEndpointSpec | None, Iterator[str]]:
    """
    真实 SSE 逐 token 流式调用 samesoul-djh2 多模型通道：
    首个响应 200 的通道立即接管并实时逐字产出 token；若某通道限流/不可用则毫秒级无感切换下一候选。
    """
    candidates = build_candidate_specs(
        user_text=user_text,
        requested_model=requested_model,
        override_base_url=override_base_url,
        override_api_key=override_api_key,
    )

    for spec in candidates:
        body = _build_request_body(spec, messages, tools=None, stream=True)
        headers = {
            "Content-Type": "application/json",
            "Authorization": f"Bearer {spec.api_key}",
        }
        use_direct = _is_domestic_endpoint(spec.completions_url)
        try:
            # 先建立连接确认 HTTP 200，再把行生成器交给外层 SSE 消费
            client = httpx.Client(timeout=28.0, trust_env=not use_direct)
            resp_ctx = client.stream("POST", spec.completions_url, headers=headers, json=body)
            resp = resp_ctx.__enter__()
            if resp.status_code == 400:
                err_preview = resp.read().decode("utf-8", errors="ignore")
                resp_ctx.__exit__(None, None, None)
                client.close()
                if any(k in err_preview.lower() for k in ("thinking", "reasoning_effort")):
                    body.pop("enable_thinking", None)
                    body.pop("reasoning_effort", None)
                    body.pop("thinking", None)
                    client = httpx.Client(timeout=28.0, trust_env=not use_direct)
                    resp_ctx = client.stream("POST", spec.completions_url, headers=headers, json=body)
                    resp = resp_ctx.__enter__()
                else:
                    continue
            if resp.status_code >= 400:
                resp_ctx.__exit__(None, None, None)
                client.close()
                continue

            def _gen(c: httpx.Client = client, rc: Any = resp_ctx, r: httpx.Response = resp) -> Iterator[str]:
                in_think = False
                try:
                    for raw_line in r.iter_lines():
                        if not raw_line:
                            continue
                        line = raw_line.strip()
                        if not line.startswith("data:"):
                            continue
                        payload_str = line[5:].strip()
                        if payload_str == "[DONE]":
                            break
                        try:
                            chunk = json.loads(payload_str)
                        except json.JSONDecodeError:
                            continue
                        choices = chunk.get("choices") or []
                        if not choices:
                            continue
                        delta = choices[0].get("delta") or {}
                        piece = delta.get("content") or ""
                        if not piece:
                            continue
                        if "<think>" in piece:
                            in_think = True
                            piece = piece.split("<think>", 1)[0]
                        if in_think:
                            if "</think>" in piece:
                                in_think = False
                                piece = piece.split("</think>", 1)[1]
                            else:
                                continue
                        if piece:
                            yield piece
                finally:
                    rc.__exit__(None, None, None)
                    c.close()

            return spec, _gen()
        except Exception:
            continue

    return None, iter(())


def needs_realtime_web_search(text: str) -> bool:
    t = text.strip()
    if len(t) < 4:
        return False
    return any(
        k in t
        for k in (
            "最新消息",
            "今天新闻",
            "热搜",
            "股价",
            "实时金价",
            "今日金价",
            "汇率",
            "比赛结果",
            "比分",
            "什么时候发布",
            "票房",
        )
    )


def search_bocha_web(query: str, count: int = 4) -> tuple[str, list[str]]:
    """调用 samesoul-djh2 已配置的博查联网搜索 (BOCHA_API_KEY) 获取实时互联网权威摘要与信源。"""
    key = settings.bocha_api_key.strip()
    if not key:
        return "", []
    try:
        with httpx.Client(timeout=8.0, trust_env=False) as client:
            resp = client.post(
                "https://api.bochaai.com/v1/web-search",
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {key}",
                },
                json={"query": query, "freshness": "noLimit", "summary": True, "count": count},
            )
            if resp.status_code != 200:
                return "", []
            data = resp.json().get("data") or {}
            pages = ((data.get("webPages") or {}).get("value")) or []
            if not pages:
                return "", []
            snippets: list[str] = []
            sources: list[str] = []
            for p in pages[:count]:
                title = (p.get("name") or "").strip()
                summ = (p.get("summary") or p.get("snippet") or "").strip()
                site = (p.get("siteName") or "").strip()
                if title and summ:
                    snippets.append(f"- 《{title}》：{summ[:180]}")
                if site and site not in sources and len(sources) < 3:
                    sources.append(site)
            return "\n".join(snippets), sources
    except Exception:
        return "", []
