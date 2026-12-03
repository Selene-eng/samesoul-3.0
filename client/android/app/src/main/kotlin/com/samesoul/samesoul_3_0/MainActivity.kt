package com.samesoul.samesoul_3_0

import android.content.Intent
import android.provider.AlarmClock
import android.provider.CalendarContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar

class MainActivity : FlutterActivity() {
    private val channelName = "com.samesoul.samesoul_3_0/phone_reminder"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setNativeAlarm" -> {
                        val title = call.argument<String>("title") ?: "Samesoul 闹钟"
                        val hour = call.argument<Int>("hour") ?: 9
                        val minute = call.argument<Int>("minute") ?: 0
                        val repeatRule = (call.argument<String>("repeatRule") ?: "NONE").uppercase()
                        val skipUi = call.argument<Boolean>("skipUi") ?: true
                        try {
                            val ok = launchSystemAlarm(title, hour, minute, repeatRule, skipUi)
                            result.success(
                                mapOf(
                                    "ok" to ok,
                                    "platform" to "android",
                                    "target" to "clock",
                                    "message" to if (ok) "已写入手机系统「时钟」闹钟" else "未检测到系统时钟应用"
                                )
                            )
                        } catch (e: Exception) {
                            result.success(
                                mapOf(
                                    "ok" to false,
                                    "platform" to "android",
                                    "target" to "clock",
                                    "message" to "调用系统闹钟失败：${e.localizedMessage ?: e.javaClass.simpleName}"
                                )
                            )
                        }
                    }

                    "addNativeCalendarEvent" -> {
                        val title = call.argument<String>("title") ?: "Samesoul 日程提醒"
                        val startMs = call.argument<Number>("startEpochMs")?.toLong() ?: System.currentTimeMillis()
                        val endMs = call.argument<Number>("endEpochMs")?.toLong() ?: (startMs + 30 * 60 * 1000L)
                        val repeatRule = (call.argument<String>("repeatRule") ?: "NONE").uppercase()
                        try {
                            val intent = Intent(Intent.ACTION_INSERT).apply {
                                data = CalendarContract.Events.CONTENT_URI
                                putExtra(CalendarContract.Events.TITLE, title)
                                putExtra(CalendarContract.Events.DESCRIPTION, "由 Samesoul 3.0 个人 AI 智能体创建")
                                putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, startMs)
                                putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMs)
                                when (repeatRule) {
                                    "DAILY" -> putExtra(CalendarContract.Events.RRULE, "FREQ=DAILY")
                                    "WEEKDAYS" -> putExtra(CalendarContract.Events.RRULE, "FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR")
                                    "WEEKLY" -> putExtra(CalendarContract.Events.RRULE, "FREQ=WEEKLY")
                                }
                            }
                            startActivity(intent)
                            result.success(
                                mapOf(
                                    "ok" to true,
                                    "platform" to "android",
                                    "target" to "calendar",
                                    "message" to "已拉起手机系统「日历」添加该提醒"
                                )
                            )
                        } catch (e: Exception) {
                            result.success(
                                mapOf(
                                    "ok" to false,
                                    "platform" to "android",
                                    "target" to "calendar",
                                    "message" to "拉起系统日历失败：${e.localizedMessage ?: e.javaClass.simpleName}"
                                )
                            )
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun launchSystemAlarm(
        title: String,
        hour: Int,
        minute: Int,
        repeatRule: String,
        skipUi: Boolean
    ): Boolean {
        val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
            putExtra(AlarmClock.EXTRA_MESSAGE, title)
            putExtra(AlarmClock.EXTRA_HOUR, hour.coerceIn(0, 23))
            putExtra(AlarmClock.EXTRA_MINUTES, minute.coerceIn(0, 59))
            putExtra(AlarmClock.EXTRA_SKIP_UI, skipUi)
            when (repeatRule) {
                "DAILY" -> putIntegerArrayListExtra(
                    AlarmClock.EXTRA_DAYS,
                    arrayListOf(
                        Calendar.SUNDAY,
                        Calendar.MONDAY,
                        Calendar.TUESDAY,
                        Calendar.WEDNESDAY,
                        Calendar.THURSDAY,
                        Calendar.FRIDAY,
                        Calendar.SATURDAY
                    )
                )
                "WEEKDAYS" -> putIntegerArrayListExtra(
                    AlarmClock.EXTRA_DAYS,
                    arrayListOf(
                        Calendar.MONDAY,
                        Calendar.TUESDAY,
                        Calendar.WEDNESDAY,
                        Calendar.THURSDAY,
                        Calendar.FRIDAY
                    )
                )
            }
        }
        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            if (skipUi) {
                intent.putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                startActivity(intent)
                true
            } else {
                false
            }
        }
    }
}
