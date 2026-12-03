import EventKit
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let eventStore = EKEventStore()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "com.samesoul.samesoul_3_0/phone_reminder",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "UNAVAILABLE", message: "AppDelegate released", details: nil))
        return
      }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "addNativeCalendarEvent":
        self.handleAddCalendarEvent(args: args, result: result)
      case "addNativeReminder":
        self.handleAddReminder(args: args, result: result)
      case "setNativeAlarm":
        self.handleSetIosAlarmOrShortcut(args: args, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func buildRecurrenceRule(_ rule: String) -> EKRecurrenceRule? {
    switch rule.uppercased() {
    case "DAILY":
      return EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: nil)
    case "WEEKDAYS":
      let days: [EKRecurrenceDayOfWeek] = [.monday, .tuesday, .wednesday, .thursday, .friday].map {
        EKRecurrenceDayOfWeek($0)
      }
      return EKRecurrenceRule(
        recurrenceWith: .weekly,
        interval: 1,
        daysOfTheWeek: days,
        daysOfTheMonth: nil,
        monthsOfTheYear: nil,
        weeksOfTheYear: nil,
        daysOfTheYear: nil,
        setPositions: nil,
        end: nil
      )
    case "WEEKLY":
      return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)
    default:
      return nil
    }
  }

  private func handleAddCalendarEvent(args: [String: Any], result: @escaping FlutterResult) {
    let title = (args["title"] as? String) ?? "Samesoul 日程提醒"
    let startMs = (args["startEpochMs"] as? NSNumber)?.doubleValue ?? (Date().timeIntervalSince1970 * 1000.0)
    let endMs = (args["endEpochMs"] as? NSNumber)?.doubleValue ?? (startMs + 30 * 60 * 1000.0)
    let repeatRule = (args["repeatRule"] as? String) ?? "NONE"

    let saveBlock: (Bool, Error?) -> Void = { [weak self] granted, error in
      DispatchQueue.main.async {
        guard let self = self else { return }
        if !granted {
          result([
            "ok": false,
            "platform": "ios",
            "target": "calendar",
            "message": error?.localizedDescription ?? "请在 iPhone 设置中允许 Samesoul 访问「日历」",
          ])
          return
        }
        let event = EKEvent(eventStore: self.eventStore)
        event.title = title
        event.notes = "由 Samesoul 3.0 个人 AI 智能体创建"
        event.startDate = Date(timeIntervalSince1970: startMs / 1000.0)
        event.endDate = Date(timeIntervalSince1970: endMs / 1000.0)
        event.calendar = self.eventStore.defaultCalendarForNewEvents
        event.addAlarm(EKAlarm(relativeOffset: 0))
        event.addAlarm(EKAlarm(relativeOffset: -600))
        if let rr = self.buildRecurrenceRule(repeatRule) {
          event.addRecurrenceRule(rr)
        }
        do {
          try self.eventStore.save(event, span: .thisEvent)
          result([
            "ok": true,
            "platform": "ios",
            "target": "calendar",
            "message": "已写入 iPhone 系统「日历」（含到点与提前10分钟强提醒）",
          ])
        } catch {
          result([
            "ok": false,
            "platform": "ios",
            "target": "calendar",
            "message": "写入系统日历失败：\(error.localizedDescription)",
          ])
        }
      }
    }

    if #available(iOS 17.0, *) {
      eventStore.requestFullAccessToEvents(completion: saveBlock)
    } else {
      eventStore.requestAccess(to: .event, completion: saveBlock)
    }
  }

  private func handleAddReminder(args: [String: Any], result: @escaping FlutterResult) {
    let title = (args["title"] as? String) ?? "Samesoul 提醒"
    let startMs = (args["startEpochMs"] as? NSNumber)?.doubleValue ?? (Date().timeIntervalSince1970 * 1000.0)
    let repeatRule = (args["repeatRule"] as? String) ?? "NONE"

    let saveBlock: (Bool, Error?) -> Void = { [weak self] granted, error in
      DispatchQueue.main.async {
        guard let self = self else { return }
        if !granted {
          result([
            "ok": false,
            "platform": "ios",
            "target": "reminders",
            "message": error?.localizedDescription ?? "请在 iPhone 设置中允许 Samesoul 访问「提醒事项」",
          ])
          return
        }
        let reminder = EKReminder(eventStore: self.eventStore)
        reminder.title = title
        reminder.notes = "由 Samesoul 3.0 创建"
        reminder.calendar = self.eventStore.defaultCalendarForNewReminders()
        let fireDate = Date(timeIntervalSince1970: startMs / 1000.0)
        reminder.dueDateComponents = Calendar.current.dateComponents(
          [.year, .month, .day, .hour, .minute],
          from: fireDate
        )
        reminder.addAlarm(EKAlarm(absoluteDate: fireDate))
        if let rr = self.buildRecurrenceRule(repeatRule) {
          reminder.addRecurrenceRule(rr)
        }
        do {
          try self.eventStore.save(reminder, commit: true)
          result([
            "ok": true,
            "platform": "ios",
            "target": "reminders",
            "message": "已写入 iPhone 系统「提醒事项」并设到点响铃",
          ])
        } catch {
          result([
            "ok": false,
            "platform": "ios",
            "target": "reminders",
            "message": "写入提醒事项失败：\(error.localizedDescription)",
          ])
        }
      }
    }

    if #available(iOS 17.0, *) {
      eventStore.requestFullAccessToReminders(completion: saveBlock)
    } else {
      eventStore.requestAccess(to: .reminder, completion: saveBlock)
    }
  }

  private func handleSetIosAlarmOrShortcut(args: [String: Any], result: @escaping FlutterResult) {
    let title = (args["title"] as? String) ?? "Samesoul 闹钟"
    let hour = (args["hour"] as? Int) ?? 9
    let minute = (args["minute"] as? Int) ?? 0
    let payload = String(format: "%02d:%02d|%@", hour, minute, title)
    let encodedName = "Samesoul设闹钟".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Samesoul"
    let encodedText = payload.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? payload
    let urlString = "shortcuts://run-shortcut?name=\(encodedName)&input=text&text=\(encodedText)"

    if let url = URL(string: urlString), UIApplication.shared.canOpenURL(url) {
      UIApplication.shared.open(url, options: [:]) { opened in
        if opened {
          result([
            "ok": true,
            "platform": "ios",
            "target": "shortcuts_clock",
            "message": "已唤起 iPhone 快捷指令「Samesoul设闹钟」写入系统时钟",
          ])
        } else {
          self.handleAddCalendarEvent(args: args, result: result)
        }
      }
    } else {
      // 未装快捷指令时自动无缝写入 iPhone 系统日历（带到点强提醒）
      self.handleAddCalendarEvent(args: args, result: result)
    }
  }
}
