from fastapi.testclient import TestClient
from sqlalchemy import delete
from app.core.database import SessionLocal
from app.main import app
from app.models.entities import ChatMessageRecord, MemoryNoteRecord
from app.services.auto_memory_extractor import (
    extract_and_persist_turn_memories,
    should_admit_for_auto_memory,
)


def test_auto_memory_admission_rules():
    # 无痕旁聊、短句问候、查天气绝不触发后台记忆提取
    assert should_admit_for_auto_memory(session_id="main", user_text="你好", is_side_chat=False) is False
    assert should_admit_for_auto_memory(session_id="main", user_text="上海今天的天气", is_side_chat=False) is False
    assert (
        should_admit_for_auto_memory(
            session_id="main",
            user_text="我家养了一只布偶猫叫糯米",
            is_side_chat=True,
        )
        is False
    )
    # 含个人事实或未来行程的自然陈述放行
    assert (
        should_admit_for_auto_memory(
            session_id="main",
            user_text="我家养了一只布偶猫叫糯米，下周五我要去深圳出差",
            is_side_chat=False,
        )
        is True
    )


def test_post_turn_auto_memory_extraction_and_bootstrap_hydration():
    with TestClient(app) as client:
        test_sid = "p0_persist_session"
        with SessionLocal() as db:
            db.execute(delete(ChatMessageRecord).where(ChatMessageRecord.session_id == test_sid))
            db.commit()

        # 1) 发送一轮聊天，验证 /v1/bootstrap 按 session_id 完整返回历史聊天记录（刷新不丢）
        r_turn = client.post(
            "/v1/chat/turn",
            json={"session_id": test_sid, "user_text": "定个明天早上8点半的开会闹钟"},
        )
        assert r_turn.status_code == 200

        boot = client.get(f"/v1/bootstrap?session_id={test_sid}").json()
        assert len(boot["chat_messages"]) >= 2
        assert boot["chat_messages"][0]["is_user"] is True
        assert "开会闹钟" in boot["chat_messages"][0]["text"]
        assert str(boot["chat_messages"][-1]["rich_widget_type"]).startswith("phone_alarm_card:")
        assert isinstance(boot["memory_notes"], list) and len(boot["memory_notes"]) >= 1

        # 2) 验证对话后无感自动提取记忆（无需说“记住”，离线规则与云端双兜底）
        with SessionLocal() as db:
            saved = extract_and_persist_turn_memories(
                db=db,
                user_text="顺便聊一句，我家养了一只金毛犬叫豆丁，下周五我要去深圳出差拜访客户",
                assistant_text="豆丁听起来很可爱！下周五去深圳出差需要我提前看机票吗？",
                use_cloud_llm=False,
            )
            assert len(saved) >= 2
            saved_ids = [s["id"] for s in saved]

        notes_resp = client.get("/v1/memory/notes").json()
        all_contents = " | ".join(n["content"] for n in notes_resp["memory_notes"])
        assert "金毛犬叫豆丁" in all_contents
        assert "深圳出差" in all_contents

        # 3) 验证编辑与删除记忆接口持久化生效（删除后归档为过去时态，刷新不再出现）
        first_id = saved_ids[0]
        upd = client.post(
            f"/v1/memory/notes/{first_id}/update",
            json={"title": "爱犬档案", "content": "家里养了一只3岁的金毛犬叫豆丁"},
        )
        assert upd.status_code == 200
        assert upd.json()["title"] == "爱犬档案"

        for sid in saved_ids:
            del_r = client.post(f"/v1/memory/notes/{sid}/delete")
            assert del_r.status_code == 200
            assert del_r.json()["archived"] is True

        notes_after = client.get("/v1/memory/notes").json()["memory_notes"]
        remaining_ids = {n["id"] for n in notes_after}
        for sid in saved_ids:
            assert sid not in remaining_ids

        # 清理测试会话消息
        clr = client.post(f"/v1/chat/messages/clear?session_id={test_sid}")
        assert clr.status_code == 200
