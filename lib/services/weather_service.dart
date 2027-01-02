import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather_model.dart';
import '../utils/bengali_utils.dart';

class DistrictExtreme {
  final String nameBn;
  final double value;
  const DistrictExtreme({required this.nameBn, required this.value});
}

class BdExtremes {
  final List<DistrictExtreme> hottest;
  final List<DistrictExtreme> coolest;
  final List<DistrictExtreme> rainiest;
  const BdExtremes({
    required this.hottest,
    required this.coolest,
    required this.rainiest,
  });
}

class WeatherService {
  static String _cacheKey(double lat, double lon) =>
      'weather_cache_${lat.toStringAsFixed(2)}_${lon.toStringAsFixed(2)}';

  Future<WeatherBundle> fetchWeather(double lat, double lon) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _cacheKey(lat, lon);

    try {
      final forecastUri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$lat&longitude=$lon'
        '&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,pressure_msl,wind_speed_10m,wind_direction_10m'
        '&hourly=temperature_2m,weather_code,precipitation_probability,precipitation,wind_speed_10m,visibility,uv_index'
        '&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max'
        '&timezone=Asia%2FDhaka&past_days=1&forecast_days=7',
      );
      final aqiUri = Uri.parse(
        'https://air-quality-api.open-meteo.com/v1/air-quality'
        '?latitude=$lat&longitude=$lon'
        '&current=us_aqi,european_aqi,pm10,pm2_5&timezone=Asia%2FDhaka',
      );

      final responses = await Future.wait([
        http.get(forecastUri).timeout(const Duration(seconds: 12)),
        http.get(aqiUri).timeout(const Duration(seconds: 12)),
      ]);

