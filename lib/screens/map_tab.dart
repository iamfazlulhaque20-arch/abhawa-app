import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/location_model.dart';
import '../services/location_service.dart';
import '../services/weather_service.dart';
import '../utils/bengali_utils.dart';

class MapTab extends StatefulWidget {
  final LocationService locationService;
  final ValueChanged<UserLocation> onSelectLocation;

  const MapTab({
    super.key,
    required this.locationService,
    required this.onSelectLocation,
  });

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final MapController _mapController = MapController();
  double _currentZoom = 7.0;
  LatLngBounds? _visibleBounds;

  // RainViewer radar
  List<String> _radarPaths = [];
  int _radarIndex = 0;
  bool _radarPlaying = false;
  Timer? _radarTimer;

  // USGS Earthquakes
  List<Map<String, dynamic>> _earthquakes = [];

  // Batch District Temperatures (cached 15 mins)
  final Map<String, double> _districtTemps = {};
  DateTime? _lastTempFetch;

  static const Set<String> _divisionalNamesEn = {
    'Dhaka',
    'Chattogram',
    'Rajshahi',
    'Khulna',
    'Barishal',
    'Sylhet',
    'Rangpur',
    'Mymensingh',
  };

  @override
  void initState() {
    super.initState();
    _fetchRadar();
    _fetchEarthquakes();
    _fetchBatchDistrictTemps();
  }

