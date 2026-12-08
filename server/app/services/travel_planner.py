"""将真实高德 POI / 路线组装为可持久化的多方案卡片，不填充示例票价。"""
import base64
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
import json
import math

from jsonschema import ValidationError, validate

from app.services.amap_connector import amap_connector


TRAVEL_SCHEMA = {
    "type": "object", "additionalProperties": False,
    "properties": {
        "city": {"type": "string", "minLength": 1, "maxLength": 80},
        "origin": {"type": "string", "minLength": 1, "maxLength": 120,
                   "description": "已知出发城市中的地名；用户未给具体地址时可用市中心，并说明这是估算起点"},
        "travel_mode": {"type": "string", "enum": ["driving", "walking", "bicycling"]},
        "plans": {"type": "array", "minItems": 1, "maxItems": 3, "items": {
            "type": "object", "additionalProperties": False,
            "properties": {
                "title": {"type": "string", "minLength": 1, "maxLength": 80},
                "description": {"type": "string", "maxLength": 240},
                "stops": {"type": "array", "minItems": 1, "maxItems": 4,
                          "description": "按游览顺序列出目的地，不重复填起点；当天往返可将起点作为最后一站。",
                          "items": {"type": "string", "minLength": 1, "maxLength": 120}},
            }, "required": ["title", "stops"],
        }},
    }, "required": ["city", "origin", "plans"],
}


def _coordinate(value):
    try:
        lon, lat = map(float, str(value).split(","))
        if math.isfinite(lon) and math.isfinite(lat) and -180 <= lon <= 180 and -90 <= lat <= 90:
            return [lon, lat]
    except (ValueError, TypeError):
        pass
    return None


def _number(value):
    try:
        n = float(value)
        return n if math.isfinite(n) and n >= 0 else None
    except (ValueError, TypeError):
        return None


def _text(value):
    return value[:240] if isinstance(value, str) else ""


def _place(poi):
    point = _coordinate(poi.get("location"))
    if not point or not poi.get("name"):
        return None
    biz = poi.get("biz_ext") if isinstance(poi.get("biz_ext"), dict) else {}
    return {"id": str(poi.get("id") or ""), "name": _text(poi["name"]),
            "location": point, "address": _text(poi.get("address")),
            "district": _text(poi.get("adname")), "city": _text(poi.get("cityname")),
            "opening_hours": _text(biz.get("open_time") or biz.get("opentime")),
            "rating": _text(biz.get("rating")), "tel": _text(poi.get("tel"))}


def _route_data(result):
    raw = result.get("route")
    if result.get("isError") or not isinstance(raw, dict):
        return None
    data = raw.get("data") or raw.get("route")
    if not isinstance(data, dict):
        return None
    paths = data.get("paths")
    if isinstance(paths, list) and paths and isinstance(paths[0], dict):
        return paths[0]
    return data


def _leg(start, end, mode):
    params = {"origin": ",".join(map(str, start["location"])),
              "destination": ",".join(map(str, end["location"])), "travel_mode": mode}
    try:
        result = amap_connector.call("amap_plan_route", params)
    except Exception:
        result = {"isError": True}
    data = _route_data(result)
    leg = {"from": start["name"], "to": end["name"], "status": "unavailable",
           "distance_meters": None, "duration_seconds": None, "polyline": []}
    if data is None:
        leg["message"] = "此段路线暂未查到，请在高德地图核实"
        return leg
    leg.update(status="verified", distance_meters=_number(data.get("distance_meters", data.get("distance"))),
               duration_seconds=_number(data.get("duration_seconds", data.get("duration"))))
    raw_line = data.get("polyline_simplified") or data.get("polyline")
    if not raw_line:
        steps = data.get("steps") or []
        raw_line = ";".join(s.get("polyline", "") for s in steps if isinstance(s, dict))
    points = [p for chunk in str(raw_line or "").split(";") if (p := _coordinate(chunk))]
    # 限制卡片大小；保留首尾，避免历史消息膨胀。
    if len(points) > 400:
        points = [points[round(i * (len(points) - 1) / 399)] for i in range(400)]
    leg["polyline"] = points
    return leg


def build_travel_plan(args):
    try:
        validate(args, TRAVEL_SCHEMA)
    except ValidationError:
        return {"isError": True, "message": "需明确出发城市和起点，再提供 1～3 套实际景点方案；不能用固定示例替代。"}
    if not amap_connector.configured:
        return {"isError": True, "message": "地图服务尚未连接，暂时无法核实地点与路线。"}
    city, mode = args["city"], args.get("travel_mode", "driving")
    names = list(dict.fromkeys([args["origin"], *(n for p in args["plans"] for n in p["stops"])]))

    def search(name):
        try:
            result = amap_connector.call("amap_search_places", {"keywords": name, "city": city, "citylimit": name == args["origin"]})
        except Exception:
            return name, None
        if result.get("isError"):
            return name, None
        candidates = [_place(p) for p in result.get("pois", []) if isinstance(p, dict)]
        candidates = [p for p in candidates if p]
        exact = next((p for p in candidates if p["name"] == name), None)
        return name, exact or next(iter(candidates), None)

    with ThreadPoolExecutor(max_workers=4) as pool:
        places = dict(pool.map(search, names))
    if places[args["origin"]] is None:
        return {"isError": True, "message": f"尚未核实出发地点「{args['origin']}」，请补充城市或更明确的地名。"}
    plans = []
    missing = []
    for proposed in args["plans"]:
        unresolved = [n for n in proposed["stops"] if places[n] is None]
        if unresolved:
            missing.extend(unresolved)
            continue
        stops = []
        for place in [places[args["origin"]], *[places[n] for n in proposed["stops"]]]:
            if stops and ((place["id"] and place["id"] == stops[-1]["id"]) or
                          (place["name"] == stops[-1]["name"] and place["location"] == stops[-1]["location"])):
                continue
            stops.append(place)
        if len(stops) < 2:
            continue
        pairs = list(zip(stops, stops[1:]))
        with ThreadPoolExecutor(max_workers=4) as pool:
            legs = list(pool.map(lambda pair: _leg(*pair, mode), pairs))
        def total(field):
            return sum(l[field] for l in legs) if all(l[field] is not None for l in legs) else None
        plans.append({"title": proposed["title"], "description": proposed.get("description", ""),
                      "stops": stops, "legs": legs, "distance_meters": total("distance_meters"),
                      "duration_seconds": total("duration_seconds"),
                      "status": "verified" if all(l["status"] == "verified" for l in legs) else "partial"})
    if not plans:
        return {"isError": True, "message": "这些景点暂未查到明确地点，请确认名称后重试。", "unresolved_places": missing}
    payload = {"version": 1, "city": city, "travel_mode": mode, "source": "高德地图 / 百炼",
               "checked_at": datetime.now(timezone.utc).isoformat(), "plans": plans,
               "unresolved_places": list(dict.fromkeys(missing))}
    return {"isError": False, "plan": payload,
            "message": f"已生成 {len(plans)} 套行程卡片；车程仅为路段估算，不含游玩与停留，未查询到的路线会明确标注。"}


def travel_descriptor(payload):
    encoded = base64.urlsafe_b64encode(json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode()).decode()
    return f"travel_plan:{encoded}"
