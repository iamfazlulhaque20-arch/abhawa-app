import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../config/app_config.dart';
import '../utils/bengali_utils.dart';
import 'notification_service.dart';

const String kWeatherAlertTask = 'abhawa_periodic_weather_alert_task';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await BackgroundAlertService.runBackgroundCheck();
    } catch (_) {}
    return Future.value(true);
  });
}

class BackgroundAlertService {
  static Future<void> initAndSchedule() async {
    await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
    await Workmanager().registerPeriodicTask(
      'abhawa_alert_unique_id',
      kWeatherAlertTask,
      frequency: const Duration(minutes: 30),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  }

  static Future<void> runBackgroundCheck() async {
    final prefs = await SharedPreferences.getInstance();
    final locRaw = prefs.getString('saved_user_location_v1');
    double lat = AppConfig.defaultLat;
    double lon = AppConfig.defaultLon;
    String areaName = AppConfig.defaultNameBn;

    if (locRaw != null) {
      final m = jsonDecode(locRaw) as Map<String, dynamic>;
      lat = (m['latitude'] as num?)?.toDouble() ?? lat;
      lon = (m['longitude'] as num?)?.toDouble() ?? lon;
      areaName = (m['upazila'] ?? m['district'] ?? areaName).toString();
    }

    final checkTemp = prefs.getBool('notif_temp') ?? true;
    final checkRain = prefs.getBool('notif_rain') ?? true;
    final checkThunder = prefs.getBool('notif_thunder') ?? true;
    final checkQuake = prefs.getBool('notif_quake') ?? true;
    final checkCyclone = prefs.getBool('notif_cyclone') ?? true;

    final nowBdt = DateTime.now().toUtc().add(const Duration(hours: 6));
    final isEveningWindow = nowBdt.hour >= 19 && nowBdt.hour < 21;
    final todayKey = nowBdt.toIso8601String().substring(0, 10);

    // 1. Open-Meteo Forecast check
    if (checkTemp || checkRain || checkThunder || checkCyclone) {
      try {
        final uri = Uri.parse(
          'https://api.open-meteo.com/v1/forecast'
          '?latitude=$lat&longitude=$lon'
          '&current=weather_code,pressure_msl'
          '&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max'
          '&timezone=Asia%2FDhaka&forecast_days=2',
        );
        final res = await http.get(uri).timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final current = data['current'] as Map<String, dynamic>;
          final daily = data['daily'] as Map<String, dynamic>;

          final wCode = (current['weather_code'] as num?)?.toInt() ?? 0;
          final pressure =
              (current['pressure_msl'] as num?)?.toDouble() ?? 1013.0;
          final max0 = (daily['temperature_2m_max'][0] as num).toDouble();
          final min0 = (daily['temperature_2m_min'][0] as num).toDouble();
          final min1 = (daily['temperature_2m_min'][1] as num).toDouble();
          final rain0 =
              (daily['precipitation_probability_max'][0] as num?)?.toInt() ?? 0;

          if (checkThunder && (wCode == 95 || wCode == 96 || wCode == 99)) {
            await NotificationService.showAlertIfNew(
              eventKey: 'thunder_$todayKey',
              title: '⚠️ বজ্রপাত সতর্কতা ($areaName)',
              body:
                  '$areaName এলাকায় বজ্রসহ বৃষ্টির সম্ভাবনা রয়েছে। নিরাপদ আশ্রয়ে থাকুন।',
              id: 2001,
            );
          }
          if (checkTemp && (wCode == 45 || wCode == 48)) {
            await NotificationService.showAlertIfNew(
              eventKey: 'fog_$todayKey',
              title: '🌫️ ঘন কুয়াশা সতর্কতা ($areaName)',
              body:
                  '$areaName এলাকায় ঘন কুয়াশা বিরাজ করছে, যানবাহন ও চলাচলে সতর্ক থাকুন।',
              id: 2009,
            );
          }
          if (isEveningWindow && checkRain && rain0 >= 60) {
            await NotificationService.showAlertIfNew(
              eventKey: 'rain_$todayKey',
              title: '🌧️ বৃষ্টির সতর্কতা ($areaName)',
              body:
                  'আগামীকাল $areaName এলাকায় বৃষ্টির সম্ভাবনা ${BengaliUtils.toBnNumber(rain0)}%। বাইরে বের হলে ছাতা সাথে রাখুন।',
              id: 2002,
            );
          }
          if (isEveningWindow && checkTemp) {
            if (max0 >= 36.0) {
              await NotificationService.showAlertIfNew(
                eventKey: 'heat_$todayKey',
                title: '🔥 তাপপ্রবাহ সতর্কতা ($areaName)',
                body:
                    'আজ সর্বোচ্চ তাপমাত্রা ${BengaliUtils.toBnNumber(max0.round())}°C। প্রচুর পানি পান করুন।',
                id: 2003,
              );
            } else if (min0 <= 10.0) {
              await NotificationService.showAlertIfNew(
                eventKey: 'cold_$todayKey',
                title: '❄️ শৈত্যপ্রবাহ সতর্কতা ($areaName)',
                body:
                    'সর্বনিম্ন তাপমাত্রা ${BengaliUtils.toBnNumber(min0.round())}°C। গরম কাপড় ব্যবহার করুন।',
                id: 2004,
              );
            } else if ((min0 - min1) >= 3.0) {
              await NotificationService.showAlertIfNew(
                eventKey: 'drop_$todayKey',
                title: '🌡️ হঠাৎ তাপমাত্রা হ্রাস ($areaName)',
                body: 'আগামীকাল তাপমাত্রা ৩°C বা তার বেশি কমতে পারে।',
                id: 2005,
              );
            }
          }
          if (checkCyclone && pressure < 1002.0) {
            await NotificationService.showAlertIfNew(
              eventKey: 'pressure_$todayKey',
              title: '🌀 নিম্নচাপ সতর্কতা ($areaName)',
              body:
                  'বায়ুচাপ ১০০২ hPa এর নিচে নেমেছে। ঝড়ো হাওয়ার জন্য প্রস্তুত থাকুন।',
              id: 2006,
            );
          }
        }
      } catch (_) {}
    }

    // 2. USGS Earthquake check (last 60 mins, mag >= 4.0, within 450 km)
    if (checkQuake) {
      try {
        final start = DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 60))
            .toIso8601String();
        final uri = Uri.parse(
          'https://earthquake.usgs.gov/fdsnws/event/1/query'
          '?format=geojson&starttime=$start&minmagnitude=4.0'
          '&minlatitude=15&maxlatitude=28&minlongitude=80&maxlongitude=98',
        );
        final res = await http.get(uri).timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final features = (data['features'] as List?) ?? [];
          for (final f in features) {
            final props = f['properties'] as Map<String, dynamic>;
            final coords = f['geometry']['coordinates'] as List;
            final qLon = (coords[0] as num).toDouble();
            final qLat = (coords[1] as num).toDouble();
            final dist = BengaliUtils.haversineKm(lat, lon, qLat, qLon);
            if (dist <= 450.0) {
              final mag = (props['mag'] as num).toDouble();
              final id = f['id'].toString();
              await NotificationService.showAlertIfNew(
                eventKey: 'quake_$id',
                title: '🔴 ভূমিকম্প সতর্কতা (মাত্রা ${BengaliUtils.toBnNumber(mag.toStringAsFixed(1))})',
                body:
                    'আপনার অবস্থান থেকে প্রায় ${BengaliUtils.toBnNumber(dist.round())} কি.মি. দূরে ভূমিকম্প অনুভূত হয়েছে।',
                id: 2007,
              );
              break;
            }
          }
        }
      } catch (_) {}
    }

    // 3. GDACS Cyclone check
    if (checkCyclone) {
      try {
        final uri = Uri.parse(
          'https://www.gdacs.org/gdacsapi/api/events/geteventlist/SEARCH?eventlist=TC',
        );
        final res = await http.get(uri).timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final features = (data['features'] as List?) ?? [];
          final cutoffUtc =
              DateTime.now().toUtc().subtract(const Duration(hours: 12));
          for (final f in features) {
            final props = (f['properties'] as Map<String, dynamic>?) ?? {};
            final isCurrent =
                props['iscurrent']?.toString().toLowerCase() == 'true';
            if (!isCurrent) continue;

            final todateStr = props['todate']?.toString();
            if (todateStr != null && todateStr.isNotEmpty) {
              final todateDt = DateTime.tryParse(todateStr)?.toUtc();
              if (todateDt != null && todateDt.isBefore(cutoffUtc)) continue;
            }

            final coords = f['geometry']['coordinates'] as List;
            final cLon = (coords[0] as num).toDouble();
            final cLat = (coords[1] as num).toDouble();
            if (cLat >= 10 && cLat <= 25 && cLon >= 80 && cLon <= 95) {
              final eventId = props['eventid'].toString();
              final name = (props['name'] ?? 'ঘূর্ণিঝড়').toString();
              await NotificationService.showAlertIfNew(
                eventKey: 'cyclone_${eventId}_$todayKey',
                title: '🌀 বঙ্গোপসাগরে ঘূর্ণিঝড় সতর্কতা',
                body:
                    'বঙ্গোপসাগরে "$name" সক্রিয় রয়েছে। উপকূলীয় ও পার্শ্ববর্তী এলাকার বাসিন্দারা সতর্ক থাকুন।',
                id: 2008,
              );
              break;
            }
          }
        }
      } catch (_) {}
    }
  }
}
