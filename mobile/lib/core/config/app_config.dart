import 'package:flutter/foundation.dart';

/// Central runtime configuration.
///
/// All values can be overridden at build time:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api/v1',
  );

  static const String wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'ws://localhost:8080/ws',
  );

  static const String sampleCityName =
      String.fromEnvironment('SAMPLE_CITY', defaultValue: 'تهران');

  static const String _sampleLatRaw =
      String.fromEnvironment('SAMPLE_LAT', defaultValue: '35.7000');
  static const String _sampleLngRaw =
      String.fromEnvironment('SAMPLE_LNG', defaultValue: '51.4000');

  static double get sampleLat => double.tryParse(_sampleLatRaw) ?? 35.7000;
  static double get sampleLng => double.tryParse(_sampleLngRaw) ?? 51.4000;

  static bool get isWeb => kIsWeb;

  static String get staticBaseUrl {
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null) return apiBaseUrl;
    return '${uri.scheme}://${uri.authority}';
  }

  /// Android emulators reach the host through 10.0.2.2. Pass
  /// `--dart-define=ANDROID_EMULATOR=true` when running on an emulator.
  /// Physical devices should use `adb reverse` with 127.0.0.1 or a LAN IP.
  static const bool androidEmulator = bool.fromEnvironment('ANDROID_EMULATOR');

  static String _hostRewrite(String url) {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        !androidEmulator) {
      return url;
    }
    return url
        .replaceFirst('localhost', '10.0.2.2')
        .replaceFirst('127.0.0.1', '10.0.2.2');
  }

  static String get effectiveApiBaseUrl => _hostRewrite(apiBaseUrl);

  static String get effectiveWsBaseUrl => _hostRewrite(wsBaseUrl);
}
