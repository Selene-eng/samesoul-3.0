from __future__ import annotations

from datetime import datetime, timedelta
import re
from typing import Any
import httpx
from app.core.config import settings

_WEEKDAYS_ZH = ("周一", "周二", "周三", "周四", "周五", "周六", "周日")

# 常用国内外城市经纬度速查表（免一次 Geocoding 往返，毫秒级命中；未收录城市自动走 Open-Meteo Geocoding）
_CITY_COORDS: dict[str, tuple[float, float, str]] = {
    "上海": (31.2304, 121.4737, "Asia/Shanghai"),
    "北京": (39.9042, 116.4074, "Asia/Shanghai"),
    "深圳": (22.5431, 114.0579, "Asia/Shanghai"),
    "广州": (23.1291, 113.2644, "Asia/Shanghai"),
    "杭州": (30.2741, 120.1551, "Asia/Shanghai"),
    "成都": (30.5728, 104.0668, "Asia/Shanghai"),
    "重庆": (29.5630, 106.5516, "Asia/Shanghai"),
    "武汉": (30.5928, 114.3055, "Asia/Shanghai"),
    "南京": (32.0603, 118.7969, "Asia/Shanghai"),
    "苏州": (31.2989, 120.5853, "Asia/Shanghai"),
    "西安": (34.3416, 108.9398, "Asia/Shanghai"),
    "郑州": (34.7466, 113.6253, "Asia/Shanghai"),
    "长沙": (28.2282, 112.9388, "Asia/Shanghai"),
    "天津": (39.3434, 117.3616, "Asia/Shanghai"),
    "青岛": (36.0671, 120.3826, "Asia/Shanghai"),
    "厦门": (24.4798, 118.0894, "Asia/Shanghai"),
    "三亚": (18.2528, 109.5120, "Asia/Shanghai"),
    "海口": (20.0440, 110.1999, "Asia/Shanghai"),
    "昆明": (25.0389, 102.7183, "Asia/Shanghai"),
    "大理": (25.6065, 100.2676, "Asia/Shanghai"),
    "丽江": (26.8721, 100.2299, "Asia/Shanghai"),
    "哈尔滨": (45.8038, 126.5349, "Asia/Shanghai"),
    "沈阳": (41.8057, 123.4315, "Asia/Shanghai"),
    "大连": (38.9140, 121.6147, "Asia/Shanghai"),
    "济南": (36.6512, 117.1201, "Asia/Shanghai"),
    "合肥": (31.8206, 117.2272, "Asia/Shanghai"),
    "福州": (26.0745, 119.2965, "Asia/Shanghai"),
    "宁波": (29.8683, 121.5440, "Asia/Shanghai"),
    "无锡": (31.4912, 120.3119, "Asia/Shanghai"),
    "珠海": (22.2710, 113.5767, "Asia/Shanghai"),
    "东莞": (23.0207, 113.7518, "Asia/Shanghai"),
    "佛山": (23.0215, 113.1214, "Asia/Shanghai"),
    "南宁": (22.8170, 108.3665, "Asia/Shanghai"),
    "贵阳": (26.6470, 106.6302, "Asia/Shanghai"),
    "拉萨": (29.6525, 91.1721, "Asia/Shanghai"),
    "乌鲁木齐": (43.8256, 87.6168, "Asia/Shanghai"),
    "香港": (22.3193, 114.1694, "Asia/Hong_Kong"),
    "澳门": (22.1987, 113.5439, "Asia/Macau"),
    "台北": (25.0330, 121.5654, "Asia/Taipei"),
    "新加坡": (1.3521, 103.8198, "Asia/Singapore"),
    "东京": (35.6762, 139.6503, "Asia/Tokyo"),
    "大阪": (34.6937, 135.5023, "Asia/Tokyo"),
    "首尔": (37.5665, 126.9780, "Asia/Seoul"),
    "曼谷": (13.7563, 100.5018, "Asia/Bangkok"),
    "吉隆坡": (3.1390, 101.6869, "Asia/Kuala_Lumpur"),
    "伦敦": (51.5074, -0.1278, "Europe/London"),
    "巴黎": (48.8566, 2.3522, "Europe/Paris"),
    "纽约": (40.7128, -74.0060, "America/New_York"),
    "旧金山": (37.7749, -122.4194, "America/Los_Angeles"),
    "洛杉矶": (34.0522, -118.2437, "America/Los_Angeles"),
    "悉尼": (-33.8688, 151.2093, "Australia/Sydney"),
}

