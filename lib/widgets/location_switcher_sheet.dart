import 'package:flutter/material.dart';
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
                    ...matchedUpazilas.map((u) => ListTile(
                          leading: const Icon(Icons.location_on_outlined),
                          title: Text(u.nameBn),
                          subtitle: Text('${u.districtBn} জেলা • ${u.divisionBn} বিভাগ'),
                          onTap: () async {
                            final loc = UserLocation(
                              nameBn: u.nameBn,
                              district: u.districtBn,
                              upazila: u.nameBn,
                              latitude: u.latitude,
                              longitude: u.longitude,
                              isGps: false,
                            );
                            await widget.locationService.saveLocation(loc);
                            if (!context.mounted) return;
                            widget.onLocationSelected(loc);
                            Navigator.pop(context);
                          },
                        )),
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
