import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/prayer_model.dart';
import '../utils/bengali_utils.dart';

class PrayerService {
  static String _cacheKey(double lat, double lon) =>
      'prayer_cache_${lat.toStringAsFixed(2)}_${lon.toStringAsFixed(2)}';

  Future<PrayerTimesData> fetchPrayerTimes(double lat, double lon) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _cacheKey(lat, lon);

    try {
      final uri = Uri.parse(
        'https://api.aladhan.com/v1/timings?latitude=$lat&longitude=$lon&method=1&school=1&adjustment=-1',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final data = decoded['data'] as Map<String, dynamic>;
        final nowBn = BengaliUtils.formatTime12hBn(DateTime.now());
        await prefs.setString(
          key,
          jsonEncode({'data': data, 'updated_bn': nowBn}),
        );
        return _parse(data, isOffline: false, lastUpdatedBn: nowBn);
      }
      throw Exception('Aladhan API error');
    } catch (_) {
      final cached = prefs.getString(key);
      if (cached != null) {
        final decoded = jsonDecode(cached) as Map<String, dynamic>;
        return _parse(
          decoded['data'] as Map<String, dynamic>,
          isOffline: true,
          lastUpdatedBn: decoded['updated_bn'] as String?,
        );
      }
      rethrow;
    }
  }

  PrayerTimesData _parse(
    Map<String, dynamic> data, {
    required bool isOffline,
    String? lastUpdatedBn,
  }) {
    final timings = data['timings'] as Map<String, dynamic>;
    final date = data['date'] as Map<String, dynamic>;
    final hijri = date['hijri'] as Map<String, dynamic>;
    final hijriMonth = (hijri['month'] as Map<String, dynamic>)['en'] ?? '';
    final hijriStr =
        '${BengaliUtils.toBnNumber(hijri['day'])} $hijriMonth ${BengaliUtils.toBnNumber(hijri['year'])} হিজরি';
    final gregStr = BengaliUtils.formatDateBn(DateTime.now());

    String clean(String key) =>
        (timings[key] ?? '00:00').toString().split(' ').first;

    return PrayerTimesData(
      fajr: clean('Fajr'),
      sunrise: clean('Sunrise'),
      dhuhr: clean('Dhuhr'),
      asr: clean('Asr'),
      maghrib: clean('Maghrib'),
      isha: clean('Isha'),
      imsak: clean('Imsak'),
      midnight: clean('Midnight'),
      hijriDate: hijriStr,
      gregorianDate: gregStr,
      isOffline: isOffline,
      lastUpdatedBn: lastUpdatedBn,
    );
  }
}
