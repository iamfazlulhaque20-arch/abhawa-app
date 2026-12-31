import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather_model.dart';
import '../utils/bengali_utils.dart';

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
        '&hourly=temperature_2m,weather_code,precipitation_probability,visibility,uv_index'
        '&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max'
        '&timezone=Asia%2FDhaka&forecast_days=7',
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
    final hVis = (hourlyMap['visibility'] as List);
    final hUv = (hourlyMap['uv_index'] as List);

    final now = DateTime.now();
    final List<HourlyForecast> hourlyList = [];
    double currentUv = 0;
    double currentVis = 10000;

    for (int i = 0; i < hTimes.length; i++) {
      final dt = DateTime.parse(hTimes[i]);
      if (dt.isAfter(now.subtract(const Duration(hours: 1))) &&
          hourlyList.length < 24) {
        if (hourlyList.isEmpty) {
          currentUv = (hUv[i] as num?)?.toDouble() ?? 0;
          currentVis = (hVis[i] as num?)?.toDouble() ?? 10000;
        }
        hourlyList.add(HourlyForecast(
          time: dt,
          temp: (hTemps[i] as num).toDouble(),
          weatherCode: (hCodes[i] as num).toInt(),
          rainProb: (hProbs[i] as num?)?.toInt() ?? 0,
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
      isOffline: isOffline,
      lastUpdatedBn: lastUpdatedBn,
    );
  }
}