  @override
  void dispose() {
    _radarTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchBatchDistrictTemps() async {
    if (_lastTempFetch != null &&
        DateTime.now().difference(_lastTempFetch!).inMinutes < 15 &&
        _districtTemps.isNotEmpty) {
      return;
    }
    final districts = widget.locationService.districts;
    if (districts.isEmpty) return;

    try {
      final lats = districts.map((d) => d.latitude.toStringAsFixed(2)).join(',');
      final lons =
          districts.map((d) => d.longitude.toStringAsFixed(2)).join(',');
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$lats&longitude=$lons&current=temperature_2m',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) {
          for (int i = 0; i < decoded.length && i < districts.length; i++) {
            final temp =
                (decoded[i]['current']?['temperature_2m'] as num?)?.toDouble();
            if (temp != null) {
              _districtTemps[districts[i].id] = temp;
            }
          }
          _lastTempFetch = DateTime.now();
          if (mounted) setState(() {});
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchRadar() async {
    try {
      final res = await http
          .get(Uri.parse('https://api.rainviewer.com/public/weather-maps.json'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final past = (data['radar']?['past'] as List?) ?? [];
        if (mounted && past.isNotEmpty) {
          setState(() {
            _radarPaths = past.map((e) => e['path'].toString()).toList();
            _radarIndex = _radarPaths.length - 1;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchEarthquakes() async {
    try {
      final start = DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 7))
          .toIso8601String();
      final uri = Uri.parse(
        'https://earthquake.usgs.gov/fdsnws/event/1/query'
        '?format=geojson&starttime=$start&minmagnitude=3.5'
        '&minlatitude=15&maxlatitude=28&minlongitude=80&maxlongitude=98',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final features = (data['features'] as List?) ?? [];
        if (mounted) {
          setState(() {
            _earthquakes = features.map((f) {
              final coords = f['geometry']['coordinates'] as List;
              final props = f['properties'] as Map<String, dynamic>;
              return {
                'lat': (coords[1] as num).toDouble(),
                'lon': (coords[0] as num).toDouble(),
                'mag': (props['mag'] as num).toDouble(),
                'place': (props['place'] ?? '').toString(),
                'time': DateTime.fromMillisecondsSinceEpoch(
                    (props['time'] as num).toInt()),
              };
            }).toList();
          });
        }
      }
    } catch (_) {}
  }

  void _toggleRadarPlay() {
    if (_radarPaths.isEmpty) return;
    setState(() => _radarPlaying = !_radarPlaying);
    _radarTimer?.cancel();
    if (_radarPlaying) {
      _radarTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
        if (!mounted) return;
        setState(() {
          _radarIndex = (_radarIndex + 1) % _radarPaths.length;
        });
      });
    }
  }

  void _openDistrictSheet(DistrictLocation d) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => FutureBuilder(
        future: WeatherService().fetchWeather(d.latitude, d.longitude),
        builder: (context, snap) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${d.nameBn} জেলা',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (snap.connectionState == ConnectionState.waiting)
                  const Center(
                      child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ))
                else if (snap.hasData) ...[
                  Row(
                    children: [
                      Icon(BengaliUtils.weatherIcon(snap.data!.weatherCode),
                          size: 36, color: Colors.blue),
                      const SizedBox(width: 12),
                      Text(
                        '${BengaliUtils.toBnNumber(snap.data!.currentTemp.round())}°C — ${BengaliUtils.weatherLabelBn(snap.data!.weatherCode)}',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'আর্দ্রতা: ${BengaliUtils.toBnNumber(snap.data!.humidity)}% • বাতাস: ${BengaliUtils.toBnNumber(snap.data!.windSpeed.round())} কি.মি./ঘ',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ] else
                  const Text('আবহাওয়ার তথ্য পাওয়া যায়নি'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    final loc = UserLocation(
                      nameBn: d.nameBn,
                      district: d.nameBn,
                      upazila: d.nameBn,
                      latitude: d.latitude,
                      longitude: d.longitude,
                      isGps: false,
                    );
                    await widget.locationService.saveLocation(loc);
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    widget.onSelectLocation(loc);
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text('এই লোকেশন সেট করুন'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<DistrictLocation> _getVisibleDistricts() {
    final districts = widget.locationService.districts;
    if (_currentZoom < 8.2) {
      return districts
          .where((d) => _divisionalNamesEn.contains(d.nameEn))
          .toList();
    }
    if (_visibleBounds == null) return districts;
    final inBounds = districts
        .where((d) => _visibleBounds!.contains(LatLng(d.latitude, d.longitude)))
        .toList();

    // Prevent overlap by enforcing minimum degree spacing at mid-zoom
    final minDeg = _currentZoom < 9.5 ? 0.25 : 0.08;
    final List<DistrictLocation> filtered = [];
    for (final d in inBounds) {
      final tooClose = filtered.any((kept) =>
          (kept.latitude - d.latitude).abs() < minDeg &&
          (kept.longitude - d.longitude).abs() < minDeg);
      if (!tooClose) filtered.add(d);
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final visibleDistricts = _getVisibleDistricts();

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(23.6850, 90.3563),
            initialZoom: 7.0,
            maxZoom: 18.0,
            onPositionChanged: (pos, _) {
              final zoomChanged = (pos.zoom - _currentZoom).abs() > 0.25;
              if (zoomChanged || pos.visibleBounds != _visibleBounds) {
                setState(() {
                  _currentZoom = pos.zoom;
                  _visibleBounds = pos.visibleBounds;
                });
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.abhawa.app',
              maxZoom: 18,
            ),
            if (_radarPaths.isNotEmpty)
              TileLayer(
                urlTemplate:
                    'https://tilecache.rainviewer.com${_radarPaths[_radarIndex]}/256/{z}/{x}/{y}/2/1_1.png',
                userAgentPackageName: 'com.abhawa.app',
                maxNativeZoom: 7,
                maxZoom: 18,
              ),
            MarkerLayer(
              markers: [
                ...visibleDistricts.map((d) {
                  final temp = _districtTemps[d.id];
                  final label = temp != null
                      ? '${d.nameBn} ${BengaliUtils.toBnNumber(temp.round())}°'
                      : d.nameBn;
                  return Marker(
                    point: LatLng(d.latitude, d.longitude),
                    width: 96,
                    height: 28,
                    child: GestureDetector(
                      onTap: () => _openDistrictSheet(d),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade900.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white, width: 1),
                          ),
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                ..._earthquakes.map((q) => Marker(
                      point: LatLng(q['lat'] as double, q['lon'] as double),
                      width: 40,
                      height: 40,
                      child: GestureDetector(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'ভূমিকম্প: মাত্রা ${BengaliUtils.toBnNumber((q['mag'] as double).toStringAsFixed(1))} • ${q['place']}',
                              ),
                            ),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.red.withValues(alpha: 0.85),
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Center(
                            child: Text(
                              (q['mag'] as double).toStringAsFixed(1),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    )),
              ],
            ),
          ],
        ),
        Positioned(
          bottom: 16,
          left: 12,
          child: _radarPaths.isNotEmpty
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('বৃষ্টিপাত (mm/hr)',
                          style: TextStyle(color: Colors.white, fontSize: 10)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _legendDot(Colors.lightBlueAccent, 'হালকা'),
                          const SizedBox(width: 6),
                          _legendDot(Colors.green, 'মাঝারি'),
                          const SizedBox(width: 6),
                          _legendDot(Colors.amber, 'ভারী'),
                          const SizedBox(width: 6),
                          _legendDot(Colors.red, 'অতি ভারী'),
                        ],
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.extended(
            heroTag: 'radar_btn',
            onPressed: _toggleRadarPlay,
            icon: Icon(_radarPlaying ? Icons.pause : Icons.play_arrow),
            label: Text(_radarPlaying ? 'রাডার থামান' : 'বৃষ্টি রাডার'),
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _currentZoom < 8.2
                  ? 'বিভাগীয় শহর (জুম করলে ৬৪ জেলা দেখাবে) • 🔴 ভূমিকম্প: ${BengaliUtils.toBnNumber(_earthquakes.length)}'
                  : 'দৃশ্যমান জেলাসমূহ • 🔴 ভূমিকম্প: ${BengaliUtils.toBnNumber(_earthquakes.length)}',
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ),
      ],
    );
  }

  Widget _legendDot(Color c, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 3),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }
}
