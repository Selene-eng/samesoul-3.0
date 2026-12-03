from app.services.djh2_model_router import (
    _build_request_body,
    build_candidate_specs,
    classify_route_category,
    ranked_models_for_category,
    resolve_provider_spec,
)


def test_auto_route_catalog_ranking():
    # identity 固定置顶 qwen4-max（对齐 AutoRouteCatalog.java）
    assert classify_route_category("你是谁") == "identity"
    assert ranked_models_for_category("identity")[0] == "qwen4-max"

    # debug 任务应优先 kimi-k3.1-pro
    assert classify_route_category("帮我排查这个 Python traceback 报错") == "debug"
    assert ranked_models_for_category("debug")[0] == "kimi-k3.1-pro"

    # fast 短句优先 deepseek-v4.1-flash
    assert classify_route_category("早安") == "fast"
    assert ranked_models_for_category("fast")[0] == "deepseek-v4.1-flash"

    # math 数学推导优先 deepseek-v4-pro
    assert classify_route_category("帮我证明这个微积分方程") == "math"
    assert ranked_models_for_category("math")[0] == "deepseek-v4-pro"


def test_moonshot_and_ark_request_body_rules():
    kimi_spec = resolve_provider_spec("kimi-k3.1-pro")
    if kimi_spec is not None:
        body = _build_request_body(kimi_spec, [{"role": "user", "content": "hi"}], stream=True)
        # Kimi-K3.1-Pro 禁止传 temperature 且开启 reasoning_effort=low
        assert "temperature" not in body
        assert body.get("reasoning_effort") == "low"
        assert "enable_thinking" not in body

    ark_spec = resolve_provider_spec("doubao-seed-evolving")
    if ark_spec is not None:
        body = _build_request_body(ark_spec, [{"role": "user", "content": "hi"}], stream=False)
        assert body.get("thinking") == {"type": "disabled"}
        assert "temperature" in body


def test_candidate_specs_respect_strong_model_and_custom_override():
    cands = build_candidate_specs("订个票", requested_model="auto")
    if cands:
        assert cands[0].model_id == "kimi-k3.1-pro"
        # 应包含多厂商跨通道容灾候选
        providers = {c.provider_name for c in cands}
        assert len(providers) >= 2

    custom = build_candidate_specs(
        "你好",
        requested_model="qwen-plus",
        override_base_url="https://dashscope.aliyuncs.com/compatible-mode/v1",
        override_api_key="sk-test-override",
    )
    assert custom[0].model_id == "qwen-plus"
    assert custom[0].api_key == "sk-test-override"