      if (responses[0].statusCode == 200) {
        final forecastJson =
            jsonDecode(responses[0].body) as Map<String, dynamic>;
        Map<String, dynamic>? aqiJson;
        if (responses[1].statusCode == 200) {
          aqiJson = jsonDecode(responses[1].body) as Map<String, dynamic>;
        }

        final nowBn = BengaliUtils.formatTime12hBn(DateTime.now());
        await prefs.setString(
          key,
          jsonEncode({
            'forecast': forecastJson,
            'aqi': aqiJson,
            'updated_bn': nowBn,
          }),
        );

        return _parseBundle(forecastJson, aqiJson,
            isOffline: false, lastUpdatedBn: nowBn);
      }
      throw Exception('Weather API error');
    } catch (_) {
      final cached = prefs.getString(key);
      if (cached != null) {
        final decoded = jsonDecode(cached) as Map<String, dynamic>;
        return _parseBundle(
          decoded['forecast'] as Map<String, dynamic>,
          decoded['aqi'] as Map<String, dynamic>?,
          isOffline: true,
          lastUpdatedBn: decoded['updated_bn'] as String?,
        );
      }
      rethrow;
    }
  }

  WeatherBundle _parseBundle(
    Map<String, dynamic> f,
    Map<String, dynamic>? aqiJson, {
    required bool isOffline,
    String? lastUpdatedBn,
  }) {
    final current = f['current'] as Map<String, dynamic>;
    final hourlyMap = f['hourly'] as Map<String, dynamic>;
    final dailyMap = f['daily'] as Map<String, dynamic>;

    final hTimes = (hourlyMap['time'] as List).cast<String>();
    final hTemps = (hourlyMap['temperature_2m'] as List);
    final hCodes = (hourlyMap['weather_code'] as List);
    final hProbs = (hourlyMap['precipitation_probability'] as List);
    final hRainMm = (hourlyMap['precipitation'] as List?);
    final hWind = (hourlyMap['wind_speed_10m'] as List?);
    final hVis = (hourlyMap['visibility'] as List);
    final hUv = (hourlyMap['uv_index'] as List);

    final now = DateTime.now();
    final List<HourlyForecast> hourlyList = [];
    double currentUv = 0;
    double currentVis = 10000;

    for (int i = 0; i < hTimes.length; i++) {
      final dt = DateTime.parse(hTimes[i]);
      if (dt.isAfter(now.subtract(const Duration(hours: 1))) &&
          hourlyList.length < 72) {
        if (hourlyList.isEmpty) {
          currentUv = (hUv[i] as num?)?.toDouble() ?? 0;
          currentVis = (hVis[i] as num?)?.toDouble() ?? 10000;
        }
        hourlyList.add(HourlyForecast(
          time: dt,
          temp: (hTemps[i] as num).toDouble(),
          weatherCode: (hCodes[i] as num).toInt(),
          rainProb: (hProbs[i] as num?)?.toInt() ?? 0,
          rainMm: hRainMm != null ? (hRainMm[i] as num?)?.toDouble() ?? 0.0 : 0.0,
          windSpeed: hWind != null ? (hWind[i] as num?)?.toDouble() ?? 0.0 : 0.0,
        ));
      }
    }

    final dTimes = (dailyMap['time'] as List).cast<String>();
    final dMax = (dailyMap['temperature_2m_max'] as List);
    final dMin = (dailyMap['temperature_2m_min'] as List);
    final dCodes = (dailyMap['weather_code'] as List);
    final dRain = (dailyMap['precipitation_probability_max'] as List);
    final dSunrise = (dailyMap['sunrise'] as List).cast<String>();
    final dSunset = (dailyMap['sunset'] as List).cast<String>();

    final List<DailyForecast> dailyList = [];
    for (int i = 0; i < dTimes.length; i++) {
      dailyList.add(DailyForecast(
        date: DateTime.parse(dTimes[i]),
        maxTemp: (dMax[i] as num).toDouble(),
        minTemp: (dMin[i] as num).toDouble(),
        weatherCode: (dCodes[i] as num).toInt(),
        rainProbMax: (dRain[i] as num?)?.toInt() ?? 0,
        sunrise: DateTime.parse(dSunrise[i]),
        sunset: DateTime.parse(dSunset[i]),
      ));
    }

    AirQualityData? aqi;
    if (aqiJson != null && aqiJson['current'] != null) {
      final ac = aqiJson['current'] as Map<String, dynamic>;
      aqi = AirQualityData(
        usAqi: (ac['us_aqi'] as num?)?.toInt() ?? 0,
        europeanAqi: (ac['european_aqi'] as num?)?.toInt() ?? 0,
        pm25: (ac['pm2_5'] as num?)?.toDouble() ?? 0,
        pm10: (ac['pm10'] as num?)?.toDouble() ?? 0,
      );
    }

    final pressure = (current['pressure_msl'] as num?)?.toDouble() ?? 1013;
    final wCode = (current['weather_code'] as num).toInt();
    final List<SevereAlertBanner> alerts = [];

    if (pressure < 1002.0) {
      alerts.add(const SevereAlertBanner(
        title: 'লঘুচাপ / নিম্নচাপ সতর্কতা',
        message: 'বায়ুচাপ স্বাভাবিকের চেয়ে কম (< ১০০২ hPa)। উপকূলীয় ও পার্শ্ববর্তী এলাকায় ঝড়ো হাওয়ার সম্ভাবনা রয়েছে।',
        severity: 'high',
      ));
    }
    if (wCode == 95 || wCode == 96 || wCode == 99) {
      alerts.add(const SevereAlertBanner(
        title: 'বজ্রপাত ও কালবৈশাখী সতর্কতা',
        message: 'বর্তমানে বজ্রসহ বৃষ্টির সম্ভাবনা রয়েছে। খোলা জায়গা ও গাছের নিচে অবস্থান করা থেকে বিরত থাকুন।',
        severity: 'high',
      ));
    }
    if (wCode == 45 || wCode == 48 || currentVis <= 1000) {
      alerts.add(const SevereAlertBanner(
        title: '🌫️ ঘন কুয়াশা সতর্কতা',
        message: 'এলাকায় ঘন কুয়াশা বিরাজ করছে, যানবাহন ও চলাচলে সতর্ক থাকুন।',
        severity: 'medium',
      ));
    }
    if (dailyList.isNotEmpty) {
      if (dailyList[0].maxTemp >= 36.0) {
        alerts.add(const SevereAlertBanner(
          title: 'তাপপ্রবাহ সতর্কতা',
          message: 'আজ সর্বোচ্চ তাপমাত্রা ৩৬°C ছাড়িয়েছে। প্রচুর পানি পান করুন এবং রোদ এড়িয়ে চলুন।',
          severity: 'medium',
        ));
      }
      if (dailyList[0].minTemp <= 10.0) {
        alerts.add(const SevereAlertBanner(
          title: 'শৈত্যপ্রবাহ সতর্কতা',
          message: 'সর্বনিম্ন তাপমাত্রা ১০°C বা তার নিচে নেমেছে। পর্যাপ্ত গরম কাপড় ব্যবহার করুন।',
          severity: 'medium',
        ));
      }
      if (dailyList.length > 1 &&
          (dailyList[0].minTemp - dailyList[1].minTemp) >= 3.0) {
        alerts.add(const SevereAlertBanner(
          title: 'হঠাৎ তাপমাত্রা হ্রাসের পূর্বাভাস',
          message: 'আগামীকাল তাপমাত্রা ৩°C বা তার বেশি কমতে পারে।',
          severity: 'medium',
        ));
      }
    }

    final double? yesterdayDiff = dailyList.length >= 2
        ? dailyList[1].maxTemp - dailyList[0].maxTemp
        : null;

    return WeatherBundle(
      currentTemp: (current['temperature_2m'] as num).toDouble(),
      feelsLike: (current['apparent_temperature'] as num).toDouble(),
      humidity: (current['relative_humidity_2m'] as num).toInt(),
      windSpeed: (current['wind_speed_10m'] as num).toDouble(),
      windDirection: (current['wind_direction_10m'] as num).toInt(),
      pressureMsl: pressure,
      uvIndex: currentUv,
      visibilityMeters: currentVis,
      weatherCode: wCode,
      isDay: (current['is_day'] as num?)?.toInt() == 1,
      hourly: hourlyList,
      daily: dailyList,
      aqi: aqi,
      alerts: alerts,
      yesterdayTempDiff: yesterdayDiff,
      isOffline: isOffline,
      lastUpdatedBn: lastUpdatedBn,
    );
  }

  Future<BdExtremes?> fetchBdExtremes() async {
    const cacheKey = 'bd_90_upazila_extremes_v1';
    const tsKey = 'bd_90_upazila_extremes_ts_v1';
    final prefs = await SharedPreferences.getInstance();
    final lastTs = prefs.getInt(tsKey) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (nowMs - lastTs < 1800000) {
      final cached = prefs.getString(cacheKey);
      if (cached != null) {
        return _parseExtremes(jsonDecode(cached) as Map<String, dynamic>);
      }
    }

    try {
      final raw = await rootBundle.loadString('assets/data/bd_locations.json');
      final locData = jsonDecode(raw) as Map<String, dynamic>;
      final upazilas =
          (locData['upazilas'] as List).cast<Map<String, dynamic>>();

      const extremeNamesEn = {
        'Tetulia',
        'Sreemangal',
        'Ishwardi',
        'Teknaf',
        'Kalapara',
        'Mongla',
        'Rajarhat',
        'Dimla',
        'Saidpur',
        'Badalgachhi',
        'Tarash',
        'Sitakunda',
        'Kutubdia',
        'Sandwip',
        'Hatiya',
        'Nikli',
        'Srimangal',
        'Bhola Sadar',
        'Patenga',
        'Hatia',
        'Sylhet Sadar',
        'Rajshahi',
        'Khulna',
        'Chuadanga Sadar',
        'Jashore Sadar',
        'Dinajpur Sadar',
      };

      final List<Map<String, dynamic>> selected = [];
      final Set<String> seenIds = {};
      for (final u in upazilas) {
        final nameEn = (u['name_en'] ?? '').toString();
        if (nameEn.contains('Sadar') || extremeNamesEn.contains(nameEn)) {
          final id = u['id'].toString();
          if (seenIds.add(id)) {
            selected.add(u);
          }
        }
        if (selected.length >= 90) break;
      }

      final lats = selected
          .map((u) => (u['latitude'] as num).toStringAsFixed(2))
          .join(',');
      final lons = selected
          .map((u) => (u['longitude'] as num).toStringAsFixed(2))
          .join(',');

      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$lats&longitude=$lons'
        '&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max'
        '&timezone=Asia%2FDhaka&forecast_days=1',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List;
        final List<Map<String, dynamic>> items = [];
        for (int i = 0; i < list.length && i < selected.length; i++) {
          final daily = list[i]['daily'] as Map<String, dynamic>?;
          if (daily == null) continue;
          final uName = selected[i]['name_bn'].toString();
          final dName = selected[i]['district_bn'].toString();
          items.add({
            'name_bn': '$uName, $dName',
            'max': (daily['temperature_2m_max'][0] as num).toDouble(),
            'min': (daily['temperature_2m_min'][0] as num).toDouble(),
            'rain':
                (daily['precipitation_probability_max'][0] as num?)?.toDouble() ??
                    0.0,
          });
        }
        final payload = {'items': items};
        await prefs.setString(cacheKey, jsonEncode(payload));
        await prefs.setInt(tsKey, nowMs);
        return _parseExtremes(payload);
      }
    } catch (_) {
      final cached = prefs.getString(cacheKey);
      if (cached != null) {
        return _parseExtremes(jsonDecode(cached) as Map<String, dynamic>);
      }
    }
    return null;
  }

  BdExtremes _parseExtremes(Map<String, dynamic> data) {
    final items = (data['items'] as List).cast<Map<String, dynamic>>();
    final byMax = List<Map<String, dynamic>>.from(items)
      ..sort((a, b) => (b['max'] as num).compareTo(a['max'] as num));
    final byMin = List<Map<String, dynamic>>.from(items)
      ..sort((a, b) => (a['min'] as num).compareTo(b['min'] as num));
    final byRain = List<Map<String, dynamic>>.from(items)
      ..sort((a, b) => (b['rain'] as num).compareTo(a['rain'] as num));

    return BdExtremes(
      hottest: byMax
          .take(3)
          .map((e) => DistrictExtreme(
              nameBn: e['name_bn'].toString(),
              value: (e['max'] as num).toDouble()))
          .toList(),
      coolest: byMin
          .take(3)
          .map((e) => DistrictExtreme(
              nameBn: e['name_bn'].toString(),
              value: (e['min'] as num).toDouble()))
          .toList(),
      rainiest: byRain
          .take(2)
          .map((e) => DistrictExtreme(
              nameBn: e['name_bn'].toString(),
              value: (e['rain'] as num).toDouble()))
          .toList(),
    );
  }
}
