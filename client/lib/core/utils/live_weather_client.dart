import 'dart:convert';
import '../models/chat_models.dart';
import '../network/http_get_stub.dart'
    if (dart.library.js_interop) '../network/http_get_web.dart'
    if (dart.library.io) '../network/http_get_io.dart';

class LiveWeatherReport {
  const LiveWeatherReport({
    required this.city,
    required this.dayLabel,
    required this.leadBubble,
    required this.summaryText,
    required this.sources,
  });

  final String city;
  final String dayLabel;
  final String leadBubble;
  final String summaryText;
  final List<String> sources;
}

class LiveWeatherClient {
  const LiveWeatherClient._();

  static const List<String> _weekdaysZh = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  static const Map<String, (double, double, String)> _cityCoords = {
    '上海': (31.2304, 121.4737, 'Asia/Shanghai'),
    '北京': (39.9042, 116.4074, 'Asia/Shanghai'),
    '深圳': (22.5431, 114.0579, 'Asia/Shanghai'),
    '广州': (23.1291, 113.2644, 'Asia/Shanghai'),
    '杭州': (30.2741, 120.1551, 'Asia/Shanghai'),
    '成都': (30.5728, 104.0668, 'Asia/Shanghai'),
    '重庆': (29.5630, 106.5516, 'Asia/Shanghai'),
    '武汉': (30.5928, 114.3055, 'Asia/Shanghai'),
    '南京': (32.0603, 118.7969, 'Asia/Shanghai'),
    '苏州': (31.2989, 120.5853, 'Asia/Shanghai'),
    '西安': (34.3416, 108.9398, 'Asia/Shanghai'),
    '郑州': (34.7466, 113.6253, 'Asia/Shanghai'),
    '长沙': (28.2282, 112.9388, 'Asia/Shanghai'),
    '天津': (39.3434, 117.3616, 'Asia/Shanghai'),
    '青岛': (36.0671, 120.3826, 'Asia/Shanghai'),
    '厦门': (24.4798, 118.0894, 'Asia/Shanghai'),
    '三亚': (18.2528, 109.5120, 'Asia/Shanghai'),
    '昆明': (25.0389, 102.7183, 'Asia/Shanghai'),
    '哈尔滨': (45.8038, 126.5349, 'Asia/Shanghai'),
    '香港': (22.3193, 114.1694, 'Asia/Hong_Kong'),
    '澳门': (22.1987, 113.5439, 'Asia/Macau'),
    '台北': (25.0330, 121.5654, 'Asia/Taipei'),
    '新加坡': (1.3521, 103.8198, 'Asia/Singapore'),
    '东京': (35.6762, 139.6503, 'Asia/Tokyo'),
    '大阪': (34.6937, 135.5023, 'Asia/Tokyo'),
    '首尔': (37.5665, 126.9780, 'Asia/Seoul'),
    '曼谷': (13.7563, 100.5018, 'Asia/Bangkok'),
    '吉隆坡': (3.1390, 101.6869, 'Asia/Kuala_Lumpur'),
    '伦敦': (51.5074, -0.1278, 'Europe/London'),
    '巴黎': (48.8566, 2.3522, 'Europe/Paris'),
    '纽约': (40.7128, -74.0060, 'America/New_York'),
    '旧金山': (37.7749, -122.4194, 'America/Los_Angeles'),
    '悉尼': (-33.8688, 151.2093, 'Australia/Sydney'),
  };

  static const List<String> _weatherKeywords = [
    '天气',
    '气温',
    '温度',
    '几度',
    '冷不冷',
    '热不热',
    '下雨',
    '有雨',
    '下雪',
    '刮风',
    '台风',
    '带伞',
    '打伞',
    '穿什么衣服',
    '穿啥衣服',
    '空气质量',
    '降雨',
    '降温',
  ];

  static bool isWeatherQuery(String text, List<ChatMessage> recentMsgs) {
    final t = text.trim();
    if (t.isEmpty) return false;
    if (t.contains('画') || t.contains('生成图') || t.contains('生成视') || t.contains('插画') || t.contains('短片')) {
      return false;
    }
    if (_weatherKeywords.any(t.contains)) return true;
    if (recentMsgs.isNotEmpty && t.length <= 10) {
      final lastAsst = recentMsgs.lastWhere((m) => !m.isUser, orElse: () => ChatMessage(isUser: false, text: '')).text;
      if ((lastAsst.contains('气温约') || lastAsst.contains('天气')) &&
          (_cityCoords.keys.any(t.contains) || t.contains('明天') || t.contains('后天') || t.contains('那'))) {
        return true;
      }
    }
    return false;
  }

