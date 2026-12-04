import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'driver_api.dart';
import 'driver_models.dart';

class DriverController extends ChangeNotifier {
  DriverController(this._prefs);

  static const _tokenKey = 'faraz_driver_token';
  static const _queueKey = 'faraz_driver_queue';

  final SharedPreferences _prefs;
  final DriverApi _api = DriverApi();
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  DriverProfile? _profile;
  bool _restoring = true;
  bool _authenticated = false;
  bool _busy = false;
  bool _trackingLocal = false;
  bool _flushing = false;
  String? _error;
  String? _info;
  DateTime? _lastSuccessAt;
  DateTime? _lastPositionAt;
  double? _accuracy;
  String _connection = 'offline';
  String? _serverStatus;
  bool _needsAppSettings = false;
  bool _needsLocationSettings = false;
  List<Map<String, dynamic>> _queue = [];
  StreamSubscription<Position>? _positionSub;
  Timer? _flushTimer;

  DriverProfile? get profile => _profile;
  bool get restoring => _restoring;
  bool get authenticated => _authenticated;
  bool get busy => _busy;
  bool get tracking => _trackingLocal;
  bool get hasPending => _queue.isNotEmpty;
  int get pendingCount => _queue.length;
  String? get error => _error;
  String? get info => _info;
  DateTime? get lastSuccessAt => _lastSuccessAt;
  DateTime? get lastPositionAt => _lastPositionAt;
  double? get accuracy => _accuracy;
  String get connection => _connection;
  String get serverStatus =>
      _serverStatus ?? (tracking ? 'waiting' : 'stopped');
  bool get needsAppSettings => _needsAppSettings;
  bool get needsLocationSettings => _needsLocationSettings;
  bool get serverTrackingActive => _profile?.tracking.active ?? false;

