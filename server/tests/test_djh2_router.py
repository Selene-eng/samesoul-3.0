from app.services.djh2_model_router import (
    _build_request_body,
    _record_failure,
    build_candidate_specs,
    classify_route_category,
    get_router_health_snapshot,
    ranked_models_for_category,
    reset_router_health_for_tests,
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


def test_candidate_specs_latency_routing_and_circuit_breaker():
    reset_router_health_for_tests()
    # 高频短对话优先低延迟极速模型，debug 代码排障优先 kimi-k3.1-pro
    fast_cands = build_candidate_specs("订个票", requested_model="auto")
    if fast_cands:
        assert fast_cands[0].model_id == "deepseek-v4.1-flash"
        providers = {c.provider_name for c in fast_cands}
        assert len(providers) >= 2

    debug_cands = build_candidate_specs("帮我排查这个 Python traceback 报错", requested_model="auto")
    if debug_cands:
        assert debug_cands[0].model_id == "kimi-k3.1-pro"

    # 模拟首候选 429 限流失败后自动进入冷却池，下一次路由 0ms 跳过故障模型
    if fast_cands and len(fast_cands) >= 2:
        first_id = fast_cands[0].model_id
        _record_failure(first_id, "rate_limit_exceeded", status_code=429)
        snap = get_router_health_snapshot()
        assert snap[first_id]["in_cooldown"] is True
        rerouted = build_candidate_specs("订个票", requested_model="auto")
        assert rerouted[0].model_id != first_id

    reset_router_health_for_tests()
    custom = build_candidate_specs(
        "你好",
        requested_model="qwen-plus",
        override_base_url="https://dashscope.aliyuncs.com/compatible-mode/v1",
        override_api_key="sk-test-override",
    )
    assert custom[0].model_id == "qwen-plus"
    assert custom[0].api_key == "sk-test-override"