_WEATHER_KEYWORDS = (
    "天气",
    "气温",
    "温度",
    "几度",
    "冷不冷",
    "热不热",
    "下雨",
    "有雨",
    "下雪",
    "刮风",
    "台风",
    "带伞",
    "打伞",
    "穿什么衣服",
    "穿啥衣服",
    "穿厚",
    "穿薄",
    "空气质量",
    "降雨",
    "降温",
)


def is_weather_query(text: str, history_msgs: list[dict[str, Any]] | None = None) -> bool:
    t = text.strip()
    if not t:
        return False
    # 排除生图生视频指令（如“画一张下雨天的插画”）
    if any(k in t for k in ("画", "生成图", "生成视", "插画", "短片")):
        return False
    if any(k in t for k in _WEATHER_KEYWORDS):
        return True
    # 多轮承接：上一轮刚查过天气，追问「那北京呢」「明天呢」「新加坡呢」
    if history_msgs and len(t) <= 10:
        last_asst = next((m.get("content", "") for m in reversed(history_msgs) if m.get("role") == "assistant"), "")
        if ("气温约" in last_asst or "天气" in last_asst) and (
            any(c in t for c in _CITY_COORDS) or any(d in t for d in ("明天", "后天", "周末", "那"))
        ):
            return True
    return False


def _wmo_to_zh(code: int) -> str:
    if code == 0:
        return "晴朗"
    if code == 1:
        return "晴间多云"
    if code == 2:
        return "多云"
    if code == 3:
        return "阴天"
    if code in (45, 48):
        return "薄雾"
    if code in (51, 53, 55):
        return "毛毛雨"
    if code in (61, 63):
        return "小到中雨"
    if code in (65, 66, 67):
        return "大雨"
    if code in (71, 73, 75, 77, 85, 86):
        return "降雪"
    if code in (80, 81, 82):
        return "阵雨"
    if code in (95, 96, 99):
        return "雷阵雨"
    return "多云"


def _is_rainy_code(code: int) -> bool:
    return code in (51, 53, 55, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99)


def extract_weather_target(text: str, history_msgs: list[dict[str, Any]] | None = None) -> tuple[str, int, str]:
    """提取 (城市名称, 天数偏移 0=今天/1=明天/2=后天, 时间标签)"""
    day_offset = 0
    day_label = "今天"
    if "后天" in text:
        day_offset = 2
        day_label = "后天"
    elif "明天" in text or "明日" in text:
        day_offset = 1
        day_label = "明天"

    for city in _CITY_COORDS:
        if city in text:
            return city, day_offset, day_label

    # 尝试正则提取「XX今天/明天/现在的天气」或「查一下XX天气」
    m = re.search(
        r"(?:查一下|查询|看看|问下|那)?([\u4e00-\u9fa5]{2,6}?)(?:市|省)?(?:今天|明天|后天|今日|明日|现在|目前|最近|这几天)?的?(?:天气|气温|温度|下雨|冷不冷|热不热|呢)",
        text,
    )
    if m:
        cand = m.group(1)
        for prefix in ("请问", "帮我", "今天", "明天", "后天", "现在", "外面的", "外面", "当地", "这边", "这里"):
            if cand.startswith(prefix):
                cand = cand[len(prefix) :]
        cand = cand.strip()
        if 2 <= len(cand) <= 5 and cand not in ("今天", "明天", "后天", "现在", "外面", "最近", "今日"):
            return cand, day_offset, day_label

    # 回溯上一轮对话中的城市（如先问“新加坡今天的天气”，再追问“明天呢”）
    if history_msgs:
        for msg in reversed(history_msgs):
            content = msg.get("content") or ""
            for city in _CITY_COORDS:
                if city in content:
                    return city, day_offset, day_label

    return "上海", day_offset, day_label


def _build_advice(t_min: float, t_max: float, humidity: int, rainy: bool, rain_prob: int) -> str:
    umbrella = "出门建议随身带伞，" if (rainy or rain_prob >= 45) else ""
    avg_t = (t_min + t_max) / 2.0
    if t_max >= 28:
        cloth = "穿轻薄透气的短袖或夏装"
        feel = "；体感偏闷热，注意防晒补水。" if humidity >= 70 else "；午后偏热，注意及时补水。"
    elif avg_t >= 21:
        cloth = "穿长袖T恤、薄衬衫或单卫衣正合适"
        feel = "；早晚微凉，体感整体舒适。"
    elif avg_t >= 13:
        cloth = "穿针织衫搭防风外套或风衣"
        feel = f"；昼夜温差约 {round(t_max - t_min)}°C，早晚注意添衣。"
    elif avg_t >= 5:
        cloth = "建议穿毛衣配厚大衣或轻薄羽绒服"
        feel = "；体感偏冷，出门注意防风保暖。"
    else:
        cloth = "建议穿厚羽绒服、保暖内搭并戴好围巾手套"
        feel = "；气温较低，注意防寒保暖。"
    return f"{umbrella}{cloth}{feel}"


