import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_model.dart';
import '../services/location_service.dart';

class LocationSwitcherSheet extends StatefulWidget {
  final LocationService locationService;
  final UserLocation currentLocation;
  final ValueChanged<UserLocation> onLocationSelected;

  const LocationSwitcherSheet({
    super.key,
    required this.locationService,
    required this.currentLocation,
    required this.onLocationSelected,
  });

  @override
  State<LocationSwitcherSheet> createState() => _LocationSwitcherSheetState();
}

class _LocationSwitcherSheetState extends State<LocationSwitcherSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  bool _gpsLoading = false;
  List<UserLocation> _nominatimResults = [];
  bool _nominatimLoading = false;
  List<UserLocation> _favorites = [];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('favorite_locations_v1');
    if (raw != null && mounted) {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      setState(() {
        _favorites = list.map((e) => UserLocation.fromJson(e)).toList();
      });
    }
  }

  Future<void> _toggleFavorite(UserLocation loc) async {
    final prefs = await SharedPreferences.getInstance();
    final exists = _favorites.any((f) => f.upazila == loc.upazila);
    if (exists) {
      _favorites.removeWhere((f) => f.upazila == loc.upazila);
    } else {
      if (_favorites.length >= 3) _favorites.removeAt(0);
      _favorites.add(loc);
    }
    await prefs.setString('favorite_locations_v1',
        jsonEncode(_favorites.map((e) => e.toJson()).toList()));
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _useGps() async {
    setState(() => _gpsLoading = true);
    try {
      final loc = await widget.locationService.detectGpsAndSave();
      if (!mounted) return;
      widget.onLocationSelected(loc);
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('জিপিএস পাওয়া যায়নি: $e')),
      );
    } finally {
      if (mounted) setState(() => _gpsLoading = false);
    }
  }

  Future<void> _searchNominatimFallback() async {
    if (_query.trim().length < 2) return;
    setState(() => _nominatimLoading = true);
    final res = await widget.locationService.searchNominatim(_query);
    if (mounted) {
      setState(() {
        _nominatimResults = res;
        _nominatimLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final matchedUpazilas = widget.locationService.upazilas.where((u) {
      if (q.isEmpty) return true;
      return u.nameBn.toLowerCase().contains(q) ||
          u.nameEn.toLowerCase().contains(q) ||
          u.districtBn.toLowerCase().contains(q) ||
          u.districtEn.toLowerCase().contains(q);
    }).take(40).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollCtrl) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'অবস্থান পরিবর্তন করুন',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              if (_favorites.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  children: _favorites
                      .map((f) => ActionChip(
                            avatar: const Icon(Icons.star,
                                size: 16, color: Colors.amber),
                            label: Text(f.upazila),
                            onPressed: () async {
                              await widget.locationService.saveLocation(f);
                              if (!context.mounted) return;
                              widget.onLocationSelected(f);
                              Navigator.pop(context);
                            },
                          ))
                      .toList(),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                onPressed: _gpsLoading ? null : _useGps,
                icon: _gpsLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                label: const Text('বর্তমান অবস্থান ব্যবহার করুন (Use GPS)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'জেলা বা উপজেলার নাম লিখুন (যেমন: সাভার, সিলেট)...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {
                              _query = '';
                              _nominatimResults = [];
                            });
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (val) => setState(() => _query = val),
              ),
              if (_query.trim().length >= 2) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed:
                        _nominatimLoading ? null : _searchNominatimFallback,
                    icon: const Icon(Icons.public, size: 18),
                    label: Text(_nominatimLoading
                        ? 'অনলাইনে খোঁজা হচ্ছে...'
                        : 'এলাকা/ইউনিয়ন অনলাইনে খুঁজুন'),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  children: [
                    if (_nominatimResults.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'অনলাইন ফলাফল (Nominatim)',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: Colors.teal),
                        ),
                      ),
                      ..._nominatimResults.map((loc) => ListTile(
                            leading: const Icon(Icons.place, color: Colors.teal),
                            title: Text(loc.nameBn),
                            subtitle: Text(loc.district),
                            onTap: () async {
                              await widget.locationService.saveLocation(loc);
                              if (!context.mounted) return;
                              widget.onLocationSelected(loc);
                              Navigator.pop(context);
                            },
                          )),
                      const Divider(),
                    ],
                    ...matchedUpazilas.map((u) {
                      final isFav =
                          _favorites.any((f) => f.upazila == u.nameBn);
                      final loc = UserLocation(
                        nameBn: u.nameBn,
                        district: u.districtBn,
                        upazila: u.nameBn,
                        latitude: u.latitude,
                        longitude: u.longitude,
                        isGps: false,
                      );
                      return ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(u.nameBn),
                        subtitle:
                            Text('${u.districtBn} জেলা • ${u.divisionBn} বিভাগ'),
                        trailing: IconButton(
                          icon: Icon(
                            isFav ? Icons.star : Icons.star_border,
                            color: isFav ? Colors.amber : Colors.grey,
                          ),
                          onPressed: () => _toggleFavorite(loc),
                        ),
                        onTap: () async {
                          await widget.locationService.saveLocation(loc);
                          if (!context.mounted) return;
                          widget.onLocationSelected(loc);
                          Navigator.pop(context);
                        },
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
