import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';

/// Resilient WebSocket client for the NestJS realtime gateway.
class RealtimeService {
  RealtimeService({this.onEvent});

  final void Function(Map<String, dynamic> event)? onEvent;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnect;
  Timer? _ping;
  String? _token;
  bool _disposed = false;
  bool _connecting = false;

  bool get isConnected => _channel != null;

  void connect(String token) {
    if (_disposed) return;
    if (_token == token && _channel != null) return;
    _token = token;
    _open();
  }

  void _open() {
    if (_disposed || _connecting) return;
    final token = _token;
    if (token == null || token.isEmpty) return;
    _connecting = true;
    _cleanupSocket();
    try {
      final base = Uri.parse(AppConfig.effectiveWsBaseUrl);
      final uri = base
          .replace(queryParameters: {...base.queryParameters, 'token': token});
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;
      _subscription = channel.stream.listen(
        (data) {
          try {
            final decoded = jsonDecode(data.toString());
            if (decoded is Map) {
              onEvent?.call(Map<String, dynamic>.from(decoded));
            }
          } catch (e) {
            debugPrint('realtime message parse error: $e');
          }
        },
        onDone: _scheduleReconnect,
        onError: (Object error) {
          debugPrint('realtime error: $error');
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
      _ping?.cancel();
      _ping = Timer.periodic(const Duration(seconds: 30), (_) {
        try {
          _channel?.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {}
      });
    } catch (e) {
      debugPrint('realtime connect failed: $e');
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  void _scheduleReconnect() {
    _cleanupSocket();
    if (_disposed || _token == null) return;
    _reconnect?.cancel();
    _reconnect = Timer(const Duration(seconds: 6), _open);
  }

  void _cleanupSocket() {
    _ping?.cancel();
    _subscription?.cancel();
    _subscription = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  void disconnect() {
    _token = null;
    _reconnect?.cancel();
    _cleanupSocket();
  }

  void dispose() {
    _disposed = true;
    disconnect();
  }
}
