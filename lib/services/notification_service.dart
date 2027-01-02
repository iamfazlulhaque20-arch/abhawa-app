import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const String _alertChannelId = 'abhawa_disaster_alerts';
  static const String _prayerChannelId = 'abhawa_prayer_alarms';
  static const String _dedupKey = 'notified_event_keys_v1';

  static Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);

    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  static Future<void> showAlertIfNew({
    required String eventKey,
    required String title,
    required String body,
    required int id,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_dedupKey);
    final Map<String, int> seen = raw != null
        ? Map<String, int>.from(jsonDecode(raw) as Map)
        : {};

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    // Prune entries older than 24 hours
    seen.removeWhere((_, ts) => nowMs - ts > 86400000);
    if (seen.containsKey(eventKey)) return;

    seen[eventKey] = nowMs;
    await prefs.setString(_dedupKey, jsonEncode(seen));

    const androidDetails = AndroidNotificationDetails(
      _alertChannelId,
      'আবহাওয়া ও দুর্যোগ সতর্কতা',
      channelDescription: 'বজ্রপাত, বৃষ্টি, ভূমিকম্প ও ঘূর্ণিঝড়ের জরুরি সতর্কতা',
      importance: Importance.max,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
    );
    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(android: androidDetails),
    );
  }

  static Future<void> sendTestNotification() async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      _alertChannelId,
      'আবহাওয়া ও দুর্যোগ সতর্কতা',
      channelDescription: 'বজ্রপাত, বৃষ্টি, ভূমিকম্প ও ঘূর্ণিঝড়ের জরুরি সতর্কতা',
      importance: Importance.max,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
    );
    await _plugin.show(
      9999,
      '⚠️ আবহাওয়া টেস্ট নোটিফিকেশন',
      'আপনার ফোনে আবহাওয়া ও দুর্যোগ সতর্কতা নোটিফিকেশন সঠিকভাবে কাজ করছে।',
      const NotificationDetails(android: androidDetails),
    );
  }

  static Future<void> scheduleDailyPrayers(Map<String, String> timings) async {
    await init();
    await cancelPrayerAlarms();

    final entries = {
      101: {'name': 'ফজর', 'time': timings['fajr']},
      102: {'name': 'জোহর', 'time': timings['dhuhr']},
      103: {'name': 'আসর', 'time': timings['asr']},
      104: {'name': 'মাগরিব', 'time': timings['maghrib']},
      105: {'name': 'ইশা', 'time': timings['isha']},
    };

    final now = tz.TZDateTime.now(tz.local);
    for (final entry in entries.entries) {
      final timeStr = entry.value['time'];
      if (timeStr == null || !timeStr.contains(':')) continue;
      final parts = timeStr.split(':');
      final hour = int.tryParse(parts[0]) ?? 0;
      final minute = int.tryParse(parts[1]) ?? 0;

      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      const androidDetails = AndroidNotificationDetails(
        _prayerChannelId,
        'নামাজের সময়সূচি এলার্ম',
        channelDescription: 'দৈনিক ৫ ওয়াক্ত নামাজের রিমাইন্ডার',
        importance: Importance.high,
        priority: Priority.high,
      );

      await _plugin.zonedSchedule(
        entry.key,
        '🕌 ${entry.value['name']}ের ওয়াক্ত হয়েছে',
        'এখন ${entry.value['name']}ের নামাজের সময়।',
        scheduled,
        const NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  static Future<void> cancelPrayerAlarms() async {
    await init();
    for (final id in [101, 102, 103, 104, 105]) {
      await _plugin.cancel(id);
    }
  }

  static Future<void> schedulePreSehriAlarm(String imsakHhmm) async {
    await init();
    await _plugin.cancel(106);
    if (!imsakHhmm.contains(':')) return;
    final parts = imsakHhmm.split(':');
    final hour = int.tryParse(parts[0]) ?? 4;
    final minute = int.tryParse(parts[1]) ?? 0;

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    ).subtract(const Duration(minutes: 10));
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const androidDetails = AndroidNotificationDetails(
      _prayerChannelId,
      'নামাজের সময়সূচি এলার্ম',
      channelDescription: 'দৈনিক ৫ ওয়াক্ত নামাজ ও সেহরি রিমাইন্ডার',
      importance: Importance.max,
      priority: Priority.high,
    );
    await _plugin.zonedSchedule(
      106,
      '⏰ সেহরির শেষ সময় হতে ১০ মিনিট বাকি',
      'দ্রুত সেহরি সম্পন্ন করুন।',
      scheduled,
      const NotificationDetails(android: androidDetails),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancelPreSehriAlarm() async {
    await init();
    await _plugin.cancel(106);
  }
}