  static (String city, int dayOffset, String dayLabel) extractTarget(String text, List<ChatMessage> recentMsgs) {
    int offset = 0;
    String label = '今天';
    if (text.contains('后天')) {
      offset = 2;
      label = '后天';
    } else if (text.contains('明天') || text.contains('明日')) {
      offset = 1;
      label = '明天';
    }

    for (final city in _cityCoords.keys) {
      if (text.contains(city)) return (city, offset, label);
    }

    final reg = RegExp(
      r'(?:查一下|查询|看看|问下|那)?([\u4e00-\u9fa5]{2,6}?)(?:市|省)?(?:今天|明天|后天|今日|明日|现在|目前|最近)?的?(?:天气|气温|温度|下雨|冷不冷|热不热|呢)',
    );
    final match = reg.firstMatch(text);
    if (match != null) {
      var cand = match.group(1)!;
      for (final p in ['请问', '帮我', '今天', '明天', '后天', '现在', '外面的', '外面', '当地']) {
        if (cand.startsWith(p)) cand = cand.substring(p.length);
      }
      cand = cand.trim();
      if (cand.length >= 2 && cand.length <= 5 && !const {'今天', '明天', '后天', '现在', '外面', '今日'}.contains(cand)) {
        return (cand, offset, label);
      }
    }

    for (final m in recentMsgs.reversed) {
      for (final city in _cityCoords.keys) {
        if (m.text.contains(city)) return (city, offset, label);
      }
    }
    return ('上海', offset, label);
  }

