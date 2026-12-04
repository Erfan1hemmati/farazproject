import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/realtime_service.dart';
import '../../core/storage/local_store.dart';
import 'app_providers.dart';
import 'bus_providers.dart';
import 'home_providers.dart';
import 'notifications_providers.dart';

/// Keeps a WebSocket connection alive while the user is authenticated and
/// refreshes notification-related providers when an event arrives.
final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final tokens = ref.watch(tokenStoreProvider);
  final service = RealtimeService(
    onEvent: (event) {
      if (event['type'] == 'bus_location') {
        ref.invalidate(busLiveProvider);
      }
      if (event['type'] == 'notification' || event['type'] == 'report_status') {
        ref.invalidate(unreadCountProvider);
        ref.invalidate(notificationsControllerProvider);
        ref.invalidate(homeFeedProvider);
      }
    },
  );

  void sync(AuthState state) {
    final TokenStore store = tokens;
    if (state.isAuthenticated && (store.accessToken?.isNotEmpty ?? false)) {
      service.connect(store.accessToken!);
    } else {
      service.disconnect();
    }
  }

  ref.read(apiClientProvider).onTokensUpdated =
      (access, _) => service.connect(access);
  ref.listen<AuthState>(authControllerProvider, (_, next) => sync(next));
  sync(ref.read(authControllerProvider));
  ref.onDispose(service.dispose);
  return service;
});
