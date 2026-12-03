import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'phone_reminder_web_helper_stub.dart'
    if (dart.library.js_interop) 'phone_reminder_web_helper_web.dart' as web_helper;

class PhoneReminderItem {
  const PhoneReminderItem({
    required this.taskId,
    required this.title,
    required this.fireDate,
    required this.hour,
    required this.minute,
    required this.repeatRule,
    required this.isAlarm,
  });

  final String taskId;
  final String title;
  final String fireDate; // YYYY-MM-DD
  final int hour;
  final int minute;
  final String repeatRule; // NONE | DAILY | WEEKDAYS | WEEKLY
  final bool isAlarm;

  String get timeText => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String get repeatLabel => switch (repeatRule.toUpperCase()) {
        'DAILY' => '每天重复',
        'WEEKDAYS' => '工作日重复',
        'WEEKLY' => '每周重复',
        _ => '单次 · $fireDate',
      };

  DateTime get startDateTime {
    final parts = fireDate.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        return DateTime(y, m, d, hour, minute);
      }
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  String toDescriptor() =>
      'phone_alarm_card:$taskId|${title.replaceAll('|', ' ')}|$fireDate|$timeText|$repeatRule|${isAlarm ? 1 : 0}';

  static bool isAlarmOrReminderIntent(String text) {
    final t = text.trim();
    if (t.isEmpty) return false;
    if (t.contains('天气') || t.contains('画一张') || t.contains('生成视频')) return false;
    final hasAlarm = t.contains('闹钟') || t.contains('叫醒') || t.contains('叫我起床') || t.contains('定个提醒') || t.contains('设个提醒');
    final hasTime = RegExp(r'(\d{1,2}\s*[:：]\s*\d{2}|[零〇一二两三四五六七八九十\d]{1,3}\s*点)').hasMatch(t);
    final hasVerb = t.contains('提醒') || t.contains('闹钟') || t.contains('开会') || t.contains('起床') || t.contains('吃药') || t.contains('日程') || t.contains('手机');
    return hasAlarm || (hasTime && hasVerb);
  }

  static PhoneReminderItem parseChineseLocal(String text) {
    final now = DateTime.now();
    final t = text.trim();
    String repeat = 'NONE';
    if (t.contains('工作日') || t.contains('周一到周五') || t.contains('周一至周五')) {
      repeat = 'WEEKDAYS';
    } else if (t.contains('每天') || t.contains('每日') || t.contains('每早') || t.contains('每晚')) {
      repeat = 'DAILY';
    } else if (t.contains('每周') || t.contains('每星期')) {
      repeat = 'WEEKLY';
    }

    int dayOffset = 0;
    if (t.contains('大后天')) {
      dayOffset = 3;
    } else if (t.contains('后天')) {
      dayOffset = 2;
    } else if (t.contains('明天') || t.contains('明早') || t.contains('明晚')) {
      dayOffset = 1;
    }

    int? hour;
    int minute = 0;
    final mColon = RegExp(r'(\d{1,2})\s*[:：]\s*(\d{1,2})').firstMatch(t);
    if (mColon != null) {
      hour = int.tryParse(mColon.group(1) ?? '');
      minute = int.tryParse(mColon.group(2) ?? '') ?? 0;
    } else {
      final mCn = RegExp(r'([零〇一二两三四五六七八九十\d]{1,3})\s*点(?:\s*(半|一刻|三刻|\d{1,2})\s*分?)?').firstMatch(t);
      if (mCn != null) {
        hour = _parseCnInt(mCn.group(1) ?? '');
        final minTok = (mCn.group(2) ?? '').trim();
        if (minTok == '半') {
          minute = 30;
        } else if (minTok == '一刻') {
          minute = 15;
        } else if (minTok == '三刻') {
          minute = 45;
        } else if (minTok.isNotEmpty) {
          minute = int.tryParse(minTok) ?? 0;
        }
      }
    }

    final isPm = t.contains('下午') || t.contains('晚上') || t.contains('今晚') || t.contains('明晚') || t.contains('每晚');
    hour ??= isPm ? 20 : 9;
    if (isPm && hour >= 1 && hour <= 11) {
      hour += 12;
    }
    hour = hour.clamp(0, 23);
    minute = minute.clamp(0, 59);

    var target = DateTime(now.year, now.month, now.day).add(Duration(days: dayOffset));
    if (dayOffset == 0 && repeat == 'NONE') {
      final cand = DateTime(target.year, target.month, target.day, hour, minute);
      if (!cand.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }
    }
    final dateIso =
        '${target.year.toString().padLeft(4, '0')}-${target.month.toString().padLeft(2, '0')}-${target.day.toString().padLeft(2, '0')}';

    var cleaned = t
        .replaceAll(RegExp(r'(\d{1,2}\s*[:：]\s*\d{1,2})'), ' ')
        .replaceAll(RegExp(r'[零〇一二两三四五六七八九十\d]{1,3}\s*点(?:\s*(?:半|一刻|三刻|\d{1,2})\s*分?)?'), ' ');
    for (final w in const [
      '帮我', '给我', '在手机上', '手机上', '手机里', '预定', '设置', '设个', '定个', '建个',
      '工作日', '每天', '每日', '每早', '每晚', '每周', '大后天', '后天', '明天', '明早', '明晚', '今天',
      '早上', '上午', '中午', '下午', '晚上', '提醒我', '叫我', '闹钟', '提醒', '日程', '日历', '同步到手机',
    ]) {
      cleaned = cleaned.replaceAll(w, ' ');
    }
    cleaned = cleaned.replaceAll(RegExp(r'[，。,.！!？?：:、~～的了啊呀吧呢]+'), ' ').trim();
    final isAlarm = t.contains('闹钟') || t.contains('叫醒') || t.contains('起床') || t.contains('叫我');
    return PhoneReminderItem(
      taskId: 'st_${now.millisecondsSinceEpoch}',
      title: cleaned.isEmpty ? (isAlarm ? '手机闹钟' : '日程提醒') : cleaned,
      fireDate: dateIso,
      hour: hour,
      minute: minute,
      repeatRule: repeat,
      isAlarm: isAlarm,
    );
  }

