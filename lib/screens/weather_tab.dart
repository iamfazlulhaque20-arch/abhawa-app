import 'package:flutter/material.dart';
import '../models/location_model.dart';
import '../models/weather_model.dart';
import '../services/weather_service.dart';
import '../utils/bengali_utils.dart';

class WeatherTab extends StatefulWidget {
  final UserLocation location;
  final VoidCallback onSwitchLocation;

  const WeatherTab({
    super.key,
    required this.location,
    required this.onSwitchLocation,
  });

  @override
  State<WeatherTab> createState() => _WeatherTabState();
}

class _WeatherTabState extends State<WeatherTab> {
  final WeatherService _service = WeatherService();
  WeatherBundle? _bundle;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant WeatherTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location.latitude != widget.location.latitude ||
        oldWidget.location.longitude != widget.location.longitude) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await _service.fetchWeather(
          widget.location.latitude, widget.location.longitude);
      if (mounted) {
        setState(() {
          _bundle = b;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'আবহাওয়ার তথ্য লোড করা যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করুন।';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _bundle == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _bundle == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 56, color: Colors.grey),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('আবার চেষ্টা করুন')),
            ],
          ),
        ),
      );
    }

    final b = _bundle!;
    final isDay = b.isDay;
    final gradientColors = isDay
        ? [const Color(0xFF0D47A1), const Color(0xFF1976D2), const Color(0xFF42A5F5)]
        : [const Color(0xFF0A192F), const Color(0xFF112240), const Color(0xFF1D3557)];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: gradientColors,
        ),
      ),
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (b.isOffline)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade800,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'অফলাইন মোড (সর্বশেষ আপডেট: ${b.lastUpdatedBn ?? "অজানা"})',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),

            // Severe Weather Banners
            ...b.alerts.map((a) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: a.severity == 'high'
                        ? Colors.red.shade700.withValues(alpha: 0.92)
                        : Colors.deepOrange.shade600.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded,
                          color: Colors.white),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.title,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(a.message,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                )),

            // Hero Card
            InkWell(
              onTap: widget.onSwitchLocation,
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.white70, size: 18),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${widget.location.upazila}, ${widget.location.district}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${BengaliUtils.toBnNumber(b.currentTemp.round())}°C',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 56,
                          fontWeight: FontWeight.bold),
                    ),
                    Text(
                      BengaliUtils.weatherLabelBn(b.weatherCode),
                      style:
                          const TextStyle(color: Colors.white, fontSize: 18),
                    ),
                    Text(
                      'অনুভূত হচ্ছে ${BengaliUtils.toBnNumber(b.feelsLike.round())}°C',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
                Icon(
                  BengaliUtils.weatherIcon(b.weatherCode, isNight: !isDay),
                  size: 76,
                  color: Colors.amber.shade200,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Metrics Grid
            _GlassCard(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _MetricItem(
                          icon: Icons.water_drop,
                          label: 'আর্দ্রতা',
                          value: '${BengaliUtils.toBnNumber(b.humidity)}%'),
                      _MetricItem(
                          icon: Icons.air,
                          label: 'বাতাস',
                          value:
                              '${BengaliUtils.toBnNumber(b.windSpeed.round())} কি.মি./ঘ'),
                      _MetricItem(
                          icon: Icons.speed,
                          label: 'বায়ুচাপ',
                          value:
                              '${BengaliUtils.toBnNumber(b.pressureMsl.round())} hPa'),
                    ],
                  ),
                  const Divider(color: Colors.white24, height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _MetricItem(
                          icon: Icons.wb_sunny_outlined,
                          label: 'UV ইনডেক্স',
                          value: BengaliUtils.toBnNumber(
                              b.uvIndex.toStringAsFixed(1))),
                      _MetricItem(
                          icon: Icons.visibility,
                          label: 'দৃশ্যমানতা',
                          value:
                              '${BengaliUtils.toBnNumber((b.visibilityMeters / 1000).toStringAsFixed(1))} কি.মি.'),
                      if (b.daily.isNotEmpty)
                        _MetricItem(
                            icon: Icons.wb_twilight,
                            label: 'সূর্যোদয় / অস্ত',
                            value:
                                '${BengaliUtils.formatTime12hBn(b.daily.first.sunrise).split(' ').last} / ${BengaliUtils.formatTime12hBn(b.daily.first.sunset).split(' ').last}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Air Quality Card
            if (b.aqi != null)
              _GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('বায়ুমান (Air Quality)',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: BengaliUtils.aqiColor(b.aqi!.usAqi),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'US AQI: ${BengaliUtils.toBnNumber(b.aqi!.usAqi)}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      BengaliUtils.aqiAdviceBn(b.aqi!.usAqi),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'PM2.5: ${BengaliUtils.toBnNumber(b.aqi!.pm25.toStringAsFixed(1))} µg/m³  •  PM10: ${BengaliUtils.toBnNumber(b.aqi!.pm10.toStringAsFixed(1))} µg/m³',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),

            // Hourly Forecast
            const Text('ঘণ্টাভিত্তিক পূর্বাভাস (২৪ ঘণ্টা)',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            const SizedBox(height: 8),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: b.hourly.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final h = b.hourly[i];
                  return Container(
                    width: 76,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          BengaliUtils.formatTime12hBn(h.time)
                              .split(' ')
                              .last,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11),
                        ),
                        Icon(BengaliUtils.weatherIcon(h.weatherCode),
                            color: Colors.white, size: 24),
                        Text(
                          '${BengaliUtils.toBnNumber(h.temp.round())}°',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '💧${BengaliUtils.toBnNumber(h.rainProb)}%',
                          style: const TextStyle(
                              color: Colors.lightBlueAccent, fontSize: 11),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // 7-Day Forecast
            const Text('৭ দিনের পূর্বাভাস',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            const SizedBox(height: 8),
            _GlassCard(
              child: Column(
                children: b.daily.map((d) {
                  final dayName = d.date.day == DateTime.now().day
                      ? 'আজ'
                      : BengaliUtils.weekdayBn(d.date.weekday);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: Text(dayName,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500)),
                        ),
                        Icon(BengaliUtils.weatherIcon(d.weatherCode),
                            color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text('💧${BengaliUtils.toBnNumber(d.rainProbMax)}%',
                            style: const TextStyle(
                                color: Colors.lightBlueAccent, fontSize: 12)),
                        const Spacer(),
                        Text(
                          '${BengaliUtils.toBnNumber(d.minTemp.round())}° / ${BengaliUtils.toBnNumber(d.maxTemp.round())}°',
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: child,
    );
  }
}

class _MetricItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _MetricItem(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 20),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }
}
