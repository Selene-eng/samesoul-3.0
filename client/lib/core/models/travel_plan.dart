import 'dart:convert';
import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

class TravelStop {
  TravelStop(Map<String, dynamic> json)
    : name = json['name'] as String,
      longitude = (json['location'][0] as num).toDouble(),
      latitude = (json['location'][1] as num).toDouble(),
      address = json['address'] as String? ?? '',
      openingHours = json['opening_hours'] as String? ?? '',
      rating = json['rating'] as String? ?? '' {
    if (name.isEmpty ||
        !longitude.isFinite ||
        !latitude.isFinite ||
        longitude.abs() > 180 ||
        latitude.abs() > 90) {
      throw const FormatException('地点数据不完整');
    }
  }
  final String name, address, openingHours, rating;
  final double longitude, latitude;
  LatLng get mapPoint => gcj02ToWgs84(longitude, latitude);

  Uri get mapUri => Uri.https('uri.amap.com', '/marker', {
    'position': '$longitude,$latitude',
    'name': name,
    'coordinate': 'gaode',
    'src': 'Samesoul',
    'callnative': '0',
  });
}

class TravelLeg {
  TravelLeg(Map<String, dynamic> json)
    : verified = json['status'] == 'verified',
      distanceMeters = _metric(json['distance_meters']),
      durationSeconds = _metric(json['duration_seconds']),
      points = [
        for (final p in (json['polyline'] as List? ?? []))
          gcj02ToWgs84((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      ];
  final bool verified;
  final double? distanceMeters, durationSeconds;
  final List<LatLng> points;
}

double? _metric(dynamic value) =>
    value is num && value.isFinite && value >= 0 ? value.toDouble() : null;

class TravelOption {
  TravelOption(Map<String, dynamic> json)
    : title = json['title'] as String,
      description = json['description'] as String? ?? '',
      stops = (json['stops'] as List)
          .map((p) => TravelStop(Map<String, dynamic>.from(p)))
          .toList(),
      legs = (json['legs'] as List)
          .map((p) => TravelLeg(Map<String, dynamic>.from(p)))
          .toList(),
      distanceMeters = _metric(json['distance_meters']),
      durationSeconds = _metric(json['duration_seconds']) {
    if (stops.length < 2 ||
        stops.length > 5 ||
        legs.length != stops.length - 1) {
      throw const FormatException('行程节点不完整');
    }
  }
  final String title, description;
  final List<TravelStop> stops;
  final List<TravelLeg> legs;
  final double? distanceMeters, durationSeconds;
  bool get fullyVerified => legs.every((l) => l.verified);
  String get distanceLabel => distanceMeters == null
      ? '距离待核实'
      : '${(distanceMeters! / 1000).toStringAsFixed(1)} 公里';
  String get durationLabel {
    if (durationSeconds == null) return '车程待核实';
    final minutes = (durationSeconds! / 60).ceil();
    return minutes < 60
        ? '约 $minutes 分钟'
        : '约 ${minutes ~/ 60} 小时 ${minutes % 60} 分钟';
  }

  Uri navigationUri(int endIndex, String mode) {
    final start = stops[endIndex - 1], end = stops[endIndex];
    return Uri.https('uri.amap.com', '/navigation', {
      'from': '${start.longitude},${start.latitude},${start.name}',
      'to': '${end.longitude},${end.latitude},${end.name}',
      'mode': mode == 'walking'
          ? 'walk'
          : mode == 'bicycling'
          ? 'ride'
          : 'car',
      'coordinate': 'gaode',
      'src': 'Samesoul',
      'callnative': '0',
    });
  }
}

class TravelPlan {
  TravelPlan(Map<String, dynamic> json)
    : identity = jsonEncode(json),
      city = json['city'] as String,
      source = json['source'] as String,
      travelMode = json['travel_mode'] as String,
      checkedAt = DateTime.tryParse(json['checked_at'] as String? ?? ''),
      options = (json['plans'] as List)
          .map((p) => TravelOption(Map<String, dynamic>.from(p)))
          .toList(),
      unresolvedPlaces = (json['unresolved_places'] as List? ?? [])
          .cast<String>() {
    if (json['version'] != 1 ||
        options.isEmpty ||
        options.length > 3 ||
        !const ['driving', 'walking', 'bicycling'].contains(travelMode)) {
      throw const FormatException('行程格式不支持');
    }
  }
  final String identity, city, source, travelMode;
  final DateTime? checkedAt;
  final List<TravelOption> options;
  final List<String> unresolvedPlaces;
  String get modeLabel => travelMode == 'walking'
      ? '步行'
      : travelMode == 'bicycling'
      ? '骑行'
      : '驾车';

  static TravelPlan? fromDescriptor(String type) {
    if (!type.startsWith('travel_plan:') || type.length > 240000) return null;
    try {
      return TravelPlan(
        Map<String, dynamic>.from(
          jsonDecode(
            utf8.decode(
              base64Url.decode(
                base64Url.normalize(type.substring('travel_plan:'.length)),
              ),
            ),
          ),
        ),
      );
    } catch (_) {
      return null;
    }
  }
}

/// 高德地点为 GCJ-02，开放地图底图为 WGS-84，绘制前校正坐标。
LatLng gcj02ToWgs84(double lon, double lat) {
  if (!lon.isFinite || !lat.isFinite || lon.abs() > 180 || lat.abs() > 90) {
    throw const FormatException('无效坐标');
  }
  if (lon < 72.004 || lon > 137.8347 || lat < 0.8293 || lat > 55.8271) {
    return LatLng(lat, lon);
  }
  final x = lon - 105, y = lat - 35;
  var dLat =
      -100 +
      2 * x +
      3 * y +
      0.2 * y * y +
      0.1 * x * y +
      0.2 * math.sqrt(x.abs());
  dLat +=
      (20 * math.sin(6 * x * math.pi) + 20 * math.sin(2 * x * math.pi)) * 2 / 3;
  dLat += (20 * math.sin(y * math.pi) + 40 * math.sin(y / 3 * math.pi)) * 2 / 3;
  dLat +=
      (160 * math.sin(y / 12 * math.pi) + 320 * math.sin(y * math.pi / 30)) *
      2 /
      3;
  var dLon =
      300 + x + 2 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * math.sqrt(x.abs());
  dLon +=
      (20 * math.sin(6 * x * math.pi) + 20 * math.sin(2 * x * math.pi)) * 2 / 3;
  dLon += (20 * math.sin(x * math.pi) + 40 * math.sin(x / 3 * math.pi)) * 2 / 3;
  dLon +=
      (150 * math.sin(x / 12 * math.pi) + 300 * math.sin(x / 30 * math.pi)) *
      2 /
      3;
  final rad = lat / 180 * math.pi;
  final magic = 1 - 0.00669342162296594323 * math.pow(math.sin(rad), 2);
  final sqrtMagic = math.sqrt(magic);
  dLat =
      dLat *
      180 /
      ((6378245 * (1 - 0.00669342162296594323)) /
          (magic * sqrtMagic) *
          math.pi);
  dLon = dLon * 180 / (6378245 / sqrtMagic * math.cos(rad) * math.pi);
  return LatLng(lat - dLat, lon - dLon);
}
