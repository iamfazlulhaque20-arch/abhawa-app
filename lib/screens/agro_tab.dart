import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_model.dart';
import '../utils/bengali_utils.dart';

class AgroTab extends StatefulWidget {
  final UserLocation location;
  const AgroTab({super.key, required this.location});

  @override
  State<AgroTab> createState() => _AgroTabState();
}

class _AgroTabState extends State<AgroTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Map<String, dynamic>? _agroData;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AgroTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location.latitude != widget.location.latitude ||
        oldWidget.location.longitude != widget.location.longitude) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final key =
        'agro_cache_${widget.location.latitude.toStringAsFixed(2)}_${widget.location.longitude.toStringAsFixed(2)}';
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${widget.location.latitude}&longitude=${widget.location.longitude}'
        '&hourly=soil_temperature_0cm,soil_moisture_0_to_1cm'
        '&daily=precipitation_sum,temperature_2m_min'
        '&timezone=Asia%2FDhaka&forecast_days=7',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        await prefs.setString(key, res.body);
        if (mounted) {
          setState(() {
            _agroData = jsonDecode(res.body) as Map<String, dynamic>;
            _loading = false;
          });
        }
        return;
      }
    } catch (_) {}

    final cached = prefs.getString(key);
    if (cached != null && mounted) {
      setState(() {
        _agroData = jsonDecode(cached) as Map<String, dynamic>;
        _loading = false;
      });
    } else if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading && _agroData == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_agroData == null) {
      return Center(
        child: FilledButton(
            onPressed: _load, child: const Text('কৃষি তথ্য লোড করুন')),
      );
    }

    final hourly = _agroData!['hourly'] as Map<String, dynamic>;
    final daily = _agroData!['daily'] as Map<String, dynamic>;
    final soilTemp =
        (hourly['soil_temperature_0cm']?[0] as num?)?.toDouble() ?? 20.0;
    final soilMoist =
        ((hourly['soil_moisture_0_to_1cm']?[0] as num?)?.toDouble() ?? 0.25) *
            100;
    final rain7d = (daily['precipitation_sum'] as List)
        .cast<num>()
        .fold<double>(0.0, (s, v) => s + v.toDouble());
    final min7d = (daily['temperature_2m_min'] as List)
        .cast<num>()
        .reduce((a, b) => a < b ? a : b)
        .toDouble();

    final List<String> advices = [];
    if (rain7d >= 25) {
      advices.add(
          'আগামী ৭ দিনে ভালো বৃষ্টির সম্ভাবনা রয়েছে (${BengaliUtils.toBnNumber(rain7d.round())} মিমি)। জমিতে অতিরিক্ত পানি নিষ্কাশনের ব্যবস্থা রাখুন।');
    } else {
      advices.add(
          'আগামী ৭ দিনে বৃষ্টি কম (${BengaliUtils.toBnNumber(rain7d.round())} মিমি)। বোরো ধান ও সবজি ক্ষেতে নিয়মিত সেচ দিন।');
    }
    if (min7d <= 12) {
      advices.add(
          'শীত ও ঘন কুয়াশা থেকে বোরো ধানের বীজতলা বাঁচাতে রাতে পলিথিন দিয়ে ঢেকে রাখুন এবং সকালে পানি বদলে দিন।');
    }
    advices.add(
        'মাটির আর্দ্রতা ${BengaliUtils.toBnNumber(soilMoist.round())}% — ইউরিয়া ও পটাশ সার প্রয়োগের আগে মাটির আর্দ্রতা যাচাই করুন।');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.green.shade800,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🌾 কৃষি আবহাওয়া — ${widget.location.upazila}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _stat('মাটির তাপমাত্রা',
                          '${BengaliUtils.toBnNumber(soilTemp.toStringAsFixed(1))}°C'),
                      _stat('মাটির আর্দ্রতা',
                          '${BengaliUtils.toBnNumber(soilMoist.round())}%'),
                      _stat('৭ দিনের বৃষ্টি',
                          '${BengaliUtils.toBnNumber(rain7d.round())} মিমি'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('বাংলা কৃষি পরামর্শ',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...advices.map((a) => Card(
                child: ListTile(
                  leading: const Icon(Icons.eco, color: Colors.green),
                  title: Text(a, style: const TextStyle(fontSize: 14)),
                ),
              )),
        ],
      ),
    );
  }

  Widget _stat(String label, String val) {
    return Column(
      children: [
        Text(val,
            style: const TextStyle(
                color: Colors.amberAccent,
                fontSize: 20,
                fontWeight: FontWeight.bold)),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }
}
