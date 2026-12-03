from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
import re
from typing import Any
from zoneinfo import ZoneInfo

_CN_TZ = ZoneInfo("Asia/Shanghai")

_CN_DIGIT_MAP = {
    "零": 0,
    "〇": 0,
    "一": 1,
    "二": 2,
    "两": 2,
    "三": 3,
    "四": 4,
    "五": 5,
    "六": 6,
    "七": 7,
    "八": 8,
    "九": 9,
}


def _parse_cn_num(token: str) -> int | None:
    t = token.strip()
    if not t:
        return None
    if t.isdigit():
        return int(t)
    if t == "十":
        return 10
    if "十" in t:
        parts = t.split("十", 1)
        tens = _CN_DIGIT_MAP.get(parts[0], 1) if parts[0] else 1
        ones = _CN_DIGIT_MAP.get(parts[1], 0) if parts[1] else 0
        return tens * 10 + ones
    if len(t) == 1 and t in _CN_DIGIT_MAP:
        return _CN_DIGIT_MAP[t]
    return None


@dataclass(frozen=True)
class ParsedPhoneReminder:
    title: str
    fire_date: str  # YYYY-MM-DD
    hour: int
    minute: int
    repeat_rule: str  # NONE | DAILY | WEEKDAYS | WEEKLY
    is_alarm: bool
    schedule_display: str

    def to_widget_descriptor(self, task_id: str) -> str:
        safe_title = self.title.replace("|", " ").replace("\n", " ").strip() or "日程提醒"
        return (
            f"phone_alarm_card:{task_id}|{safe_title}|{self.fire_date}|"
            f"{self.hour:02d}:{self.minute:02d}|{self.repeat_rule}|{1 if self.is_alarm else 0}"
        )


def is_phone_alarm_or_reminder_intent(text: str) -> bool:
    t = text.strip()
    if not t:
        return False
    # 排除天气/画图/视频/查询等非设提醒场景
    if any(k in t for k in ("天气", "气温", "画一张", "生成视频", "生视频", "做个视频")):
        return False
    has_alarm_word = any(k in t for k in ("闹钟", "叫醒", "叫我起床", "定个提醒", "设个提醒", "设置提醒", "建个提醒"))
    has_time_expr = bool(
        re.search(r"(\d{1,2}\s*[:：]\s*\d{2}|[零〇一二两三四五六七八九十\d]{1,3}\s*点)", t)
    )
    has_remind_verb = any(
        k in t for k in ("提醒", "闹钟", "叫我", "日程", "日历", "开会", "起床", "吃药", "预约", "预定", "手机上")
    )
    return has_alarm_word or (has_time_expr and has_remind_verb)


