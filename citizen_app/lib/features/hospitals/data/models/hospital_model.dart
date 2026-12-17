
class HospitalModel {
  final String id;
  final String name;
  final String address;
  final String phone;
  final String type;
  final double latitude;
  final double longitude;
  final double? distanceKm;
  final bool hasEmergency;
  final String? website;
  final String? openingHours;
  final String? mapUrl;
  final String? directionsUrl;
  final String source;

  const HospitalModel({
    required this.id,
    required this.name,
    this.address = 'Address not available',
    this.phone = '',
    this.type = 'Healthcare facility',
    required this.latitude,
    required this.longitude,
    this.distanceKm,
    this.hasEmergency = false,
    this.website,
    this.openingHours,
    this.mapUrl,
    this.directionsUrl,
    this.source = 'OpenStreetMap',
  });

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  factory HospitalModel.fromJson(Map<String, dynamic> json) {
    final latitude = _toDouble(json['latitude']) ?? 0;
    final longitude = _toDouble(json['longitude']) ?? 0;

    return HospitalModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Unnamed Healthcare Facility').toString(),
      address: (json['address'] ?? 'Address not available').toString(),
      phone: (json['phone'] ?? '').toString(),
      type: (json['type'] ?? 'Healthcare facility').toString(),
      latitude: latitude,
      longitude: longitude,
      distanceKm: _toDouble(json['distanceKm']),
      hasEmergency: json['emergency'] == true,
      website: json['website']?.toString(),
      openingHours: json['openingHours']?.toString(),
      mapUrl: json['mapUrl']?.toString(),
      directionsUrl: json['directionsUrl']?.toString(),
      source: (json['source'] ?? 'OpenStreetMap').toString(),
    );
  }
}