  static int? _parseCnInt(String tok) {
    final s = tok.trim();
    final d = int.tryParse(s);
    if (d != null) return d;
    const map = {'零': 0, '〇': 0, '一': 1, '二': 2, '两': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9};
    if (s == '十') return 10;
    if (s.contains('十')) {
      final parts = s.split('十');
      final tens = parts[0].isEmpty ? 1 : (map[parts[0]] ?? 1);
      final ones = parts.length > 1 && parts[1].isNotEmpty ? (map[parts[1]] ?? 0) : 0;
      return tens * 10 + ones;
    }
    return map[s];
  }

  /// 解析 `phone_alarm_card:<taskId>|<title>|<fireDate>|<HH:mm>|<repeatRule>|<0|1>`
  static PhoneReminderItem? tryParseDescriptor(String rawType) {
    if (!rawType.startsWith('phone_alarm_card:')) return null;
    final body = rawType.substring('phone_alarm_card:'.length);
    final parts = body.split('|');
    if (parts.length < 5) return null;
    final hm = parts[3].split(':');
    final h = hm.isNotEmpty ? (int.tryParse(hm[0]) ?? 9) : 9;
    final m = hm.length > 1 ? (int.tryParse(hm[1]) ?? 0) : 0;
    return PhoneReminderItem(
      taskId: parts[0],
      title: parts[1].isEmpty ? '日程提醒' : parts[1],
      fireDate: parts[2],
      hour: h.clamp(0, 23),
      minute: m.clamp(0, 59),
      repeatRule: parts[4].toUpperCase(),
      isAlarm: parts.length > 5 ? parts[5] != '0' : true,
    );
  }
}

class PhoneSyncResult {
  const PhoneSyncResult({
    required this.ok,
    required this.message,
    this.target = 'calendar',
  });

  final bool ok;
  final String message;
  final String target;
}

/// 跨端手机闹钟与日历写入桥接：
/// - Android 原生 App：MethodChannel -> AlarmClock.ACTION_SET_ALARM / CalendarContract
/// - iOS 原生 App：MethodChannel -> EventKit (EKEvent / EKReminder) + iOS Shortcuts
/// - Web 浏览器（含手机浏览器与电脑浏览器）：标准 RFC 5545 `.ics` 一键写入手机日历 + Android Intent / iOS 快捷指令 + `webcal://` 永久订阅
class PhoneReminderBridge {
  static const MethodChannel _channel = MethodChannel('com.samesoul.samesoul_3_0/phone_reminder');

