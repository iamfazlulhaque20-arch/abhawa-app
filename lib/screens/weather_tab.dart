import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/location_model.dart';
import '../models/weather_model.dart';
import '../services/weather_service.dart';
import '../utils/bengali_utils.dart';
import '../utils/moon_calculator.dart';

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

class _WeatherTabState extends State<WeatherTab>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  @override
  bool get wantKeepAlive => true;

  final WeatherService _service = WeatherService();
  WeatherBundle? _bundle;
  BdExtremes? _extremes;
  bool _loading = true;
  String? _error;
  late final AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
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

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final b = await _service.fetchWeather(
          widget.location.latitude, widget.location.longitude);
      final ext = await _service.fetchBdExtremes();
      if (mounted) {
        setState(() {
          _bundle = b;
          _extremes = ext;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'আবহাওয়ার তথ্য লোড করা যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করুন।';
          _loading = false;
        });
      }
    }
  }

  String _windDirectionBn(int deg) {
    const dirs = [
      'উত্তর',
      'উত্তর-পূর্ব',
      'পূর্ব',
      'দক্ষিণ-পূর্ব',
      'দক্ষিণ',
      'দক্ষিণ-পশ্চিম',
      'পশ্চিম',
      'উত্তর-পশ্চিম',
    ];
    return dirs[((deg % 360) / 45).round() % 8];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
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
              FilledButton(
                  onPressed: _load, child: const Text('আবার চেষ্টা করুন')),
            ],
          ),
        ),
      );
    }

    final b = _bundle!;
    final isDay = b.isDay;
    final gradientColors = isDay
        ? [
            const Color(0xFF0D47A1),
            const Color(0xFF1976D2),
            const Color(0xFF42A5F5)
          ]
        : [
            const Color(0xFF0A192F),
            const Color(0xFF112240),
            const Color(0xFF1D3557)
          ];

    final moon = MoonCalculator.calculate(
      DateTime.now(),
      widget.location.latitude,
      widget.location.longitude,
    );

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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12),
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

            // Animated Hero Sky Card
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _animCtrl,
                        builder: (_, __) => CustomPaint(
                          painter: _SkyPainter(
                            progress: _animCtrl.value,
                            weatherCode: b.weatherCode,
                            isDay: isDay,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: widget.onSwitchLocation,
                          child: Row(
                            children: [
                              const Icon(Icons.location_on,
                                  color: Colors.white70, size: 18),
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
                              const Icon(Icons.keyboard_arrow_down,
                                  color: Colors.white70),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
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
                                      fontSize: 54,
                                      fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  BengaliUtils.weatherLabelBn(b.weatherCode),
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 18),
                                ),
                                Text(
                                  'অনুভূত হচ্ছে ${BengaliUtils.toBnNumber(b.feelsLike.round())}°C',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 15),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  BengaliUtils.formatBanglaDate(DateTime.now()),
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 13.5),
                                ),
                              ],
                            ),
                            Icon(
                              BengaliUtils.weatherIcon(b.weatherCode,
                                  isNight: !isDay),
                              size: 72,
                              color: Colors.amber.shade200,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2-Column Visual Weather Detail Cards
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [
                // 1. Wind Compass Card
                _GlassCard(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.air, color: Colors.white70, size: 16),
                          SizedBox(width: 6),
                          Text('বাতাস',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                      RepaintBoundary(
                        child: CustomPaint(
                          size: const Size(86, 86),
                          painter: _WindCompassPainter(
                            windDirectionDeg: b.windDirection,
                            speedText:
                                '${BengaliUtils.toBnNumber(b.windSpeed.round())}\nkm/h',
                          ),
                        ),
                      ),
                      Text(
                        'দিক: ${_windDirectionBn(b.windDirection)}',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 13),
                      ),
                    ],
                  ),
                ),

                // 2. Pressure Speedometer Card
                _GlassCard(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.speed, color: Colors.white70, size: 16),
                          SizedBox(width: 6),
                          Text('বায়ু চাপ',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                      RepaintBoundary(
                        child: CustomPaint(
                          size: const Size(110, 66),
                          painter: _PressureGaugePainter(
                            pressure: b.pressureMsl,
                          ),
                        ),
                      ),
                      Text(
                        '${BengaliUtils.toBnNumber(b.pressureMsl.round())} hPa',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                // 3. Rain Card
                _GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.water_drop,
                              color: Color(0xFFE0F7FA), size: 16),
                          SizedBox(width: 6),
                          Text('সম্ভাব্য বৃষ্টিপাত',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                      Text(
                        '${BengaliUtils.toBnNumber(b.daily.isNotEmpty ? b.daily.first.rainProbMax : 0)}%',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'আজকের সর্বোচ্চ সম্ভাবনা',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),

                // 4. UV Index Card
                _GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.wb_sunny_outlined,
                              color: Colors.amberAccent, size: 16),
                          SizedBox(width: 6),
                          Text('অতিবেগুনী রশ্মি',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                      Text(
                        BengaliUtils.toBnNumber(b.uvIndex.toStringAsFixed(1)),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold),
                      ),
                      Column(
                        children: [
                          LayoutBuilder(
                            builder: (ctx, constraints) {
                              final t = (b.uvIndex / 11.0).clamp(0.0, 1.0);
                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    height: 8,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      gradient: const LinearGradient(
                                        colors: [
                                          Colors.green,
                                          Colors.amber,
                                          Colors.red,
                                          Colors.purple,
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: (constraints.maxWidth - 12) * t,
                                    top: -2,
                                    child: Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: Colors.black54, width: 1.5),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 4),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('নিম্ন',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 11)),
                              Text('মধ্যম',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 11)),
                              Text('উচ্চ',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 11)),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 5. Humidity Card
                _GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.water, color: Colors.lightBlueAccent, size: 16),
                          SizedBox(width: 6),
                          Text('আর্দ্রতা',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                      Text(
                        '${BengaliUtils.toBnNumber(b.humidity)}%',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'বাতাসে জলীয় বাষ্প',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),

                // 6. Visibility Card
                _GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.visibility,
                              color: Colors.white70, size: 16),
                          SizedBox(width: 6),
                          Text('দৃষ্টিসীমা',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                      Text(
                        '${BengaliUtils.toBnNumber((b.visibilityMeters / 1000).toStringAsFixed(1))} কিমি.',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'বর্তমান দৃশ্যমানতা',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Upgraded Sun Path Card
            if (b.daily.isNotEmpty)
              _GlassCard(
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.wb_twilight,
                            color: Colors.amberAccent, size: 18),
                        SizedBox(width: 6),
                        Text('সূর্যোদয় ও সূর্যাস্ত (Sun Path)',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    RepaintBoundary(
                      child: CustomPaint(
                        size: const Size(double.infinity, 74),
                        painter: _SunPathPainter(
                          sunrise: b.daily.first.sunrise,
                          sunset: b.daily.first.sunset,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'সূর্যোদয়: ${BengaliUtils.formatTime12hBn(b.daily.first.sunrise)}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13.5),
                        ),
                        Text(
                          'সূর্যাস্ত: ${BengaliUtils.formatTime12hBn(b.daily.first.sunset)}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),

            // Animated AQI Radial Gauge Card
            if (b.aqi != null)
              _GlassCard(
                child: Column(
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
                    const SizedBox(height: 10),
                    RepaintBoundary(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: b.aqi!.usAqi.toDouble()),
                        duration: const Duration(milliseconds: 900),
                        builder: (_, val, __) => CustomPaint(
                          size: const Size(180, 96),
                          painter: _AqiGaugePainter(aqi: val),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      BengaliUtils.aqiAdviceBn(b.aqi!.usAqi),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'PM2.5: ${BengaliUtils.toBnNumber(b.aqi!.pm25.toStringAsFixed(1))} µg/m³  •  PM10: ${BengaliUtils.toBnNumber(b.aqi!.pm10.toStringAsFixed(1))} µg/m³',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),

            // Moon Tracker Card (চাঁদের অবস্থা)
            _GlassCard(
              child: Row(
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: const Size(64, 64),
                      painter: _MoonPhasePainter(
                        phase: moon.phase,
                        isWaxing: moon.isWaxing,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('চাঁদের অবস্থা',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16)),
                        const SizedBox(height: 4),
                        Text(
                          '${moon.phaseNameBn} (${BengaliUtils.toBnNumber(moon.illuminationPercent.round())}%)',
                          style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'চাঁদের বয়স: ${BengaliUtils.toBnNumber(moon.ageDays.toStringAsFixed(1))} দিন',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13.5),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'চন্দ্রোদয়: ${moon.moonrise != null ? BengaliUtils.formatTime12hBn(moon.moonrise!) : "আজ উঠবে না"} • চন্দ্রাস্ত: ${moon.moonset != null ? BengaliUtils.formatTime12hBn(moon.moonset!) : "আজ ডুববে না"}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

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
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15)),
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
                              color: Color(0xFFE0F7FA), fontSize: 11),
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
                                color: Color(0xFFE0F7FA), fontSize: 12)),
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
            if (_extremes != null) ...[
              const SizedBox(height: 16),
              const Text('আজকের দেশের সর্বোচ্চ ও সর্বনিম্ন আবহাওয়া (উপজেলা ভিত্তিক)',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15)),
              const SizedBox(height: 8),
              _GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🔥 দেশের সর্বোচ্চ তাপমাত্রা: ${_extremes!.hottest.map((e) => '${e.nameBn} (${BengaliUtils.toBnNumber(e.value.round())}°C)').join(', ')}',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '❄️ দেশের সর্বনিম্ন তাপমাত্রা: ${_extremes!.coolest.map((e) => '${e.nameBn} (${BengaliUtils.toBnNumber(e.value.round())}°C)').join(', ')}',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '🌧️ সর্বোচ্চ বৃষ্টির সম্ভাবনা: ${_extremes!.rainiest.map((e) => '${e.nameBn} (${BengaliUtils.toBnNumber(e.value.round())}%)').join(', ')}',
                      style: const TextStyle(
                          color: Color(0xFFE0F7FA), fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () async {
                          final uri = Uri.parse('https://met.baf.mil.bd/');
                          if (!await launchUrl(uri,
                              mode: LaunchMode.inAppBrowserView)) {
                            await launchUrl(uri,
                                mode: LaunchMode.externalApplication);
                          }
                        },
                        icon: const Icon(Icons.open_in_new,
                            color: Colors.amberAccent, size: 16),
                        label: const Text(
                          'BAF Met অফিশিয়াল সাইট দেখুন',
                          style: TextStyle(
                              color: Colors.amberAccent, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13)),
      ],
    );
  }
}

class _SkyPainter extends CustomPainter {
  final double progress;
  final int weatherCode;
  final bool isDay;

  _SkyPainter({
    required this.progress,
    required this.weatherCode,
    required this.isDay,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawRect(Offset.zero & size, bgPaint);

    if (!isDay) {
      final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.45);
      for (int i = 0; i < 14; i++) {
        final x = ((i * 73) % size.width.toInt()).toDouble();
        final y = ((i * 41) % size.height.toInt()).toDouble();
        final twinkle = 1.0 + 0.8 * sin(progress * 2 * pi + i);
        canvas.drawCircle(Offset(x, y), twinkle, starPaint);
      }
      return;
    }

    if (weatherCode >= 51) {
      final rainPaint = Paint()
        ..color = Colors.lightBlueAccent.withValues(alpha: 0.35)
        ..strokeWidth = 1.5;
      for (int i = 0; i < 16; i++) {
        final x = ((i * 53) % size.width.toInt()).toDouble();
        final y = ((progress * size.height + i * 29) % size.height);
        canvas.drawLine(Offset(x, y), Offset(x - 4, y + 10), rainPaint);
      }
    } else {
      final rayPaint = Paint()
        ..color = Colors.amber.withValues(alpha: 0.12)
        ..strokeWidth = 2;
      final center = Offset(size.width * 0.85, size.height * 0.25);
      for (int i = 0; i < 8; i++) {
        final a = progress * 2 * pi + i * pi / 4;
        canvas.drawLine(
          center + Offset(cos(a) * 26, sin(a) * 26),
          center + Offset(cos(a) * 44, sin(a) * 44),
          rayPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.weatherCode != weatherCode;
}

class _AqiGaugePainter extends CustomPainter {
  final double aqi;
  _AqiGaugePainter({required this.aqi});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 10);
    final radius = size.width * 0.42;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final segments = [
      Colors.green,
      Colors.amber,
      Colors.orange,
      Colors.red,
      Colors.purple,
    ];
    final sweep = pi / segments.length;
    for (int i = 0; i < segments.length; i++) {
      final p = Paint()
        ..color = segments[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, pi + i * sweep, sweep - 0.03, false, p);
    }

    final clamped = aqi.clamp(0, 500) / 500.0;
    final angle = pi + clamped * pi;
    final dotPos =
        center + Offset(cos(angle) * radius, sin(angle) * radius);
    canvas.drawCircle(dotPos, 7, Paint()..color = Colors.white);
    canvas.drawCircle(
        dotPos, 4, Paint()..color = BengaliUtils.aqiColor(aqi.round()));
  }

  @override
  bool shouldRepaint(covariant _AqiGaugePainter oldDelegate) =>
      oldDelegate.aqi != aqi;
}

class _WindCompassPainter extends CustomPainter {
  final int windDirectionDeg;
  final String speedText;
  _WindCompassPainter({required this.windDirectionDeg, required this.speedText});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    const labels = {'উঃ': -pi / 2, 'পূঃ': 0.0, 'দঃ': pi / 2, 'পঃ': pi};
    for (final entry in labels.entries) {
      final tp = TextPainter(
        text: TextSpan(
          text: entry.key,
          style: const TextStyle(
              color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = center +
          Offset(cos(entry.value) * (r + 9), sin(entry.value) * (r + 9)) -
          Offset(tp.width / 2, tp.height / 2);
      tp.paint(canvas, pos);
    }

    final rad = (windDirectionDeg - 90) * pi / 180;
    final tip = center + Offset(cos(rad) * (r - 2), sin(rad) * (r - 2));
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(tip, 3.5, Paint()..color = Colors.redAccent);

    final centerTp = TextPainter(
      text: TextSpan(
        text: speedText,
        style: const TextStyle(
            color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    centerTp.paint(
        canvas, center - Offset(centerTp.width / 2, centerTp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _WindCompassPainter oldDelegate) =>
      oldDelegate.windDirectionDeg != windDirectionDeg ||
      oldDelegate.speedText != speedText;
}

class _PressureGaugePainter extends CustomPainter {
  final double pressure;
  _PressureGaugePainter({required this.pressure});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 6);
    final r = size.width * 0.42;
    final rect = Rect.fromCircle(center: center, radius: r);

    canvas.drawArc(
      rect,
      pi,
      pi,
      false,
      Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );

    final t = ((pressure - 980) / 60).clamp(0.0, 1.0);
    canvas.drawArc(
      rect,
      pi,
      pi * t,
      false,
      Paint()
        ..color = Colors.lightBlueAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );

    final angle = pi + t * pi;
    final needleTip = center + Offset(cos(angle) * (r - 2), sin(angle) * (r - 2));
    canvas.drawLine(
      center,
      needleTip,
      Paint()
        ..color = Colors.amberAccent
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _PressureGaugePainter oldDelegate) =>
      oldDelegate.pressure != pressure;
}

class _SunPathPainter extends CustomPainter {
  final DateTime sunrise;
  final DateTime sunset;
  _SunPathPainter({required this.sunrise, required this.sunset});

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height - 10;
    final dashPaint = Paint()
      ..color = Colors.white38
      ..strokeWidth = 1.2;
    for (double x = 8; x < size.width - 8; x += 8) {
      canvas.drawLine(Offset(x, horizonY), Offset(x + 4, horizonY), dashPaint);
    }

    final rect = Rect.fromLTWH(16, 10, size.width - 32, (horizonY - 10) * 2);
    canvas.drawArc(
      rect,
      pi,
      pi,
      false,
      Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    final now = DateTime.now();
    final total = sunset.difference(sunrise).inMinutes;
    final elapsed = now.difference(sunrise).inMinutes;
    final t = total > 0 ? (elapsed / total).clamp(0.0, 1.0) : 0.5;

    canvas.drawArc(
      rect,
      pi,
      pi * t,
      false,
      Paint()
        ..color = Colors.amberAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    final angle = pi + t * pi;
    final cx = size.width / 2;
    final cy = horizonY;
    final rx = (size.width - 32) / 2;
    final ry = horizonY - 10;
    final sunPos = Offset(cx + cos(angle) * rx, cy + sin(angle) * ry);
    canvas.drawCircle(
        sunPos, 11, Paint()..color = Colors.amberAccent.withValues(alpha: 0.3));
    canvas.drawCircle(sunPos, 6, Paint()..color = Colors.amberAccent);
  }

  @override
  bool shouldRepaint(covariant _SunPathPainter oldDelegate) => false;
}

class _MoonPhasePainter extends CustomPainter {
  final double phase;
  final bool isWaxing;
  _MoonPhasePainter({required this.phase, required this.isWaxing});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;
    canvas.drawCircle(center, r, Paint()..color = Colors.black38);

    final litPaint = Paint()..color = Colors.amber.shade100;
    final path = Path()
      ..addOval(Rect.fromCircle(center: center, radius: r));
    final offset = (0.5 - phase).abs() * 2 * r * 1.6;
    final shadowCenter = Offset(
      center.dx + (isWaxing ? -offset : offset),
      center.dy,
    );
    final shadowPath = Path()
      ..addOval(Rect.fromCircle(center: shadowCenter, radius: r));
    final crescent = Path.combine(PathOperation.difference, path, shadowPath);
    canvas.drawPath(crescent, litPaint);
  }

  @override
  bool shouldRepaint(covariant _MoonPhasePainter oldDelegate) =>
      oldDelegate.phase != phase;
}
