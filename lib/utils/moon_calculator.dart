import 'dart:math';

class MoonInfo {
  final double ageDays;
  final double phase; // 0..1 (0 = New, 0.5 = Full)
  final double illuminationPercent;
  final String phaseNameBn;
  final bool isWaxing;
  final DateTime? moonrise;
  final DateTime? moonset;

  const MoonInfo({
    required this.ageDays,
    required this.phase,
    required this.illuminationPercent,
    required this.phaseNameBn,
    required this.isWaxing,
    this.moonrise,
    this.moonset,
  });
}

/// Pure-Dart Meeus / SunCalc lunar calculator (works 100% offline).
class MoonCalculator {
  static const double _rad = pi / 180.0;
  static const double _dayMs = 86400000.0;
  static const double _j1970 = 2440588.0;
  static const double _j2000 = 2451545.0;
  static const double _e = _rad * 23.4397; // obliquity of the Earth
  static const double _synodicMonth = 29.53058867;

  static double _toJulian(DateTime date) =>
      date.millisecondsSinceEpoch / _dayMs - 0.5 + _j1970;

  static double _toDays(DateTime date) => _toJulian(date) - _j2000;

  static double _rightAscension(double l, double b) =>
      atan2(sin(l) * cos(_e) - tan(b) * sin(_e), cos(l));

  static double _declination(double l, double b) =>
      asin(sin(b) * cos(_e) + cos(b) * sin(_e) * sin(l));

  static double _siderealTime(double d, double lw) =>
      _rad * (280.16 + 360.9856235 * d) - lw;

  static double _altitude(double h, double phi, double dec) =>
      asin(sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(h));

  static Map<String, double> _moonCoords(double d) {
    final l = _rad * (218.316 + 13.176396 * d);
    final m = _rad * (134.963 + 13.064993 * d);
    final f = _rad * (93.272 + 13.229350 * d);

    final lon = l + _rad * 6.289 * sin(m);
    final lat = _rad * 5.128 * sin(f);
    final dt = 385001.0 - 20905.0 * cos(m);

    return {
      'ra': _rightAscension(lon, lat),
      'dec': _declination(lon, lat),
      'dist': dt,
    };
  }

  static double _moonAltitude(DateTime date, double lat, double lon) {
    final lw = _rad * -lon;
    final phi = _rad * lat;
    final d = _toDays(date);
    final c = _moonCoords(d);
    final h = _siderealTime(d, lw) - c['ra']!;
    var alt = _altitude(h, phi, c['dec']!);
    // Refraction correction
    alt += _rad * 0.017 / tan(alt + _rad * 10.26 / (alt + _rad * 5.10));
    return alt;
  }

  static MoonInfo calculate(DateTime localDate, double lat, double lon) {
    // Reference New Moon: 2000-01-06 18:14 UTC
    final refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);
    final diffDays =
        localDate.toUtc().difference(refNewMoon).inSeconds / 86400.0;
    final ageDays = ((diffDays % _synodicMonth) + _synodicMonth) % _synodicMonth;
    final phase = ageDays / _synodicMonth;
    final isWaxing = phase < 0.5;
    final illum = (1.0 - cos(2.0 * pi * phase)) * 50.0;

    String phaseNameBn;
    if (phase < 0.03 || phase > 0.97) {
      phaseNameBn = 'অমাবস্যা';
    } else if (phase < 0.22) {
      phaseNameBn = 'শুক্লপক্ষ (বর্ধনশীল কাস্তে)';
    } else if (phase < 0.28) {
      phaseNameBn = 'শুক্লা অষ্টমী (প্রথম চতুর্থাংশ)';
    } else if (phase < 0.47) {
      phaseNameBn = 'শুক্লপক্ষ (পূর্ণিমামুখী)';
    } else if (phase <= 0.53) {
      phaseNameBn = 'পূর্ণিমা';
    } else if (phase < 0.72) {
      phaseNameBn = 'কৃষ্ণপক্ষ (ক্ষীয়মাণ)';
    } else if (phase < 0.78) {
      phaseNameBn = 'কৃষ্ণা অষ্টমী (শেষ চতুর্থাংশ)';
    } else {
      phaseNameBn = 'কৃষ্ণপক্ষ (ক্ষীয়মাণ কাস্তে)';
    }

    // Search moonrise & moonset across the local day (00:00 to 24:00)
    final startOfDay = DateTime(localDate.year, localDate.month, localDate.day);
    final hc = 0.133 * _rad;
    DateTime? rise;
    DateTime? set;

    double h0 = _moonAltitude(startOfDay, lat, lon) - hc;
    for (int i = 1; i <= 24; i++) {
      final t1 = startOfDay.add(Duration(hours: i));
      final h1 = _moonAltitude(t1, lat, lon) - hc;
      if (h0 <= 0 && h1 > 0 && rise == null) {
        final frac = -h0 / (h1 - h0);
        rise = startOfDay
            .add(Duration(minutes: ((i - 1 + frac) * 60).round()));
      } else if (h0 >= 0 && h1 < 0 && set == null) {
        final frac = h0 / (h0 - h1);
        set = startOfDay
            .add(Duration(minutes: ((i - 1 + frac) * 60).round()));
      }
      h0 = h1;
    }

    return MoonInfo(
      ageDays: ageDays,
      phase: phase,
      illuminationPercent: illum,
      phaseNameBn: phaseNameBn,
      isWaxing: isWaxing,
      moonrise: rise,
      moonset: set,
    );
  }
}