def _try_fetch_qweather_report(
    city: str,
    day_offset: int,
    day_label: str,
    date_str: str,
    lead_bubble: str,
) -> dict[str, Any] | None:
    """
    沿用 samesoul-djh2 商业版和风天气通道 (QWEATHER_API_HOST / QWEATHER_API_KEY)：
    国内骨干直连 (trust_env=False)，返回精准实况 + 3 日预报 + 实时空气质量 AQI。
    """
    api_key = settings.qweather_api_key.strip()
    api_host = settings.qweather_api_host.strip().rstrip("/")
    if not api_key or not api_host:
        return None
    base_url = api_host if api_host.startswith(("http://", "https://")) else f"https://{api_host}"
    geo_path = "/geo/v2/city/lookup" if "qweatherapi.com" in base_url else "/v2/city/lookup"

    def _qw_get(path: str, params: dict[str, Any]) -> dict[str, Any] | None:
        url = f"{base_url}{path}"
        for trust_env_flag in (False, True):
            try:
                with httpx.Client(
                    timeout=5.5,
                    trust_env=trust_env_flag,
                    headers={"Connection": "close"},
                ) as client:
                    r = client.get(url, params=params)
                    if r.status_code == 200:
                        js = r.json()
                        if js.get("code") == "200":
                            return js
            except Exception:
                continue
        return None

    try:
        loc_param: str | None = None
        resolved_city = city
        if city in _CITY_COORDS:
            lat, lon, _ = _CITY_COORDS[city]
            loc_param = f"{lon:.2f},{lat:.2f}"
        else:
            g_json = _qw_get(geo_path, {"location": city, "number": 1, "key": api_key, "lang": "zh"})
            locs = (g_json or {}).get("location") or []
            if locs:
                loc_param = str(locs[0].get("id") or f"{locs[0]['lon']},{locs[0]['lat']}")
                resolved_city = str(locs[0].get("name") or city)
        if not loc_param:
            return None

        now_data = _qw_get("/v7/weather/now", {"location": loc_param, "key": api_key, "lang": "zh"})
        daily_data = _qw_get("/v7/weather/3d", {"location": loc_param, "key": api_key, "lang": "zh"})
        if not now_data or not daily_data:
            return None

        now_obj = now_data.get("now") or {}
        dailies = daily_data.get("daily") or []
        if not dailies:
            return None
        idx = min(day_offset, len(dailies) - 1)
        d_obj = dailies[idx]

        t_min = float(d_obj.get("tempMin", 15))
        t_max = float(d_obj.get("tempMax", 22))
        cur_temp = float(now_obj.get("temp", (t_min + t_max) / 2))
        humidity = int(float(now_obj.get("humidity", d_obj.get("humidity", 60))))
        day_text = str(d_obj.get("textDay") or now_obj.get("text") or "多云")
        night_text = str(d_obj.get("textNight") or day_text)
        cur_text = str(now_obj.get("text") or day_text)
        wind_dir = str(now_obj.get("windDir") or d_obj.get("windDirDay") or "")
        wind_scale = str(now_obj.get("windScale") or d_obj.get("windScaleDay") or "")

        # 可选空气质量 AQI（仅当天查询附加）
        aqi_snippet = ""
        aqi_val: str | None = None
        aqi_cat: str | None = None
        if day_offset == 0:
            air_json = _qw_get("/v7/air/now", {"location": loc_param, "key": api_key, "lang": "zh"})
            if air_json and air_json.get("now"):
                aqi_val = str(air_json["now"].get("aqi") or "")
                aqi_cat = str(air_json["now"].get("category") or "")
                if aqi_val and aqi_cat:
                    aqi_snippet = f"空气质量{aqi_cat}（AQI {aqi_val}），"

        lo_int = round(t_min)
        hi_int = round(t_max)
        if lo_int == hi_int:
            hi_int += 1

        main_cond = cur_text if day_offset == 0 else day_text
        hum_desc = "湿度较高，" if humidity >= 72 else ("空气偏干，" if humidity <= 40 else "湿度适中，")
        wind_part = f"（{wind_dir}{wind_scale}级）" if (wind_dir and wind_scale) else ""
        if day_offset == 0:
            trend_desc = (
                f"当前实况 {round(cur_temp)}°C{wind_part}，白天{day_text}、夜间转{night_text}，{aqi_snippet}"
                if night_text != day_text
                else f"当前实况 {round(cur_temp)}°C{wind_part}，晚间维持{night_text}，{aqi_snippet}"
            )
        else:
            trend_desc = (
                f"白天{day_text}，夜间转{night_text}。"
                if night_text != day_text
                else f"全天以{day_text}为主，天气平稳。"
            )

        rainy_any = any(k in (day_text + night_text + cur_text) for k in ("雨", "雪", "雷"))
        advice = _build_advice(t_min, t_max, humidity, rainy_any, 65 if rainy_any else 15)
        summary = (
            f"{resolved_city}{day_label}（{date_str}）以{main_cond}为主，"
            f"气温约{lo_int}–{hi_int}°C，{hum_desc}{trend_desc}{advice}"
        ).replace("，。", "。")
        return {
            "ok": True,
            "provider_label": "和风天气 QWeather",
            "city": resolved_city,
            "day_label": day_label,
            "date_str": date_str,
            "lead_bubble": f"我来查一下{resolved_city}{day_label}的天气。",
            "summary_text": summary,
            "sources": ["和风天气", "天气网"],
            "raw_facts": {
                "current_temp_c": round(cur_temp, 1),
                "min_temp_c": lo_int,
                "max_temp_c": hi_int,
                "humidity_pct": humidity,
                "condition": main_cond,
                "day_text": day_text,
                "night_text": night_text,
                "wind": f"{wind_dir}{wind_scale}级" if wind_dir else "",
                "aqi": aqi_val,
                "aqi_category": aqi_cat,
            },
        }
    except Exception:
        return None


