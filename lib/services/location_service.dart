import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/location_model.dart';

class LocationService {
  static const String _savedLocationKey = 'saved_user_location_v1';

  List<DistrictLocation> _districts = [];
  List<UpazilaLocation> _upazilas = [];
  bool _loaded = false;

  List<DistrictLocation> get districts => _districts;
  List<UpazilaLocation> get upazilas => _upazilas;

  Future<void> loadBdLocations() async {
    if (_loaded) return;
    final raw = await rootBundle.loadString('assets/data/bd_locations.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    _districts = (data['districts'] as List)
        .map((e) => DistrictLocation.fromJson(e as Map<String, dynamic>))
        .toList();
    _upazilas = (data['upazilas'] as List)
        .map((e) => UpazilaLocation.fromJson(e as Map<String, dynamic>))
        .toList();
    _loaded = true;
  }

  Future<UserLocation?> getSavedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedLocationKey);
    if (raw == null) return null;
    try {
      return UserLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLocation(UserLocation loc) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedLocationKey, jsonEncode(loc.toJson()));
  }

  /// On app launch: load saved location immediately if it exists.
  /// Only auto-request GPS on very first launch; fallback to Dhaka if denied.
  Future<UserLocation> initLocationOnLaunch() async {
    await loadBdLocations();
    final saved = await getSavedLocation();
    if (saved != null) return saved;

    try {
      final gpsLoc = await detectGpsAndSave();
      return gpsLoc;
    } catch (_) {
      const dhaka = UserLocation(
        nameBn: AppConfig.defaultNameBn,
        district: AppConfig.defaultDistrict,
        upazila: AppConfig.defaultUpazila,
        latitude: AppConfig.defaultLat,
        longitude: AppConfig.defaultLon,
        isGps: false,
      );
      await saveLocation(dhaka);
      return dhaka;
    }
  }

  Future<UserLocation> detectGpsAndSave() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('লোকেশন সার্ভিস বন্ধ রয়েছে');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('লোকেশন অনুমতি দেওয়া হয়নি');
      }
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception('লোকেশন অনুমতি স্থায়ীভাবে বন্ধ');
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 12),
      ),
    );

    final reverse = await reverseGeocodeNominatim(pos.latitude, pos.longitude);
    final loc = UserLocation(
      nameBn: reverse['upazila'] ?? reverse['district'] ?? 'বর্তমান অবস্থান',
      district: reverse['district'] ?? 'ঢাকা',
      upazila: reverse['upazila'] ?? reverse['district'] ?? 'সদর',
      latitude: pos.latitude,
      longitude: pos.longitude,
      isGps: true,
    );
    await saveLocation(loc);
    return loc;
  }

  Future<Map<String, String>> reverseGeocodeNominatim(
      double lat, double lon) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lon&accept-language=bn',
      );
      final res = await http.get(uri, headers: {
        'User-Agent': 'AbhawaBangladeshApp/1.0',
      }).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = (data['address'] as Map<String, dynamic>?) ?? {};
        final upazila = (addr['county'] ??
                addr['suburb'] ??
                addr['town'] ??
                addr['village'] ??
                addr['city_district'] ??
                '')
            .toString();
        final district = (addr['state_district'] ??
                addr['city'] ??
                addr['state'] ??
                'বাংলাদেশ')
            .toString()
            .replaceAll(' জেলা', '');
        return {
          'upazila': upazila.isNotEmpty ? upazila : district,
          'district': district,
        };
      }
    } catch (_) {}
    return {'upazila': 'বর্তমান অবস্থান', 'district': 'বাংলাদেশ'};
  }

  Future<List<UserLocation>> searchNominatim(String query) async {
    if (query.trim().length < 2) return [];
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&countrycodes=bd&format=json&accept-language=bn&limit=8',
      );
      final res = await http.get(uri, headers: {
        'User-Agent': 'AbhawaBangladeshApp/1.0',
      }).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List;
        return list.map((item) {
          final m = item as Map<String, dynamic>;
          final display = (m['display_name'] ?? '').toString();
          final parts = display.split(',').map((e) => e.trim()).toList();
          final name = parts.isNotEmpty ? parts.first : query;
          final district = parts.length > 1 ? parts[1] : name;
          return UserLocation(
            nameBn: name,
            district: district,
            upazila: name,
            latitude: double.tryParse(m['lat'].toString()) ?? 23.8103,
            longitude: double.tryParse(m['lon'].toString()) ?? 90.4125,
            isGps: false,
          );
        }).toList();
      }
    } catch (_) {}
    return [];
  }
}
