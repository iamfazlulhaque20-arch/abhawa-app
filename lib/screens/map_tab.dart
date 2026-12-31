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

class _MapTabState extends State<MapTab> {
  final MapController _mapController = MapController();
  double _currentZoom = 7.0;

  // RainViewer radar
  List<String> _radarPaths = [];
  int _radarIndex = 0;
  bool _radarPlaying = false;
  Timer? _radarTimer;

  // USGS Earthquakes
  List<Map<String, dynamic>> _earthquakes = [];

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
  }

  @override
  void dispose() {
    _radarTimer?.cancel();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final districts = widget.locationService.districts;
    final visibleDistricts = _currentZoom < 8.0
        ? districts
            .where((d) => _divisionalNamesEn.contains(d.nameEn))
            .toList()
        : districts;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(23.6850, 90.3563),
            initialZoom: 7.0,
            onPositionChanged: (pos, _) {
              if ((pos.zoom - _currentZoom).abs() > 0.3) {
                setState(() => _currentZoom = pos.zoom);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.abhawa.app',
            ),
            if (_radarPaths.isNotEmpty)
              TileLayer(
                urlTemplate:
                    'https://tilecache.rainviewer.com${_radarPaths[_radarIndex]}/256/{z}/{x}/{y}/2/1_1.png',
                userAgentPackageName: 'com.abhawa.app',
              ),
            MarkerLayer(
              markers: [
                ...visibleDistricts.map((d) => Marker(
                      point: LatLng(d.latitude, d.longitude),
                      width: 82,
                      height: 32,
                      child: GestureDetector(
                        onTap: () => _openDistrictSheet(d),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade800.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white, width: 1.2),
                          ),
                          child: Center(
                            child: Text(
                              d.nameBn,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    )),
                ..._earthquakes.map((q) => Marker(
                      point: LatLng(q['lat'] as double, q['lon'] as double),
                      width: 44,
                      height: 44,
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
          right: 16,
          child: Column(
            children: [
              FloatingActionButton.extended(
                heroTag: 'radar_btn',
                onPressed: _toggleRadarPlay,
                icon: Icon(_radarPlaying ? Icons.pause : Icons.play_arrow),
                label: Text(_radarPlaying ? 'রাডার থামান' : 'বৃষ্টি রাডার'),
              ),
            ],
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
              _currentZoom < 8.0
                  ? 'বিভাগীয় শহর (জুম করলে ৬৪ জেলা দেখাবে) • 🔴 ভূমিকম্প: ${BengaliUtils.toBnNumber(_earthquakes.length)}'
                  : '৬৪ জেলা দৃশ্যমান • 🔴 ভূমিকম্প: ${BengaliUtils.toBnNumber(_earthquakes.length)}',
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ),
      ],
    );
  }
}