def parse_chinese_alarm_or_reminder(
    text: str,
    now: datetime | None = None,
) -> ParsedPhoneReminder:
    """
    将自然中文闹钟/日程指令解析为可直接写入 Android 时钟、iOS EventKit 与标准 .ics 的结构化时间。
    示例：
    - "定个明天早上9点的开会闹钟" -> title="开会", 09:00, 明天, repeat=NONE, is_alarm=True
    - "每天上午9点半提醒我开会" -> title="开会", 09:30, repeat=DAILY
    - "工作日早上8点叫我起床" -> title="起床", 08:00, repeat=WEEKDAYS, is_alarm=True
    """
    ref_now = now or datetime.now(_CN_TZ)
    t = text.strip()

    # 1) 重复周期识别
    repeat_rule = "NONE"
    if any(k in t for k in ("工作日", "周一到周五", "周一至周五")):
        repeat_rule = "WEEKDAYS"
    elif any(k in t for k in ("每天", "每日", "每早", "每晚", "天天")):
        repeat_rule = "DAILY"
    elif any(k in t for k in ("每周", "每星期")):
        repeat_rule = "WEEKLY"

    # 2) 日期偏移识别
    day_offset = 0
    if "大后天" in t:
        day_offset = 3
    elif "后天" in t:
        day_offset = 2
    elif any(k in t for k in ("明天", "明早", "明晚", "明日")):
        day_offset = 1

    # 3) 时分解析（先匹配 HH:MM，再匹配「X点半 / X点Y分 / X点」）
    hour: int | None = None
    minute = 0

    m_colon = re.search(r"(\d{1,2})\s*[:：]\s*(\d{1,2})", t)
    if m_colon:
        hour = int(m_colon.group(1))
        minute = int(m_colon.group(2))
    else:
        m_cn = re.search(
            r"([零〇一二两三四五六七八九十\d]{1,3})\s*点(?:\s*(半|一刻|三刻|[零〇一二两三四五六七八九十\d]{1,3})\s*分?)?",
            t,
        )
        if m_cn:
            hour = _parse_cn_num(m_cn.group(1))
            min_tok = (m_cn.group(2) or "").strip()
            if min_tok == "半":
                minute = 30
            elif min_tok == "一刻":
                minute = 15
            elif min_tok == "三刻":
                minute = 45
            elif min_tok:
                parsed_min = _parse_cn_num(min_tok)
                if parsed_min is not None:
                    minute = parsed_min

    # 4) 上午/下午/晚上 12->24 小时换算
    is_pm_hint = any(k in t for k in ("下午", "傍晚", "晚上", "明晚", "今晚", "每晚", "夜里"))
    is_noon_hint = "中午" in t
    if hour is None:
        hour = 20 if is_pm_hint else (12 if is_noon_hint else 9)
        minute = 0
    else:
        if is_pm_hint and 1 <= hour <= 11:
            hour += 12
        elif is_noon_hint and 1 <= hour <= 5:
            hour += 12
    hour = max(0, min(23, hour))
    minute = max(0, min(59, minute))

    target_date = ref_now.date() + timedelta(days=day_offset)
    # 如果没写“明天/每天”，且目标时刻在今天已经过去，自动顺延到明天
    if day_offset == 0 and repeat_rule == "NONE":
        candidate_dt = datetime(target_date.year, target_date.month, target_date.day, hour, minute, tzinfo=_CN_TZ)
        if candidate_dt <= ref_now:
            target_date = target_date + timedelta(days=1)

    fire_date = target_date.strftime("%Y-%m-%d")
    is_alarm = any(k in t for k in ("闹钟", "叫醒", "起床", "叫我"))

    # 5) 清洗提取事件标题
    cleaned = t
    cleaned = re.sub(r"(\d{1,2}\s*[:：]\s*\d{1,2})", " ", cleaned)
    cleaned = re.sub(
        r"[零〇一二两三四五六七八九十\d]{1,3}\s*点(?:\s*(?:半|一刻|三刻|[零〇一二两三四五六七八九十\d]{1,3})\s*分?)?",
        " ",
        cleaned,
    )
    for noise in (
        "帮我",
        "请帮我",
        "麻烦",
        "给我",
        "在手机上",
        "手机上",
        "手机里",
        "系统里",
        "预定一个",
        "预定个",
        "预定",
        "设置一个",
        "设置个",
        "设置",
        "设一个",
        "设个",
        "定一个",
        "定个",
        "建一个",
        "建个",
        "工作日",
        "周一到周五",
        "周一至周五",
        "每天",
        "每日",
        "每早",
        "每晚",
        "每周",
        "大后天",
        "后天",
        "明天",
        "明早",
        "明晚",
        "今天",
        "今晚",
        "早上",
        "早晨",
        "上午",
        "中午",
        "下午",
        "傍晚",
        "晚上",
        "夜里",
        "准时",
        "提醒我",
        "叫我",
        "的闹钟",
        "闹钟",
        "的提醒",
        "提醒",
        "日程",
        "日历",
        "同步到手机",
        "写进手机",
        "写入手机",
    ):
        cleaned = cleaned.replace(noise, " ")
    cleaned = re.sub(r"[，。,.！!？?：:、~～的了啊呀吧呢嘛]+", " ", cleaned).strip()
    cleaned = re.sub(r"\s+", " ", cleaned)
    event_title = cleaned[:28] if cleaned else ("手机闹钟" if is_alarm else "日程提醒")

    if repeat_rule == "DAILY":
        sched_disp = f"每天 {hour:02d}:{minute:02d}"
    elif repeat_rule == "WEEKDAYS":
        sched_disp = f"工作日 {hour:02d}:{minute:02d}"
    elif repeat_rule == "WEEKLY":
        sched_disp = f"每周 {hour:02d}:{minute:02d}"
    else:
        if target_date == ref_now.date():
            day_word = "今天"
        elif target_date == ref_now.date() + timedelta(days=1):
            day_word = "明天"
        elif target_date == ref_now.date() + timedelta(days=2):
            day_word = "后天"
        else:
            day_word = f"{target_date.month}月{target_date.day}日"
        sched_disp = f"{day_word} {hour:02d}:{minute:02d}"

    return ParsedPhoneReminder(
        title=event_title,
        fire_date=fire_date,
        hour=hour,
        minute=minute,
        repeat_rule=repeat_rule,
        is_alarm=is_alarm,
        schedule_display=sched_disp,
    )


def _ics_escape(val: str) -> str:
    return (
        val.replace("\\", "\\\\")
        .replace(";", "\\;")
        .replace(",", "\\,")
        .replace("\r\n", "\\n")
        .replace("\n", "\\n")
    )


def _vtimezone_shanghai_lines() -> list[str]:
    return [
        "BEGIN:VTIMEZONE",
        "TZID:Asia/Shanghai",
        "X-LIC-LOCATION:Asia/Shanghai",
        "BEGIN:STANDARD",
        "TZOFFSETFROM:+0800",
        "TZOFFSETTO:+0800",
        "TZNAME:CST",
        "DTSTART:19700101T000000",
        "END:STANDARD",
        "END:VTIMEZONE",
    ]


