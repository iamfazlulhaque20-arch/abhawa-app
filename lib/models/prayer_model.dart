class PrayerTimesData {
  final String fajr;
  final String sunrise;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;
  final String imsak;
  final String midnight;
  final String hijriDate;
  final String gregorianDate;
  final bool isOffline;
  final String? lastUpdatedBn;

  const PrayerTimesData({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.imsak,
    required this.midnight,
    required this.hijriDate,
    required this.gregorianDate,
    this.isOffline = false,
    this.lastUpdatedBn,
  });
}
