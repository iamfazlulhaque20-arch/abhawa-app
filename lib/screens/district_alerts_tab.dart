import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/bengali_utils.dart';

class District5DayAlertScreen extends StatefulWidget {
  const District5DayAlertScreen({super.key});

  @override
  State<District5DayAlertScreen> createState() =>
      _District5DayAlertScreenState();
}

class _District5DayAlertScreenState extends State<District5DayAlertScreen> {
  static const _cacheKey = 'bd_64_5day_alerts_v1';
  static const _tsKey = 'bd_64_5day_alerts_ts_v1';

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _category = 'rain'; // rain, heat, cold, wind
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final lastTs = prefs.getInt(_tsKey) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - lastTs < 3600000) {
      final cached = prefs.getString(_cacheKey);
      if (cached != null) {
        setState(() {
          _items = (jsonDecode(cached) as List).cast<Map<String, dynamic>>();
          _loading = false;
        });
        return;
      }
    }

    try {
      final raw = await rootBundle.loadString('assets/data/bd_locations.json');
      final districts =
          (jsonDecode(raw)['districts'] as List).cast<Map<String, dynamic>>();
      final lats = districts
          .map((d) => (d['latitude'] as num).toStringAsFixed(2))
          .join(',');
      final lons = districts
          .map((d) => (d['longitude'] as num).toStringAsFixed(2))
          .join(',');

      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$lats&longitude=$lons'
        '&daily=temperature_2m_max,temperature_2m_min,precipitation_sum,wind_speed_10m_max'
        '&timezone=Asia%2FDhaka&forecast_days=5',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List;
        final List<Map<String, dynamic>> parsed = [];
        for (int i = 0; i < list.length && i < districts.length; i++) {
          final daily = list[i]['daily'] as Map<String, dynamic>?;
          if (daily == null) continue;
          final maxList =
              (daily['temperature_2m_max'] as List).cast<num>().toList();
          final minList =
              (daily['temperature_2m_min'] as List).cast<num>().toList();
          final rainList =
              (daily['precipitation_sum'] as List).cast<num>().toList();
          final windList =
              (daily['wind_speed_10m_max'] as List).cast<num>().toList();

          final maxT = maxList.reduce((a, b) => a > b ? a : b).toDouble();
          final minT = minList.reduce((a, b) => a < b ? a : b).toDouble();
          final totalRain =
              rainList.fold<double>(0.0, (s, v) => s + v.toDouble());
          final maxWind = windList.reduce((a, b) => a > b ? a : b).toDouble();

          parsed.add({
            'name_bn': districts[i]['name_bn'],
            'division_bn': districts[i]['division_bn'],
            'max_t': maxT,
            'min_t': minT,
            'avg_t': (maxT + minT) / 2,
            'rain_mm': totalRain,
            'max_wind': maxWind,
          });
        }
        await prefs.setString(_cacheKey, jsonEncode(parsed));
        await prefs.setInt(_tsKey, nowMs);
        if (mounted) {
          setState(() {
            _items = parsed;
            _loading = false;
          });
        }
        return;
      }
    } catch (_) {}

    final cached = prefs.getString(_cacheKey);
    if (cached != null && mounted) {
      setState(() {
        _items = (jsonDecode(cached) as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } else if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rainCount =
        _items.where((e) => (e['rain_mm'] as num) >= 20).length;
    final heatCount =
        _items.where((e) => (e['max_t'] as num) >= 36).length;
    final coldCount =
        _items.where((e) => (e['min_t'] as num) <= 10).length;
    final windCount =
        _items.where((e) => (e['max_wind'] as num) >= 35).length;

    final filtered = _items.where((e) {
      if (_query.isNotEmpty &&
          !e['name_bn'].toString().contains(_query.trim())) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (_category == 'rain') {
        return (b['rain_mm'] as num).compareTo(a['rain_mm'] as num);
      }
      if (_category == 'heat') {
        return (b['max_t'] as num).compareTo(a['max_t'] as num);
      }
      if (_category == 'cold') {
        return (a['min_t'] as num).compareTo(b['min_t'] as num);
      }
      return (b['max_wind'] as num).compareTo(a['max_wind'] as num);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('৫ দিনের ৬৪ জেলা আবহাওয়া সতর্কতা')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'জেলা খুঁজুন...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      _chip('rain', 'বৃষ্টিপাত ($rainCount)', Colors.blue),
                      const SizedBox(width: 8),
                      _chip('heat', 'তাপপ্রবাহ ($heatCount)', Colors.deepOrange),
                      const SizedBox(width: 8),
                      _chip('cold', 'শৈত্যপ্রবাহ ($coldCount)', Colors.cyan),
                      const SizedBox(width: 8),
                      _chip('wind', 'ঝড়হাওয়া ($windCount)', Colors.purple),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) {
                      final d = filtered[i];
                      return ListTile(
                        title: Text('${d['name_bn']} (${d['division_bn']})',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          'সর্বনিম্ন: ${BengaliUtils.toBnNumber((d['min_t'] as num).round())}° • গড়: ${BengaliUtils.toBnNumber((d['avg_t'] as num).round())}° • সর্বোচ্চ: ${BengaliUtils.toBnNumber((d['max_t'] as num).round())}°',
                        ),
                        trailing: Text(
                          _category == 'rain'
                              ? '${BengaliUtils.toBnNumber((d['rain_mm'] as num).toStringAsFixed(1))} মিমি'
                              : _category == 'wind'
                                  ? '${BengaliUtils.toBnNumber((d['max_wind'] as num).round())} কিমি/ঘ'
                                  : '${BengaliUtils.toBnNumber((_category == 'cold' ? d['min_t'] : d['max_t'] as num).round())}°C',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _chip(String key, String label, Color color) {
    final selected = _category == key;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: color.withValues(alpha: 0.25),
      onSelected: (_) => setState(() => _category = key),
    );
  }
}