  Future<void> bootstrap() async {
    final token = await _readToken();
    if (token == null || token.isEmpty) {
      _restoring = false;
      notifyListeners();
      return;
    }
    _api.setToken(token);
    try {
      _profile = await _api.me();
      _authenticated = true;
      _loadQueue();
      if (_profile?.tracking.active == true) {
        final service = await Geolocator.isLocationServiceEnabled();
        final permission = await Geolocator.checkPermission();
        final allowed = permission == LocationPermission.whileInUse ||
            permission == LocationPermission.always;
        if (service && allowed) {
          _trackingLocal = true;
          _connection = 'waiting';
          _startStream();
          _startFlushTimer();
        } else {
          _info =
              'ردیابی روی سرور فعال است؛ برای ادامه ارسال، روی «شروع ارسال موقعیت» بزن.';
        }
      }
    } on DriverApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearSession();
      } else {
        _error = e.message;
      }
    } catch (_) {
      _error = 'ارتباط با سرور برقرار نشد.';
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  Future<bool> login(String code, String password) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    _notify();
    try {
      final result = await _api.login(code.trim(), password);
      _api.setToken(result.token);
      await _writeToken(result.token);
      _profile = result.profile;
      _authenticated = true;
      _loadQueue();
      _info = null;
      return true;
    } on DriverApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'ارتباط با سرور برقرار نشد.';
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> logout() async {
    _cancelStream();
    await _stopFlushTimer();
    _trackingLocal = false;
    try {
      if (_authenticated) await _api.stopTracking();
    } catch (_) {
      // Best effort; the local session is cleared regardless.
    }
    await _clearSession();
    _notify();
  }

  Future<bool> startTracking() async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    _info = null;
    _needsAppSettings = false;
    _needsLocationSettings = false;
    _notify();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _error =
            'سرویس موقعیت (GPS) دستگاه خاموش است. آن را روشن کن و دوباره تلاش کن.';
        _needsLocationSettings = true;
        return false;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _error =
            'دسترسی به موقعیت داده نشد. برای ارسال موقعیت اتوبوس، دسترسی را از تنظیمات فعال کن.';
        _needsAppSettings = permission == LocationPermission.deniedForever;
        return false;
      }
      await _api.startTracking();
      _profile = _profile?.copyWith(
        tracking: DriverTracking(
          active: true,
          startedAt: _profile?.tracking.startedAt ?? DateTime.now(),
          lastLocationAt: _profile?.tracking.lastLocationAt,
        ),
      );
      _trackingLocal = true;
      _connection = 'waiting';
      _startStream();
      _startFlushTimer();
      _info = 'ارسال موقعیت شروع شد. اپ می‌تواند در پس‌زمینه هم ادامه دهد.';
      return true;
    } on DriverApiException catch (e) {
      if (e.statusCode == 401) await _clearSession();
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'شروع ارسال موقعیت ممکن نشد.';
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> stopTracking() async {
    if (_busy) return;
    _busy = true;
    _notify();
    _cancelStream();
    await _stopFlushTimer();
    _trackingLocal = false;
    _queue = [];
    await _persistQueue();
    try {
      await _api.stopTracking();
      _profile =
          _profile?.copyWith(tracking: const DriverTracking(active: false));
      _info = 'ارسال موقعیت متوقف شد.';
      _error = null;
    } on DriverApiException catch (e) {
      if (e.statusCode == 401) await _clearSession();
      _error = e.message;
    } catch (_) {
      _error = 'توقف ارسال موقعیت با خطا مواجه شد.';
    } finally {
      _connection = 'offline';
      _busy = false;
      _notify();
    }
  }

  Future<void> refresh() async {
    try {
      _profile = await _api.me();
      _error = null;
      _notify();
    } on DriverApiException catch (e) {
      if (e.statusCode == 401) await _clearSession();
      _error = e.message;
      _notify();
    } catch (_) {
      _error = 'ارتباط با سرور برقرار نشد.';
      _notify();
    }
  }

  void clearMessages() {
    _error = null;
    _info = null;
    _notify();
  }

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  void _startStream() {
    if (_positionSub != null) return;
    final config = _profile?.config ?? const DriverConfig();
    final LocationSettings settings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: config.distanceFilterMeters,
        intervalDuration: Duration(seconds: config.intervalSeconds),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'فراز راننده',
          notificationText: 'ارسال موقعیت اتوبوس فعال است',
          notificationChannelName: 'ردیابی اتوبوس',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: config.distanceFilterMeters,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
        pauseLocationUpdatesAutomatically: false,
      );
    } else {
      settings = LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: config.distanceFilterMeters,
      );
    }
    _positionSub =
        Geolocator.getPositionStream(locationSettings: settings).listen(
      _onPosition,
      onError: (Object error) {
        _error =
            'دریافت موقعیت با خطا مواجه شد. وضعیت GPS و دسترسی را بررسی کن.';
        _connection = 'offline';
        notifyListeners();
      },
      cancelOnError: false,
    );
  }

  void _onPosition(Position position) {
    _lastPositionAt = position.timestamp.toLocal();
    _accuracy = position.accuracy;
    final payload = <String, dynamic>{
      'latitude': position.latitude,
      'longitude': position.longitude,
      'accuracy': position.accuracy,
      if (position.speed >= 0) 'speed': position.speed,
      if (position.heading >= 0) 'heading': position.heading,
      if (position.altitude != 0) 'altitude': position.altitude,
      'recorded_at': position.timestamp.toUtc().toIso8601String(),
    };
    _queue.add(payload);
    if (_queue.length > 200) _queue.removeRange(0, _queue.length - 200);
    unawaited(_persistQueue());
    unawaited(_flushQueue());
    notifyListeners();
  }

  Future<void> _flushQueue() async {
    if (_flushing || !_authenticated || _queue.isEmpty) return;
    _flushing = true;
    try {
      while (_queue.isNotEmpty) {
        final payload = _queue.first;
        try {
          final result = await _api.sendLocation(payload);
          _queue.removeAt(0);
          await _persistQueue();
          _lastSuccessAt = DateTime.now();
          final value = payload['accuracy'];
          _accuracy = value is num ? value.toDouble() : _accuracy;
          _connection = 'online';
          _serverStatus = result['status']?.toString();
          _error = null;
          notifyListeners();
          if (_queue.isNotEmpty) {
            await Future<void>.delayed(const Duration(milliseconds: 1200));
          }
        } on DriverApiException catch (e) {
          if (e.statusCode == 401) {
            await _clearSession();
            notifyListeners();
            break;
          }
          if (e.statusCode == 409) {
            _trackingLocal = false;
            _cancelStream();
            _profile = _profile?.copyWith(
                tracking: const DriverTracking(active: false));
            _connection = 'offline';
            _error = e.message;
            notifyListeners();
            break;
          }
          if (e.statusCode == 422 ||
              e.statusCode == 400 ||
              e.statusCode == 404) {
            _queue.removeAt(0);
            await _persistQueue();
            _error = e.message;
            notifyListeners();
            continue;
          }
          _connection = 'offline';
          _error = e.message;
          notifyListeners();
          break;
        } catch (_) {
          _connection = 'offline';
          notifyListeners();
          break;
        }
      }
    } finally {
      _flushing = false;
      notifyListeners();
    }
  }

  void _startFlushTimer() {
    _flushTimer?.cancel();
    _flushTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_authenticated && _queue.isNotEmpty) unawaited(_flushQueue());
    });
  }

  Future<void> _stopFlushTimer() async {
    _flushTimer?.cancel();
    _flushTimer = null;
  }

  void _cancelStream() {
    _positionSub?.cancel();
    _positionSub = null;
    _trackingLocal = false;
  }

  void _loadQueue() {
    final raw = _prefs.getString(_queueKey);
    if (raw == null || raw.isEmpty) {
      _queue = [];
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      _queue = (decoded as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      _queue = [];
    }
  }

  Future<void> _persistQueue() async {
    await _prefs.setString(_queueKey, jsonEncode(_queue));
  }

  Future<String?> _readToken() async {
    try {
      return await _secure.read(key: _tokenKey);
    } catch (_) {
      return _prefs.getString(_tokenKey);
    }
  }

  Future<void> _writeToken(String token) async {
    try {
      await _secure.write(key: _tokenKey, value: token);
    } catch (_) {
      await _prefs.setString(_tokenKey, token);
    }
  }

  Future<void> _deleteToken() async {
    try {
      await _secure.delete(key: _tokenKey);
    } catch (_) {
      // ignore
    }
    await _prefs.remove(_tokenKey);
  }

  Future<void> _clearSession() async {
    _cancelStream();
    await _stopFlushTimer();
    _api.setToken(null);
    await _deleteToken();
    _queue = [];
    await _persistQueue();
    _authenticated = false;
    _profile = null;
    _trackingLocal = false;
    _connection = 'offline';
    _lastSuccessAt = null;
    _lastPositionAt = null;
    _accuracy = null;
    _serverStatus = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _cancelStream();
    _flushTimer?.cancel();
    super.dispose();
  }
}