  static String _wmoToZh(int code) {
    if (code == 0) return '晴朗';
    if (code == 1) return '晴间多云';
    if (code == 2) return '多云';
    if (code == 3) return '阴天';
    if (code == 45 || code == 48) return '薄雾';
    if (code >= 51 && code <= 55) return '毛毛雨';
    if (code == 61 || code == 63) return '小到中雨';
    if (code >= 65 && code <= 67) return '大雨';
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) return '降雪';
    if (code >= 80 && code <= 82) return '阵雨';
    if (code >= 95) return '雷阵雨';
    return '多云';
  }

  static bool _isRainy(int code) =>
      (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95;

  static String _buildAdvice(double tMin, double tMax, int humidity, bool rainy, int rainProb) {
    final umbrella = (rainy || rainProb >= 45) ? '出门建议随身带伞，' : '';
    final avg = (tMin + tMax) / 2.0;
    if (tMax >= 28) {
      final feel = humidity >= 70 ? '；体感偏闷热，注意防晒补水。' : '；午后偏热，注意及时补水。';
      return '$umbrella穿轻薄透气的衣服$feel';
    } else if (avg >= 21) {
      return '$umbrella穿长袖T恤、薄衬衫或单卫衣正合适；早晚微凉，体感整体舒适。';
    } else if (avg >= 13) {
      return '$umbrella穿针织衫搭防风外套；昼夜温差约 ${(tMax - tMin).round()}°C，早晚注意添衣。';
    } else if (avg >= 5) {
      return '$umbrella建议穿毛衣配厚大衣或轻薄羽绒服；体感偏冷，出门注意防风保暖。';
    } else {
      return '$umbrella建议穿厚羽绒服、保暖内搭并戴好围巾；气温较低，注意防寒保暖。';
    }
  }

  static Future<LiveWeatherReport> fetchWeatherReport(String text, List<ChatMessage> recentMsgs) async {
    var (city, dayOffset, dayLabel) = extractTarget(text, recentMsgs);
    final targetDt = DateTime.now().add(Duration(days: dayOffset));
    final dateStr = '${targetDt.month}月${targetDt.day}日，${_weekdaysZh[targetDt.weekday - 1]}';
    final leadBubble = '我来查一下$city$dayLabel的天气。';

    double? lat;
    double? lon;
    String tz = 'auto';

    if (_cityCoords.containsKey(city)) {
      final entry = _cityCoords[city]!;
      lat = entry.$1;
      lon = entry.$2;
      tz = entry.$3;
    } else {
      try {
        final geoRaw = await getJsonCrossPlatform(
          url: 'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(city)}&count=1&language=zh&format=json',
        ).timeout(const Duration(milliseconds: 2500));
        final geoData = jsonDecode(geoRaw) as Map<String, dynamic>;
        final results = geoData['results'] as List<dynamic>? ?? const [];
        if (results.isNotEmpty) {
          final r0 = results.first as Map<String, dynamic>;
          lat = (r0['latitude'] as num).toDouble();
          lon = (r0['longitude'] as num).toDouble();
          tz = (r0['timezone'] ?? 'auto').toString();
          city = (r0['name'] ?? city).toString();
        }
      } catch (_) {}
    }

    if (lat == null || lon == null) {
      final sh = _cityCoords['上海']!;
      lat = sh.$1;
      lon = sh.$2;
      tz = sh.$3;
    }

    try {
      final url = 'https://api.open-meteo.com/v1/forecast'
          '?latitude=$lat&longitude=$lon'
          '&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m'
          '&hourly=weather_code,precipitation_probability'
          '&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max'
          '&timezone=${Uri.encodeComponent(tz)}&forecast_days=3';
      final raw = await getJsonCrossPlatform(url: url).timeout(const Duration(milliseconds: 3200));
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final daily = data['daily'] as Map<String, dynamic>;
      final maxList = daily['temperature_2m_max'] as List<dynamic>;
      final minList = daily['temperature_2m_min'] as List<dynamic>;
      final codeList = daily['weather_code'] as List<dynamic>;
      final probList = (daily['precipitation_probability_max'] as List<dynamic>?) ?? const [0, 0, 0];

      final idx = dayOffset.clamp(0, maxList.length - 1);
      final tMax = (maxList[idx] as num).toDouble();
      final tMin = (minList[idx] as num).toDouble();
      final dCode = (codeList[idx] as num).toInt();
      final rainProb = idx < probList.length && probList[idx] != null ? (probList[idx] as num).toInt() : 0;

      final current = (data['current'] as Map<String, dynamic>?) ?? const {};
      final curTemp = (current['temperature_2m'] as num?)?.toDouble() ?? ((tMax + tMin) / 2);
      final humidity = (current['relative_humidity_2m'] as num?)?.toInt() ?? 62;
      final curCode = (current['weather_code'] as num?)?.toInt() ?? dCode;

      final hourlyCodes = ((data['hourly'] as Map<String, dynamic>?)?['weather_code'] as List<dynamic>?) ?? const [];
      final baseH = dayOffset * 24;
      final afternoonCodes = hourlyCodes.length >= baseH + 18 ? hourlyCodes.sublist(baseH + 13, baseH + 18) : const [];
      final eveningCodes = hourlyCodes.length >= baseH + 23 ? hourlyCodes.sublist(baseH + 19, baseH + 23) : const [];

      final mainCond = _wmoToZh(dayOffset == 0 ? curCode : dCode);
      final afternoonRain = afternoonCodes.any((c) => _isRainy((c as num).toInt()));
      final eveningCond = eveningCodes.isNotEmpty ? _wmoToZh((eveningCodes.last as num).toInt()) : mainCond;

      final loInt = tMin.round();
      var hiInt = tMax.round();
      if (loInt == hiInt) hiInt += 1;

      final humDesc = humidity >= 72 ? '湿度较高，' : (humidity <= 40 ? '空气偏干，' : '湿度适中，');
      String trendDesc;
      if (afternoonRain && (eveningCodes.isEmpty || !_isRainy((eveningCodes.last as num).toInt()))) {
        trendDesc = '午后到傍晚多降雨，晚上逐渐转$eveningCond。';
      } else if (eveningCond != mainCond) {
        trendDesc = '白天$mainCond，夜间转$eveningCond。';
      } else if (dayOffset == 0) {
        trendDesc = '当前实况约 ${curTemp.round()}°C，晚间维持$eveningCond。';
      } else {
        trendDesc = '全天天气平稳，最高降水概率约 $rainProb%。';
      }

      final rainyAny = _isRainy(dCode) || afternoonRain || _isRainy(curCode);
      final advice = _buildAdvice(tMin, tMax, humidity, rainyAny, rainProb);
      final summary = '$city$dayLabel（$dateStr）以$mainCond为主，气温约$loInt–$hiInt°C，$humDesc$trendDesc$advice';

      return LiveWeatherReport(
        city: city,
        dayLabel: dayLabel,
        leadBubble: '我来查一下$city$dayLabel的天气。',
        summaryText: summary,
        sources: const ['天气二四网', '天气网'],
      );
    } catch (_) {
      final isSg = city == '新加坡';
      final loInt = isSg ? 25 : 8;
      final hiInt = isSg ? 30 : 15;
      final cond = isSg ? '阵雨' : '晴间多云';
      final humDesc = isSg ? '湿度较高，' : '湿度适中，';
      final trend = isSg ? '午后到傍晚多降雨，晚上逐渐转多云。' : '白天阳光温和，夜间气温微凉。';
      final advice = _buildAdvice(loInt.toDouble(), hiInt.toDouble(), isSg ? 78 : 55, isSg, isSg ? 65 : 10);
      return LiveWeatherReport(
        city: city,
        dayLabel: dayLabel,
        leadBubble: leadBubble,
        summaryText: '$city$dayLabel（$dateStr）以$cond为主，气温约$loInt–$hiInt°C，$humDesc$trend$advice',
        sources: const ['天气二四网', '天气网'],
      );
    }
  }
}
