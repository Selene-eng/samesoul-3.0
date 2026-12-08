"""高德云图的真实只读连接器：通过已授权的百炼 AutoMCP 查询地点与路线。

连接状态由业务接口验收产生，配置开关和 MCP 握手不等于授权成功。
"""
import json
import threading
import time

from jsonschema import ValidationError, validate

from app.core.config import settings


PLACE_SCHEMA = {
    "type": "object", "additionalProperties": False,
    "properties": {"keywords": {"type": "string", "minLength": 1, "maxLength": 120},
                   "city": {"type": "string", "maxLength": 80},
                   "citylimit": {"type": "boolean"}},
    "required": ["keywords"],
}
ROUTE_SCHEMA = {
    "type": "object", "additionalProperties": False,
    "properties": {
        "origin": {"type": "string", "pattern": r"^-?\d+(?:\.\d+)?,-?\d+(?:\.\d+)?$"},
        "destination": {"type": "string", "pattern": r"^-?\d+(?:\.\d+)?,-?\d+(?:\.\d+)?$"},
        "travel_mode": {"type": "string", "enum": ["walking", "driving", "bicycling", "transit", "distance_only"]},
        "origin_city": {"type": "string", "pattern": r"^\d+$", "description": "仅公交需要，城市数字 citycode，不填中文城市名"},
        "destination_city": {"type": "string", "pattern": r"^\d+$", "description": "仅公交需要，城市数字 citycode"},
        "strategy": {"type": "integer", "minimum": 0, "maximum": 45},
        "distance_type": {"type": "string", "enum": ["0", "1", "3"]},
    }, "required": ["origin", "destination", "travel_mode"],
}


def mcp_business_payload(result: dict) -> dict | None:
    if not isinstance(result, dict) or result.get("isError"):
        return None
    if isinstance(result.get("structuredContent"), dict):
        return result["structuredContent"]
    for block in result.get("content") or []:
        if isinstance(block, dict) and block.get("type") == "text":
            try:
                payload = json.loads(block.get("text"))
                if isinstance(payload, dict):
                    return payload
            except (ValueError, TypeError):
                pass
    return None


class AmapConnector:
    def __init__(self):
        self.verified_at: float | None = None
        self.last_error: str | None = None
        self._lock = threading.Lock()

    @property
    def configured(self) -> bool:
        from app.services.agent_extensions import bailian_mcp
        return settings.aliyun_amap_enabled and bailian_mcp.configured and settings.aliyun_amap_server_code in {
            s.strip() for s in settings.aliyun_mcp_allowed_servers.split(",")
        }

    def status(self) -> dict:
        return {"id": "cld_amap", "name": "高德地图（百炼）", "configured": self.configured,
                "connected": bool(self.configured and self.verified_at and not self.last_error),
                "verified_at": self.verified_at, "error": self.last_error,
                "auth_method": "bailian_service",
                "capabilities": ["地点搜索", "步行/驾车/骑行/公交路线查询"],
                "message": "已通过真实业务查询验证百炼账号调用权限" if self.configured and self.verified_at and not self.last_error else "需完成服务开通并验证真实调用"}

    def call(self, name: str, args: dict) -> dict:
        from app.services.agent_extensions import bailian_mcp
        if not self.configured:
            return {"isError": True, "error": "高德连接器未配置，请先在百炼开通地图服务"}
        tool = {"amap_search_places": ("amap_poi_search", PLACE_SCHEMA),
                "amap_plan_route": ("amap_route_plan", ROUTE_SCHEMA)}.get(name)
        if tool is None:
            return {"isError": True, "error": "不支持的高德工具"}
        try:
            validate(args, tool[1])
            if name == "amap_plan_route":
                for key in ("origin", "destination"):
                    lon, lat = map(float, args[key].split(","))
                    if not (-180 <= lon <= 180 and -90 <= lat <= 90):
                        raise ValueError("坐标越界")
        except (ValidationError, ValueError, TypeError):
            return {"isError": True, "error": "高德参数格式错误，路线坐标应为经度,纬度"}
        raw = bailian_mcp.call("call_tool", {"server_code": settings.aliyun_amap_server_code,
                                               "tool_name": tool[0], "params": args})
        payload = mcp_business_payload(raw)
        # 高德原生 success=status 1；云图路线包装 success=code 0。
        success = payload is not None and (
            str(payload.get("status")) == "1" or
            (str(payload.get("code")) == "0" and "data" in payload)
        )
        if not success:
            self.last_error = "高德业务接口未确认成功，请检查百炼服务开通、试用额度或 API Key 权限"
            return {"isError": True, "error": self.last_error}
        if name == "amap_search_places":
            data = payload.get("data")
            pois = payload.get("pois", data.get("pois") if isinstance(data, dict) else None)
            if not isinstance(pois, list) or any(
                not isinstance(poi, dict) or not poi.get("name") or not isinstance(poi.get("location"), str)
                for poi in pois
            ):
                self.last_error = "高德地点响应格式异常，尚未确认调用成功"
                return {"isError": True, "error": self.last_error}
            if pois:
                self.verified_at = time.time()
            self.last_error = None
            # 保留核心地点数据，避免图片与冗余字段挤占模型上下文。
            return {"isError": False, "source": "高德地图 / 百炼", "pois": [
                {key: poi.get(key) for key in ("id", "name", "address", "location", "cityname", "adname", "type", "biz_ext", "tel")}
                for poi in pois[:8]
            ], "total_count": payload.get("count", len(pois))}
        route_data = payload.get("data") if "data" in payload else payload.get("route")
        if route_data is None and str(payload.get("code")) == "0":
            # 无可行路线是业务无结果，不撤销已验证的账号调用权限。
            self.last_error = None
            return {"isError": False, "source": "高德地图 / 百炼", "route": None,
                    "message": "未找到可行路线，可尝试其他出行方式"}
        if not isinstance(route_data, dict) or not route_data:
            self.last_error = "高德路线响应格式异常，尚未确认调用成功"
            return {"isError": True, "error": self.last_error}
        self.verified_at = time.time()
        self.last_error = None
        return {"isError": False, "source": "高德地图 / 百炼", "route": payload}

    def verify(self) -> dict:
        with self._lock:
            result = self.call("amap_search_places", {"keywords": "东方明珠", "city": "上海", "citylimit": True})
            if result.get("isError") or not result.get("pois"):
                self.last_error = result.get("error") or "验证请求没有返回真实地点数据"
            return self.status()

    def tools(self) -> list[dict]:
        if not self.status()["connected"]:
            return []
        return [{"type": "function", "function": {"name": name, "description": description, "parameters": schema}}
                for name, description, schema in (
                    ("amap_search_places", "真实高德地点搜索，查询地址、坐标、营业信息。先搜索地点获取坐标再规划路线。", PLACE_SCHEMA),
                    ("amap_plan_route", "真实高德路线查询，起终点必须使用搜索得到的坐标；这是路线信息查询，不会下单或打车。", ROUTE_SCHEMA),
                )]


amap_connector = AmapConnector()


def connector_statuses() -> list[dict]:
    from app.services.feishu_connector import feishu_connector
    return [amap_connector.status(), feishu_connector.status(), *[
        {"id": identity, "name": name, "connected": False, "configured": False,
         "status": "setup_required", "message": "尚未配置 OAuth 应用并完成账号授权，不能标记为已连接"}
        for identity, name in (("cld_gmail", "Gmail"), ("cld_gcal", "Google 日历"))
    ]]
