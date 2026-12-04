class DriverBus {
  const DriverBus({
    required this.id,
    required this.licensePlate,
    this.color = '',
    this.model = '',
    this.vehicleIdentifier = '',
  });

  final String id;
  final String licensePlate;
  final String color;
  final String model;
  final String vehicleIdentifier;

  factory DriverBus.fromJson(Map<String, dynamic> json) => DriverBus(
        id: json['id']?.toString() ?? '',
        licensePlate: json['license_plate']?.toString() ?? '',
        color: json['color']?.toString() ?? '',
        model: json['model']?.toString() ?? '',
        vehicleIdentifier: json['vehicle_identifier']?.toString() ?? '',
      );
}

class DriverStop {
  const DriverStop({required this.name, required this.lat, required this.lng});
  final String name;
  final double lat;
  final double lng;

  factory DriverStop.fromJson(Map<String, dynamic> json) => DriverStop(
        name: json['name']?.toString() ?? 'ایستگاه',
        lat: double.tryParse(json['lat']?.toString() ?? '') ?? 0,
        lng: double.tryParse(json['lng']?.toString() ?? '') ?? 0,
      );
}

class DriverRoute {
  const DriverRoute({
    required this.id,
    required this.name,
    required this.number,
    this.geometry = const [],
    this.stops = const [],
  });

  final String id;
  final String name;
  final String number;
  final List<List<double>> geometry;
  final List<DriverStop> stops;

  factory DriverRoute.fromJson(Map<String, dynamic> json) => DriverRoute(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        number: json['number']?.toString() ?? '',
        geometry: (json['geometry'] as List? ?? const [])
            .whereType<List>()
            .map((point) =>
                point.map((v) => double.tryParse('$v') ?? 0).toList())
            .where((point) => point.length >= 2)
            .toList(),
        stops: (json['stops'] as List? ?? const [])
            .whereType<Map>()
            .map((stop) => DriverStop.fromJson(Map<String, dynamic>.from(stop)))
            .toList(),
      );
}

class DriverTracking {
  const DriverTracking(
      {this.active = false, this.startedAt, this.lastLocationAt});
  final bool active;
  final DateTime? startedAt;
  final DateTime? lastLocationAt;

  factory DriverTracking.fromJson(Map<String, dynamic> json) => DriverTracking(
        active: json['active'] == true,
        startedAt: _date(json['started_at']),
        lastLocationAt: _date(json['last_location_at']),
      );
}

class DriverConfig {
  const DriverConfig({
    this.intervalSeconds = 5,
    this.distanceFilterMeters = 10,
    this.staleSeconds = 900,
  });

  final int intervalSeconds;
  final int distanceFilterMeters;
  final int staleSeconds;

  factory DriverConfig.fromJson(Map<String, dynamic> json) => DriverConfig(
        intervalSeconds: _int(json['interval_seconds'], 5),
        distanceFilterMeters: _int(json['distance_filter_meters'], 10),
        staleSeconds: _int(json['stale_seconds'], 900),
      );
}

class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.fullName,
    required this.driverCode,
    this.bus,
    this.route,
    this.tracking = const DriverTracking(),
    this.config = const DriverConfig(),
  });

  final String id;
  final String fullName;
  final String driverCode;
  final DriverBus? bus;
  final DriverRoute? route;
  final DriverTracking tracking;
  final DriverConfig config;

  DriverProfile copyWith({DriverTracking? tracking}) => DriverProfile(
        id: id,
        fullName: fullName,
        driverCode: driverCode,
        bus: bus,
        route: route,
        tracking: tracking ?? this.tracking,
        config: config,
      );

  factory DriverProfile.fromJson(Map<String, dynamic> json) => DriverProfile(
        id: json['id']?.toString() ?? '',
        fullName: json['full_name']?.toString() ?? '',
        driverCode: json['driver_code']?.toString() ?? '',
        bus: json['bus'] is Map
            ? DriverBus.fromJson(Map<String, dynamic>.from(json['bus'] as Map))
            : null,
        route: json['route'] is Map
            ? DriverRoute.fromJson(
                Map<String, dynamic>.from(json['route'] as Map))
            : null,
        tracking: json['tracking'] is Map
            ? DriverTracking.fromJson(
                Map<String, dynamic>.from(json['tracking'] as Map))
            : const DriverTracking(),
        config: json['config'] is Map
            ? DriverConfig.fromJson(
                Map<String, dynamic>.from(json['config'] as Map))
            : const DriverConfig(),
      );
}

DateTime? _date(Object? value) {
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value)?.toLocal();
  }
  return null;
}

int _int(Object? value, int fallback) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}
