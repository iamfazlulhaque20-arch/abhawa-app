class HourlyForecast {
  final DateTime time;
  final double temp;
  final int weatherCode;
  final int rainProb;
  final double rainMm;
  final double windSpeed;

  const HourlyForecast({
    required this.time,
    required this.temp,
    required this.weatherCode,
    required this.rainProb,
    this.rainMm = 0.0,
    this.windSpeed = 0.0,
  });
}

class DailyForecast {
  final DateTime date;
  final double maxTemp;
  final double minTemp;
  final int weatherCode;
  final int rainProbMax;
  final DateTime sunrise;
  final DateTime sunset;

  const DailyForecast({
    required this.date,
    required this.maxTemp,
    required this.minTemp,
    required this.weatherCode,
    required this.rainProbMax,
    required this.sunrise,
    required this.sunset,
  });
}

class AirQualityData {
  final int usAqi;
  final int europeanAqi;
  final double pm25;
  final double pm10;

  const AirQualityData({
    required this.usAqi,
    required this.europeanAqi,
    required this.pm25,
    required this.pm10,
  });
}

class SevereAlertBanner {
  final String title;
  final String message;
  final String severity; // 'high', 'medium'

  const SevereAlertBanner({
    required this.title,
    required this.message,
    required this.severity,
  });
}

class WeatherBundle {
  final double currentTemp;
  final double feelsLike;
  final int humidity;
  final double windSpeed;
  final int windDirection;
  final double pressureMsl;
  final double uvIndex;
  final double visibilityMeters;
  final int weatherCode;
  final bool isDay;
  final List<HourlyForecast> hourly;
  final List<DailyForecast> daily;
  final AirQualityData? aqi;
  final List<SevereAlertBanner> alerts;
  final double? yesterdayTempDiff;
  final bool isOffline;
  final String? lastUpdatedBn;

  const WeatherBundle({
    required this.currentTemp,
    required this.feelsLike,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.pressureMsl,
    required this.uvIndex,
    required this.visibilityMeters,
    required this.weatherCode,
    required this.isDay,
    required this.hourly,
    required this.daily,
    this.aqi,
    this.alerts = const [],
    this.yesterdayTempDiff,
    this.isOffline = false,
    this.lastUpdatedBn,
  });
}
