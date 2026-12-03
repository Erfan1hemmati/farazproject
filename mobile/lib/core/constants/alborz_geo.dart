import 'package:latlong2/latlong.dart';

/// Geographic reference data for Alborz province.
///
/// The city map is clamped to [southWest]–[northEast] so users can only explore
/// within the province, and each city has a center used when switching cities.
class AlborzGeo {
  const AlborzGeo._();

  static const southWest = LatLng(35.40, 50.20);
  static const northEast = LatLng(36.42, 51.30);

  static const defaultCenter = LatLng(35.8400, 50.9915);

  static const double cityZoom = 13;

  static const cityCenters = <String, LatLng>{
    'کرج': LatLng(35.8400, 50.9915),
    'فردیس': LatLng(35.7247, 50.9826),
    'کمال‌شهر': LatLng(35.8667, 50.8833),
    'مهرشهر': LatLng(35.7833, 50.9333),
    'محمدشهر': LatLng(35.7497, 50.8832),
    'ماهدشت': LatLng(35.7167, 50.8000),
    'گرمدره': LatLng(35.7500, 51.0500),
    'گلسار': LatLng(35.8833, 50.8000),
    'اشتهارد': LatLng(35.7167, 50.3667),
    'نظرآباد': LatLng(35.9500, 50.6000),
    'هشتگرد': LatLng(35.9667, 50.6833),
    'شهر جدید مهستان': LatLng(35.9833, 50.7500),
    'چهارباغ': LatLng(35.8333, 50.8333),
    'طالقان': LatLng(36.1667, 50.7667),
    'آسارا': LatLng(36.0333, 51.2000),
    'تنکمان': LatLng(35.8833, 50.6333),
    'کوهسار': LatLng(36.0333, 50.6667),
  };

  static LatLng centerFor(String city) => cityCenters[city] ?? defaultCenter;

  static bool contains(LatLng point) =>
      point.latitude >= southWest.latitude &&
      point.latitude <= northEast.latitude &&
      point.longitude >= southWest.longitude &&
      point.longitude <= northEast.longitude;
}
