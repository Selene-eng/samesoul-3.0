from fastapi.testclient import TestClient
from app.main import app


def test_health_and_bootstrap():
    with TestClient(app) as client:
        r = client.get("/health")
        assert r.status_code == 200
        assert r.json()["status"] == "healthy"

        boot = client.get("/v1/bootstrap")
        assert boot.status_code == 200
        data = boot.json()
        assert data["profile"]["agent_name"] == "小同"
        assert len(data["for_you_feed"]) >= 3
        assert len(data["generated_media"]) >= 2


def test_langgraph_5_input_4_output_and_multi_turn_flows():
    with TestClient(app) as client:
        # 1. 多轮修改专属称呼
        r1 = client.post("/v1/chat/turn", json={"session_id": "test_s1", "user_text": "帮我修改设定："})
        assert r1.status_code == 200
        assert "直接写新称呼即可" in r1.json()["reply_text"]

        r2 = client.post("/v1/chat/turn", json={"session_id": "test_s1", "user_text": "皇上"})
        assert r2.status_code == 200
        d2 = r2.json()
        assert d2["updated_preferred_title"] == "皇上"
        assert any(tc["tool_name"] == "update_memory_preference" for tc in d2["trace"]["tool_calls"])

        # 2. 多轮生图并自动归档至「影音内容」
        r3 = client.post("/v1/chat/turn", json={"session_id": "test_s2", "user_text": "生成个图片"})
        assert r3.status_code == 200
        assert "好嘞，画啥？" in r3.json()["reply_text"]

        r4 = client.post("/v1/chat/turn", json={"session_id": "test_s2", "user_text": "可爱风的"})
        assert r4.status_code == 200
        d4 = r4.json()
        assert d4["user_reaction_emoji"] == "👍"
        assert d4["generated_media"] is not None
        assert d4["generated_media"]["is_video"] is False
        assert d4["generated_media"]["art_preset"] == "cute_trio"

        # 3. 对外打电话进入 Sentinel 人工门禁并放行
        r5 = client.post("/v1/chat/turn", json={"session_id": "test_s3", "user_text": "给王经理发报价"})
        assert r5.status_code == 200
        d5 = r5.json()
        assert "new_approval" in d5["state_deltas"]
        ap_id = d5["state_deltas"]["new_approval"]["id"]

        res_ap = client.post(f"/v1/approvals/{ap_id}/resolve", json={"approved": True})
        assert res_ap.status_code == 200
        assert res_ap.json()["resolved"] is True

        # 4. 离线环境不得把固定示例冒充真实地图
        r6 = client.post("/v1/chat/turn", json={"session_id": "test_s4", "user_text": "规划上海周边一日游路线"})
        assert r6.status_code == 200
        assert r6.json()["rich_widget_type"] is None
        assert '尚未生成真实路线' in r6.json()['reply_text']
        assert r6.json()["trace"]["checkpoint_id"] is not None


def test_sse_token_streaming_and_checkpoint_persistence():
    import json

    session_id = "test_sse_ckpt_thread"
    with TestClient(app) as client:
        with client.stream(
            "POST",
            "/v1/chat/stream",
            json={"session_id": session_id, "user_text": "按每天 07:07 帮我建好英语单词推送"},
        ) as resp:
            assert resp.status_code == 200
            assert "text/event-stream" in resp.headers["content-type"]
            raw_body = "".join(resp.iter_text())

        events: list[tuple[str, dict]] = []
        for block in raw_body.strip().split("\n\n"):
            lines = block.strip().splitlines()
            if len(lines) >= 2 and lines[0].startswith("event:") and lines[1].startswith("data:"):
                ev_type = lines[0].split(":", 1)[1].strip()
                ev_data = json.loads(lines[1].split(":", 1)[1].strip())
                events.append((ev_type, ev_data))

        event_types = [e[0] for e in events]
        assert "stage" in event_types
        assert "tool" in event_types
        assert "token" in event_types
        assert event_types[-1] == "done"

        assembled_tokens = "".join(e[1]["delta"] for e in events if e[0] == "token")
        done_payload = events[-1][1]
        assert assembled_tokens == done_payload["reply_text"]
        assert done_payload["trace"]["checkpoint_id"] is not None

        # 验证 LangGraph Checkpointer 真实落库并可回溯历史步骤
        ckpt_resp = client.get(f"/v1/checkpoints/{session_id}")
        assert ckpt_resp.status_code == 200
        ckpt_data = ckpt_resp.json()
        assert ckpt_data["count"] >= 1
        assert ckpt_data["checkpoints"][0]["checkpoint_id"] == done_payload["trace"]["checkpoint_id"]


def test_flight_hotel_plan_and_urge_followup_execution(monkeypatch):
    from app.services.cloud_pc import cloud_pc
    monkeypatch.setattr(cloud_pc, 'submit', lambda **_: {'task_id': 'pc_flight_test', 'status': 'queued'})
    with TestClient(app) as client:
        # 1. 真实任务提交后返回任务卡，不将公开搜索冒充实时库存，也不擅自创建盯盘
        r1 = client.post(
            "/v1/chat/turn",
            json={"session_id": "test_trip_urge", "user_text": "帮我规划下一次出差/旅行的机票与酒店比价方案"},
        )
        assert r1.status_code == 200
        d1 = r1.json()
        assert d1["rich_widget_type"] == "cloud_pc_task:pc_flight_test"
        assert "已提交" in d1["reply_text"]
        assert not any(t["tool_name"] == "create_scheduled_task" for t in d1["trace"]["tool_calls"])
        assert "收到「帮我规划" not in d1["reply_text"]
        assert "已同步写入今日跟进清单" not in d1["reply_text"]

        # 2. 用户紧接着发「你怎么不去执行」，应回溯上一轮任务并立即再次落地执行，绝不把「你怎么不去执行」当待办复读
        r2 = client.post(
            "/v1/chat/turn",
            json={"session_id": "test_trip_urge", "user_text": "你怎么不去执行"},
        )
        assert r2.status_code == 200
        d2 = r2.json()
        assert d2["rich_widget_type"] == "cloud_pc_task:pc_flight_test"
        assert "已提交" in d2["reply_text"]
        assert "收到「你怎么不去执行」" not in d2["reply_text"]
        assert "new_promise" not in d2["state_deltas"]