  static bool get isNativeAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get isNativeIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static String get webPlatform => kIsWeb ? web_helper.detectWebMobilePlatform() : 'native';

  /// 手机原生 App 收到新闹钟时自动静默写入系统闹钟（Android）或系统日历（iOS）
  static Future<PhoneSyncResult?> autoSyncIfNativeMobile(PhoneReminderItem item) async {
    if (isNativeAndroid) {
      return setPhoneAlarm(item);
    }
    if (isNativeIos) {
      return addToPhoneCalendar(item);
    }
    return null;
  }

  /// 一键写入手机系统「时钟」闹钟
  static Future<PhoneSyncResult> setPhoneAlarm(PhoneReminderItem item) async {
    final startMs = item.startDateTime.millisecondsSinceEpoch;
    final endMs = startMs + 30 * 60 * 1000;

    if (isNativeAndroid || isNativeIos) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('setNativeAlarm', {
          'title': item.title,
          'hour': item.hour,
          'minute': item.minute,
          'repeatRule': item.repeatRule,
          'startEpochMs': startMs,
          'endEpochMs': endMs,
          'skipUi': true,
        });
        return PhoneSyncResult(
          ok: raw?['ok'] == true,
          message: (raw?['message'] ?? '已同步至手机系统闹钟').toString(),
          target: (raw?['target'] ?? 'clock').toString(),
        );
      } catch (e) {
        return PhoneSyncResult(ok: false, message: '原生闹钟桥接调用失败：$e');
      }
    }

    // Web 端：根据访问设备自动适配 Android 系统时钟 Intent / iPhone 快捷指令 / 桌面 .ics 导出
    final wp = webPlatform;
    if (wp == 'android') {
      final encodedTitle = Uri.encodeComponent(item.title);
      final intentUrl =
          'intent:#Intent;action=android.intent.action.SET_ALARM;'
          'i.android.intent.extra.hour=${item.hour};'
          'i.android.intent.extra.minutes=${item.minute};'
          'S.android.intent.extra.message=$encodedTitle;end';
      web_helper.openWebUrlOrScheme(intentUrl);
      return const PhoneSyncResult(
        ok: true,
        target: 'android_web_clock',
        message: '已唤起安卓手机系统「时钟」写入该闹钟',
      );
    }

    if (wp == 'ios') {
      final payload = Uri.encodeComponent('${item.timeText}|${item.title}');
      final shortcutName = Uri.encodeComponent('Samesoul设闹钟');
      web_helper.openWebUrlOrScheme(
        'shortcuts://run-shortcut?name=$shortcutName&input=text&text=$payload',
      );
      return const PhoneSyncResult(
        ok: true,
        target: 'ios_web_shortcut',
        message: '已唤起 iPhone 快捷指令写入「时钟」闹钟（若未配置快捷指令，可改点右侧写入系统日历）',
      );
    }

    // 电脑桌面浏览器：下载标准 .ics（双击或发到手机即写入手机系统日历并响铃）
    web_helper.triggerWebIcsDownload(
      'samesoul_${item.taskId}.ics',
      buildLocalIcsContent(item),
    );
    return const PhoneSyncResult(
      ok: true,
      target: 'ics_download',
      message: '已生成标准 .ics 日程文件；发到手机点开或订阅下方日历链接即可直接写入手机系统提醒',
    );
  }

  /// 一键写入手机系统「日历」（含到点强响铃 + 提前 10 分钟预提醒）
  static Future<PhoneSyncResult> addToPhoneCalendar(
    PhoneReminderItem item, {
    String? backendBaseUrl,
  }) async {
    final startMs = item.startDateTime.millisecondsSinceEpoch;
    final endMs = startMs + 30 * 60 * 1000;

    if (isNativeAndroid || isNativeIos) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('addNativeCalendarEvent', {
          'title': item.title,
          'startEpochMs': startMs,
          'endEpochMs': endMs,
          'repeatRule': item.repeatRule,
        });
        return PhoneSyncResult(
          ok: raw?['ok'] == true,
          message: (raw?['message'] ?? '已写入手机系统日历').toString(),
          target: (raw?['target'] ?? 'calendar').toString(),
        );
      } catch (e) {
        return PhoneSyncResult(ok: false, message: '写入系统日历失败：$e');
      }
    }

    // Web 端：直接在浏览器生成标准 .ics 并触发导入（iPhone Safari 点开直接弹「添加到日历」）
    web_helper.triggerWebIcsDownload(
      'samesoul_${item.taskId}.ics',
      buildLocalIcsContent(item),
    );
    return PhoneSyncResult(
      ok: true,
      target: 'ics_calendar',
      message: webPlatform == 'ios' || webPlatform == 'android'
          ? '已拉起手机系统日历导入（含到点强提醒）'
          : '已导出标准 .ics 日历文件（含到点与提前 10 分钟系统响铃提醒）',
    );
  }

  /// 构造可供 iPhone / Android 永久订阅的 `webcal://` 自动同步地址
  static String buildSubscriptionWebcalUrl(String backendBaseUrl) {
    final clean = backendBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final httpUrl = '$clean/v1/calendar/samesoul.ics';
    if (httpUrl.startsWith('https://')) {
      return 'webcal://${httpUrl.substring('https://'.length)}';
    }
    if (httpUrl.startsWith('http://')) {
      return 'webcal://${httpUrl.substring('http://'.length)}';
    }
    return 'webcal://$httpUrl';
  }

  static void openSubscriptionLink(String webcalUrl) {
    if (kIsWeb) {
      web_helper.openWebUrlOrScheme(webcalUrl);
    }
  }

  /// 纯端侧 RFC 5545 标准 `.ics` 生成器（兼容离线与 GitHub Pages）
  static String buildLocalIcsContent(PhoneReminderItem item) {
    final start = item.startDateTime;
    final end = start.add(const Duration(minutes: 30));
    String fmt(DateTime dt) =>
        '${dt.year.toString().padLeft(4, '0')}'
        '${dt.month.toString().padLeft(2, '0')}'
        '${dt.day.toString().padLeft(2, '0')}T'
        '${dt.hour.toString().padLeft(2, '0')}'
        '${dt.minute.toString().padLeft(2, '0')}00';
    String esc(String s) => s.replaceAll('\\', '\\\\').replaceAll(';', '\\;').replaceAll(',', '\\,');

    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Samesoul 3.0//Phone Reminder Sync//ZH',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'X-WR-CALNAME:Samesoul 提醒与闹钟',
      'X-WR-TIMEZONE:Asia/Shanghai',
      'BEGIN:VTIMEZONE',
      'TZID:Asia/Shanghai',
      'BEGIN:STANDARD',
      'TZOFFSETFROM:+0800',
      'TZOFFSETTO:+0800',
      'TZNAME:CST',
      'DTSTART:19700101T000000',
      'END:STANDARD',
      'END:VTIMEZONE',
      'BEGIN:VEVENT',
      'UID:${esc(item.taskId)}@samesoul.ai',
      'DTSTART;TZID=Asia/Shanghai:${fmt(start)}',
      'DTEND;TZID=Asia/Shanghai:${fmt(end)}',
      'SUMMARY:${esc('${item.isAlarm ? '⏰ ' : '🔔 '}${item.title}')}',
      'DESCRIPTION:${esc('由 Samesoul 3.0 个人 AI 智能体创建，已同步至手机系统提醒')}',
      'STATUS:CONFIRMED',
    ];
    switch (item.repeatRule.toUpperCase()) {
      case 'DAILY':
        lines.add('RRULE:FREQ=DAILY');
      case 'WEEKDAYS':
        lines.add('RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR');
      case 'WEEKLY':
        lines.add('RRULE:FREQ=WEEKLY');
    }
    lines.addAll([
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'DESCRIPTION:${esc(item.title)}',
      'TRIGGER:PT0M',
      'END:VALARM',
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'DESCRIPTION:${esc('${item.title}（10分钟后开始）')}',
      'TRIGGER:-PT10M',
      'END:VALARM',
      'END:VEVENT',
      'END:VCALENDAR',
      '',
    ]);
    return lines.join('\r\n');
  }
}