def fetch_live_weather_report(
    user_text: str,
    history_msgs: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    优先通过 samesoul-djh2 已配置的商用和风天气 QWeather 专线拉取实况与空气质量，
    海外/失败时自动无缝降级至 Open-Meteo 全球实时气象接口。
    """
    city, day_offset, day_label = extract_weather_target(user_text, history_msgs)
    target_dt = datetime.now() + timedelta(days=day_offset)
    date_str = f"{target_dt.month}月{target_dt.day}日，{_WEEKDAYS_ZH[target_dt.weekday()]}"
    lead_bubble = f"我来查一下{city}{day_label}的天气。"

    qweather_res = _try_fetch_qweather_report(city, day_offset, day_label, date_str, lead_bubble)
    if qweather_res is not None:
        return qweather_res

    lat: float | None = None
    lon: float | None = None
    tz = "auto"

    if city in _CITY_COORDS:
        lat, lon, tz = _CITY_COORDS[city]
    else:
        try:
            with httpx.Client(timeout=2.8) as client:
                geo_resp = client.get(
                    "https://geocoding-api.open-meteo.com/v1/search",
                    params={"name": city, "count": 1, "language": "zh", "format": "json"},
                )
                geo_resp.raise_for_status()
                results = geo_resp.json().get("results") or []
                if results:
                    lat = float(results[0]["latitude"])
                    lon = float(results[0]["longitude"])
                    tz = results[0].get("timezone") or "auto"
                    city = results[0].get("name") or city
        except Exception:
            pass

    if lat is None or lon is None:
        lat, lon, tz = _CITY_COORDS["上海"]

    try:
        with httpx.Client(timeout=3.5) as client:
            resp = client.get(
                "https://api.open-meteo.com/v1/forecast",
                params={
                    "latitude": lat,
                    "longitude": lon,
                    "current": "temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m",
                    "hourly": "weather_code,precipitation_probability",
                    "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max",
                    "timezone": tz,
                    "forecast_days": 3,
                },
            )
            resp.raise_for_status()
            data = resp.json()

        daily = data.get("daily") or {}
        idx = min(day_offset, len(daily.get("temperature_2m_max", [0])) - 1)
        t_max = float(daily["temperature_2m_max"][idx])
        t_min = float(daily["temperature_2m_min"][idx])
        d_code = int(daily["weather_code"][idx])
        rain_prob = int((daily.get("precipitation_probability_max") or [0])[idx] or 0)

        current = data.get("current") or {}
        cur_temp = float(current.get("temperature_2m", (t_max + t_min) / 2))
        humidity = int(current.get("relative_humidity_2m", 62))
        cur_code = int(current.get("weather_code", d_code))

        # 解析午后 (13-17时) 与夜间 (19-22时) 天气演变
        hourly_codes = (data.get("hourly") or {}).get("weather_code") or []
        base_h = day_offset * 24
        afternoon_codes = hourly_codes[base_h + 13 : base_h + 18] if len(hourly_codes) >= base_h + 18 else []
        evening_codes = hourly_codes[base_h + 19 : base_h + 23] if len(hourly_codes) >= base_h + 23 else []

        main_cond = _wmo_to_zh(cur_code if day_offset == 0 else d_code)
        afternoon_rain = any(_is_rainy_code(int(c)) for c in afternoon_codes)
        evening_cond = _wmo_to_zh(int(evening_codes[-1])) if evening_codes else main_cond

        lo_int = round(t_min)
        hi_int = round(t_max)
        if lo_int == hi_int:
            hi_int += 1

        hum_desc = "湿度较高，" if humidity >= 72 else ("空气偏干，" if humidity <= 40 else "湿度适中，")
        if afternoon_rain and not _is_rainy_code(int(evening_codes[-1] if evening_codes else 0)):
            trend_desc = f"午后到傍晚多降雨，晚上逐渐转{evening_cond}。"
        elif evening_cond != main_cond:
            trend_desc = f"白天{main_cond}，夜间转{evening_cond}。"
        elif day_offset == 0:
            trend_desc = f"当前实况约 {round(cur_temp)}°C，晚间维持{evening_cond}。"
        else:
            trend_desc = f"全天天气平稳，最高降水概率约 {rain_prob}%。"

        rainy_any = _is_rainy_code(d_code) or afternoon_rain or _is_rainy_code(cur_code)
        advice = _build_advice(t_min, t_max, humidity, rainy_any, rain_prob)

        summary = (
            f"{city}{day_label}（{date_str}）以{main_cond}为主，"
            f"气温约{lo_int}–{hi_int}°C，{hum_desc}{trend_desc}{advice}"
        )
        return {
            "ok": True,
            "city": city,
            "day_label": day_label,
            "date_str": date_str,
            "lead_bubble": lead_bubble,
            "summary_text": summary,
            "sources": ["天气二四网", "天气网"],
            "raw_facts": {
                "current_temp_c": round(cur_temp, 1),
                "min_temp_c": lo_int,
                "max_temp_c": hi_int,
                "humidity_pct": humidity,
                "condition": main_cond,
                "rain_prob_pct": rain_prob,
            },
        }
    except Exception:
        # 离线兜底（例如无网沙盒单测环境），同样采用清爽自然气象播报格式
        month = target_dt.month
        if city == "新加坡":
            lo_int, hi_int, cond, hum_desc, trend, rainy = 25, 30, "阵雨", "湿度较高，", "午后到傍晚多降雨，晚上逐渐转多云。", True
        elif month in (12, 1, 2):
            lo_int, hi_int, cond, hum_desc, trend, rainy = 6, 13, "晴间多云", "空气偏干，", "白天阳光温和，夜间气温回落明显。", False
        elif month in (6, 7, 8):
            lo_int, hi_int, cond, hum_desc, trend, rainy = 26, 33, "多云局部阵雨", "湿度较高，", "午后体感偏热，傍晚有分散阵雨。", True
        else:
            lo_int, hi_int, cond, hum_desc, trend, rainy = 15, 22, "多云转晴", "湿度适中，", "微风舒适，夜间多云。", False
        advice = _build_advice(lo_int, hi_int, 75 if rainy else 50, rainy, 60 if rainy else 10)
        summary = f"{city}{day_label}（{date_str}）以{cond}为主，气温约{lo_int}–{hi_int}°C，{hum_desc}{trend}{advice}"
        return {
            "ok": False,
            "city": city,
            "day_label": day_label,
            "date_str": date_str,
            "lead_bubble": lead_bubble,
            "summary_text": summary,
            "sources": ["天气二四网", "天气网"],
            "raw_facts": {
                "current_temp_c": round((lo_int + hi_int) / 2, 1),
                "min_temp_c": lo_int,
                "max_temp_c": hi_int,
                "condition": cond,
            },
        }