def _build_vevent_lines(
    *,
    uid: str,
    title: str,
    fire_date: str,
    hour: int,
    minute: int,
    repeat_rule: str,
    is_alarm: bool,
    description: str = "由 Samesoul 3.0 个人 AI 智能体创建，已同步至手机系统日历提醒。",
) -> list[str]:
    try:
        d = datetime.strptime(fire_date, "%Y-%m-%d")
    except ValueError:
        d = datetime.now(_CN_TZ)
    start_dt = datetime(d.year, d.month, d.day, max(0, min(23, hour)), max(0, min(59, minute)), 0)
    end_dt = start_dt + timedelta(minutes=30)
    dtstamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")

    lines = [
        "BEGIN:VEVENT",
        f"UID:{_ics_escape(uid)}@samesoul.ai",
        f"DTSTAMP:{dtstamp}",
        f"DTSTART;TZID=Asia/Shanghai:{start_dt.strftime('%Y%m%dT%H%M%S')}",
        f"DTEND;TZID=Asia/Shanghai:{end_dt.strftime('%Y%m%dT%H%M%S')}",
        f"SUMMARY:{_ics_escape(('⏰ ' if is_alarm else '🔔 ') + title)}",
        f"DESCRIPTION:{_ics_escape(description)}",
        "STATUS:CONFIRMED",
    ]
    rr = (repeat_rule or "NONE").upper()
    if rr == "DAILY":
        lines.append("RRULE:FREQ=DAILY")
    elif rr == "WEEKDAYS":
        lines.append("RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR")
    elif rr == "WEEKLY":
        lines.append("RRULE:FREQ=WEEKLY")

    # 到点强响铃 + 提前 10 分钟预提醒
    lines.extend(
        [
            "BEGIN:VALARM",
            "ACTION:DISPLAY",
            f"DESCRIPTION:{_ics_escape(title)}",
            "TRIGGER:PT0M",
            "END:VALARM",
            "BEGIN:VALARM",
            "ACTION:DISPLAY",
            f"DESCRIPTION:{_ics_escape(title + '（10分钟后开始）')}",
            "TRIGGER:-PT10M",
            "END:VALARM",
            "END:VEVENT",
        ]
    )
    return lines


def build_single_event_ics(
    *,
    task_id: str,
    title: str,
    fire_date: str,
    hour: int,
    minute: int,
    repeat_rule: str = "NONE",
    is_alarm: bool = True,
) -> str:
    lines = [
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//Samesoul 3.0//Phone Reminder Sync//ZH",
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "X-WR-CALNAME:Samesoul 提醒与闹钟",
        "X-WR-TIMEZONE:Asia/Shanghai",
        *_vtimezone_shanghai_lines(),
        *_build_vevent_lines(
            uid=task_id,
            title=title,
            fire_date=fire_date,
            hour=hour,
            minute=minute,
            repeat_rule=repeat_rule,
            is_alarm=is_alarm,
        ),
        "END:VCALENDAR",
        "",
    ]
    return "\r\n".join(lines)


def build_calendar_feed_ics(records: list[Any]) -> str:
    """生成可供 iPhone / Android 系统日历永久订阅的 webcal:// 实时 .ics 流。"""
    lines = [
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//Samesoul 3.0//Live Calendar Subscription//ZH",
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "X-WR-CALNAME:小同 · Samesoul 提醒",
        "X-WR-TIMEZONE:Asia/Shanghai",
        "REFRESH-INTERVAL;VALUE=DURATION:PT15M",
        "X-PUBLISHED-TTL:PT15M",
        *_vtimezone_shanghai_lines(),
    ]
    now_str = datetime.now(_CN_TZ).strftime("%Y-%m-%d")
    for rec in records:
        if not getattr(rec, "active", True):
            continue
        fire_date = getattr(rec, "fire_date", None) or now_str
        hour = getattr(rec, "fire_hour", None)
        minute = getattr(rec, "fire_minute", None)
        repeat_rule = getattr(rec, "repeat_rule", None) or "NONE"
        is_alarm = bool(getattr(rec, "is_alarm", True))
        if hour is None or minute is None:
            parsed = parse_chinese_alarm_or_reminder(f"{getattr(rec, 'schedule_cron', '')} {getattr(rec, 'title', '')}")
            fire_date = parsed.fire_date
            hour = parsed.hour
            minute = parsed.minute
            repeat_rule = parsed.repeat_rule
            is_alarm = parsed.is_alarm
        lines.extend(
            _build_vevent_lines(
                uid=str(getattr(rec, "id", "st_item")),
                title=str(getattr(rec, "title", "日程提醒")),
                fire_date=str(fire_date),
                hour=int(hour),
                minute=int(minute),
                repeat_rule=str(repeat_rule),
                is_alarm=is_alarm,
            )
        )
    lines.append("END:VCALENDAR")
    lines.append("")
    return "\r\n".join(lines)
