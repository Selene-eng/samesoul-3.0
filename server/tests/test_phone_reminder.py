from datetime import datetime
from zoneinfo import ZoneInfo
from fastapi.testclient import TestClient
from app.main import app
from app.services.phone_reminder_service import (
    build_single_event_ics,
    is_phone_alarm_or_reminder_intent,
    parse_chinese_alarm_or_reminder,
)


def test_parse_chinese_alarm_and_reminder():
    ref = datetime(2026, 12, 3, 17, 30, tzinfo=ZoneInfo("Asia/Shanghai"))

    r1 = parse_chinese_alarm_or_reminder("每天早上9点开会闹钟", now=ref)
    assert r1.title == "开会"
    assert r1.hour == 9 and r1.minute == 0
    assert r1.repeat_rule == "DAILY"
    assert r1.is_alarm is True
    assert r1.schedule_display == "每天 09:00"

    r2 = parse_chinese_alarm_or_reminder("明天下午3点半提醒我吃药", now=ref)
    assert r2.title == "吃药"
    assert r2.fire_date == "2026-12-04"
    assert r2.hour == 15 and r2.minute == 30
    assert r2.repeat_rule == "NONE"

    r3 = parse_chinese_alarm_or_reminder("工作日早上8点叫我起床", now=ref)
    assert r3.hour == 8 and r3.minute == 0
    assert r3.repeat_rule == "WEEKDAYS"
    assert r3.is_alarm is True

    assert is_phone_alarm_or_reminder_intent("帮我在手机上定个明天9点的开会闹钟") is True
    assert is_phone_alarm_or_reminder_intent("上海今天的天气怎么样") is False


def test_ics_generation_and_routes():
    ics = build_single_event_ics(
        task_id="st_test_1",
        title="开会",
        fire_date="2026-12-04",
        hour=9,
        minute=0,
        repeat_rule="DAILY",
        is_alarm=True,
    )
    assert "BEGIN:VCALENDAR" in ics
    assert "DTSTART;TZID=Asia/Shanghai:20261204T090000" in ics
    assert "RRULE:FREQ=DAILY" in ics
    assert "TRIGGER:PT0M" in ics
    assert "SUMMARY:⏰ 开会" in ics

    with TestClient(app) as client:
        turn = client.post(
            "/v1/chat/turn",
            json={"session_id": "test_alarm_1", "user_text": "帮我定个每天9点的开会闹钟"},
        )
        assert turn.status_code == 200
        data = turn.json()
        assert data["rich_widget_type"] is not None
        assert data["rich_widget_type"].startswith("phone_alarm_card:")
        task_id = data["state_deltas"]["new_scheduled_task"]["id"]

        single_ics = client.get(f"/v1/reminders/{task_id}/calendar.ics")
        assert single_ics.status_code == 200
        assert "text/calendar" in single_ics.headers["content-type"]
        assert "开会" in single_ics.text

        feed_ics = client.get("/v1/calendar/samesoul.ics")
        assert feed_ics.status_code == 200
        assert "X-WR-CALNAME:小同 · Samesoul 提醒" in feed_ics.text
        assert "BEGIN:VEVENT" in feed_ics.text
