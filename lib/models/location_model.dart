class UserLocation {
  final String nameBn;
  final String district;
  final String upazila;
  final double latitude;
  final double longitude;
  final bool isGps;

  const UserLocation({
    required this.nameBn,
    required this.district,
    required this.upazila,
    required this.latitude,
    required this.longitude,
    this.isGps = false,
  });

  Map<String, dynamic> toJson() => {
        'name_bn': nameBn,
        'district': district,
        'upazila': upazila,
        'latitude': latitude,
        'longitude': longitude,
        'is_gps': isGps,
      };

  factory UserLocation.fromJson(Map<String, dynamic> json) => UserLocation(
        nameBn: json['name_bn'] ?? 'ঢাকা',
        district: json['district'] ?? 'ঢাকা',
        upazila: json['upazila'] ?? 'ঢাকা সদর',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 23.8103,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 90.4125,
        isGps: json['is_gps'] ?? false,
      );
}

class DistrictLocation {
  final String id;
  final String divisionId;
  final String divisionBn;
  final String nameEn;
  final String nameBn;
  final double latitude;
  final double longitude;

  const DistrictLocation({
    required this.id,
    required this.divisionId,
    required this.divisionBn,
    required this.nameEn,
    required this.nameBn,
    required this.latitude,
    required this.longitude,
  });

  factory DistrictLocation.fromJson(Map<String, dynamic> json) =>
      DistrictLocation(
        id: json['id'].toString(),
        divisionId: json['division_id'].toString(),
        divisionBn: json['division_bn'] ?? '',
        nameEn: json['name_en'] ?? '',
        nameBn: json['name_bn'] ?? '',
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
      );
}

class UpazilaLocation {
  final String id;
  final String districtId;
  final String districtEn;
  final String districtBn;
  final String divisionBn;
  final String nameEn;
  final String nameBn;
  final double latitude;
  final double longitude;

  const UpazilaLocation({
    required this.id,
    required this.districtId,
    required this.districtEn,
    required this.districtBn,
    required this.divisionBn,
    required this.nameEn,
    required this.nameBn,
    required this.latitude,
    required this.longitude,
  });

  factory UpazilaLocation.fromJson(Map<String, dynamic> json) => UpazilaLocation(
        id: json['id'].toString(),
        districtId: json['district_id'].toString(),
        districtEn: json['district_en'] ?? '',
        districtBn: json['district_bn'] ?? '',
        divisionBn: json['division_bn'] ?? '',
        nameEn: json['name_en'] ?? '',
        nameBn: json['name_bn'] ?? '',
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
      );
}
