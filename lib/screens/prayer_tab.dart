import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/location_model.dart';
import '../models/prayer_model.dart';
import '../services/notification_service.dart';
import '../services/prayer_service.dart';
import '../services/widget_service.dart';
import '../utils/bengali_utils.dart';

class PrayerTab extends StatefulWidget {
  final UserLocation location;
  const PrayerTab({super.key, required this.location});

  @override
  State<PrayerTab> createState() => _PrayerTabState();
}

class _PrayerTabState extends State<PrayerTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final PrayerService _service = PrayerService();
  PrayerTimesData? _data;
  bool _loading = true;
  bool _alarmEnabled = false;
  bool _preSehriAlarmEnabled = false;
  bool _showQibla = false;
  Timer? _countdownTimer;
  String _nextPrayerLabel = '';

  @override
  void initState() {
    super.initState();
    _loadAlarmPref();
    _load();
    _countdownTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => _updateCountdown());
  }

  @override
  void didUpdateWidget(covariant PrayerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location.latitude != widget.location.latitude ||
        oldWidget.location.longitude != widget.location.longitude) {
      _load();
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAlarmPref() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _alarmEnabled = prefs.getBool('prayer_alarm_enabled') ?? false;
        _preSehriAlarmEnabled =
            prefs.getBool('pre_sehri_alarm_enabled') ?? false;
      });
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = await _service.fetchPrayerTimes(
          widget.location.latitude, widget.location.longitude);
      if (mounted) {
        setState(() {
          _data = d;
          _loading = false;
        });
        _updateCountdown();
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  DateTime _parseTodayTime(String hhmm) {
    final parts = hhmm.split(':');
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
      int.tryParse(parts[0]) ?? 0,
      int.tryParse(parts[1]) ?? 0,
    );
  }

  void _updateCountdown() {
    if (_data == null) return;
    final now = DateTime.now();
    final prayers = [
      {'name': 'ফজর', 'time': _parseTodayTime(_data!.fajr)},
      {'name': 'জোহর', 'time': _parseTodayTime(_data!.dhuhr)},
      {'name': 'আসর', 'time': _parseTodayTime(_data!.asr)},
      {'name': 'মাগরিব', 'time': _parseTodayTime(_data!.maghrib)},
      {'name': 'ইশা', 'time': _parseTodayTime(_data!.isha)},
    ];

    Map<String, dynamic>? next;
    for (final p in prayers) {
      if ((p['time'] as DateTime).isAfter(now)) {
        next = p;
        break;
      }
    }
    next ??= {
      'name': 'ফজর',
      'time': (prayers.first['time'] as DateTime).add(const Duration(days: 1)),
    };

    final diff = (next['time'] as DateTime).difference(now);
    final hrs = diff.inHours;
    final mins = diff.inMinutes % 60;
    if (mounted) {
      setState(() {
        _nextPrayerLabel =
            '${next!['name']}ের ওয়াক্ত হতে বাকি: ${BengaliUtils.toBnNumber(hrs)} ঘণ্টা ${BengaliUtils.toBnNumber(mins)} মিনিট';
      });
      WidgetService.updateWidget(
        nextPrayer: '${next['name']}: ${_format12h(
          next['name'] == 'ফজর'
              ? _data!.fajr
              : next['name'] == 'জোহর'
                  ? _data!.dhuhr
                  : next['name'] == 'আসর'
                      ? _data!.asr
                      : next['name'] == 'মাগরিব'
                          ? _data!.maghrib
                          : _data!.isha,
        )}',
      );
    }
  }

  Future<void> _toggleAlarm(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('prayer_alarm_enabled', val);
    setState(() => _alarmEnabled = val);
    if (val && _data != null) {
      await NotificationService.scheduleDailyPrayers({
        'fajr': _data!.fajr,
        'dhuhr': _data!.dhuhr,
        'asr': _data!.asr,
        'maghrib': _data!.maghrib,
        'isha': _data!.isha,
      });
    } else {
      await NotificationService.cancelPrayerAlarms();
    }
  }

  double _qiblaBearing() {
    final lat1 = widget.location.latitude * pi / 180;
    final lon1 = widget.location.longitude * pi / 180;
    const lat2 = AppConfig.kaabaLat * pi / 180;
    const lon2 = AppConfig.kaabaLon * pi / 180;
    final dLon = lon2 - lon1;
    final y = sin(dLon) * cos(lat2);
    final x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon);
    return (atan2(y, x) * 180 / pi + 360) % 360;
  }

  String _format12h(String hhmm) {
    final dt = _parseTodayTime(hhmm);
    return BengaliUtils.formatTime12hBn(dt);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading && _data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_data == null) {
      return Center(
        child: FilledButton(
            onPressed: _load, child: const Text('নামাজের সময়সূচি লোড করুন')),
      );
    }

    final d = _data!;
    final qiblaAngle = _qiblaBearing();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.teal.shade800,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.location.upazila}, ${widget.location.district}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(d.gregorianDate,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                Text(BengaliUtils.formatBanglaDate(DateTime.now()),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500)),
                Text(d.hijriDate,
                    style:
                        const TextStyle(color: Colors.amberAccent, fontSize: 14)),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _nextPrayerLabel,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          color: Colors.indigo.shade900,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    const Text('সেহরির শেষ সময়',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    Text(_format12h(d.imsak),
                        style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
                Container(width: 1, height: 32, color: Colors.white24),
                Column(
                  children: [
                    const Text('ইফতারের সময়',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    Text(_format12h(d.maghrib),
                        style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
        ),
        SwitchListTile(
          title: const Text('দৈনিক নামাজের রিমাইন্ডার (অফলাইন এলার্ম)'),
          subtitle: const Text('প্রতি ওয়াক্তের শুরুতে ফোনে নোটিফিকেশন পাবেন'),
          value: _alarmEnabled,
          onChanged: _toggleAlarm,
        ),
        SwitchListTile(
          title: const Text('সেহরি শেষের ১০ মিনিট আগে অ্যালার্ম'),
          subtitle: const Text('সেহরি শেষ হওয়ার ১০ মিনিট আগে সতর্কতা'),
          value: _preSehriAlarmEnabled,
          onChanged: (val) async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('pre_sehri_alarm_enabled', val);
            setState(() => _preSehriAlarmEnabled = val);
            if (val) {
              await NotificationService.schedulePreSehriAlarm(d.imsak);
            } else {
              await NotificationService.cancelPreSehriAlarm();
            }
          },
        ),
        const Divider(),
        _prayerRow('সেহরির শেষ সময় (ইমসাক)', _format12h(d.imsak), Icons.nightlight),
        _prayerWindowRow(
          'ফজর',
          _format12h(d.fajr),
          _format12h(d.sunrise),
          Icons.wb_twilight,
        ),
        _prayerRow('সূর্যোদয়', _format12h(d.sunrise), Icons.wb_sunny_outlined),
        _prayerWindowRow(
          'জোহর',
          _format12h(d.dhuhr),
          _format12h(d.asr),
          Icons.wb_sunny,
        ),
        _prayerWindowRow(
          'আসর',
          _format12h(d.asr),
          _format12h(d.maghrib),
          Icons.sunny_snowing,
          note: 'সূর্যাস্তের ১৫ মিনিট আগে মাকরুহ সময় শুরু',
        ),
        _prayerWindowRow(
          'মাগরিব (ইফতার)',
          _format12h(d.maghrib),
          _format12h(d.isha),
          Icons.nights_stay,
        ),
        _prayerWindowRow(
          'ইশা',
          _format12h(d.isha),
          _format12h(d.fajr),
          Icons.bedtime,
          note: 'ইসলামী মধ্যরাত (${_format12h(d.midnight)}) পর্যন্ত পড়া উত্তম',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => setState(() => _showQibla = !_showQibla),
          icon: const Icon(Icons.explore),
          label: Text(_showQibla ? 'ক্বিবলা কম্পাস লুকান' : 'ক্বিবলা কম্পাস দেখুন'),
        ),
        if (_showQibla) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: StreamBuilder<CompassEvent>(
                stream: FlutterCompass.events,
                builder: (context, snapshot) {
                  final heading = snapshot.data?.heading;
                  if (heading == null) {
                    return Column(
                      children: [
                        const Icon(Icons.explore_off,
                            size: 40, color: Colors.grey),
                        const SizedBox(height: 8),
                        Text(
                          'আপনার ডিভাইসে কম্পাস সেন্সর পাওয়া যায়নি।\nক্বিবলার দিক: উত্তর থেকে ${BengaliUtils.toBnNumber(qiblaAngle.round())}° কোণে।',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    );
                  }
                  final diffRad = (qiblaAngle - heading) * pi / 180;
                  return Column(
                    children: [
                      Text(
                        'ক্বিবলা: ${BengaliUtils.toBnNumber(qiblaAngle.round())}°',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      Transform.rotate(
                        angle: diffRad,
                        child: const Icon(Icons.navigation,
                            size: 72, color: Colors.teal),
                      ),
                      const SizedBox(height: 8),
                      const Text('তীর চিহ্নটি কাবা শরীফের দিক নির্দেশ করছে'),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _prayerRow(String name, String time, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
      trailing: Text(time,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
    );
  }

  Widget _prayerWindowRow(
    String name,
    String startTime,
    String endTime,
    IconData icon, {
    String? note,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(name,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('শুরু: $startTime • শেষ: $endTime',
              style: const TextStyle(fontSize: 13.5)),
          if (note != null)
            Text(note,
                style: TextStyle(fontSize: 12.5, color: Colors.orange.shade800)),
        ],
      ),
      trailing: Text(startTime,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
    );
  }
}
