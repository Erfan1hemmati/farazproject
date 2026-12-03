import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../models/models.dart';
import 'app_providers.dart';

class NotificationsState {
  const NotificationsState(
      {this.items = const [], this.loading = true, this.error});
  final List<AppNotification> items;
  final bool loading;
  final String? error;

  int get unread => items.where((n) => !n.read).length;

  NotificationsState copyWith({
    List<AppNotification>? items,
    bool? loading,
    String? error,
    bool clearError = false,
  }) =>
      NotificationsState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
      );
}

class NotificationsController extends AutoDisposeNotifier<NotificationsState> {
  @override
  NotificationsState build() {
    Future.microtask(refresh);
    return const NotificationsState();
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final items = await ref.read(catalogRepositoryProvider).notifications();
      state = NotificationsState(items: items, loading: false);
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e is ApiException ? e.message : 'دریافت اعلان‌ها ناموفق بود.',
      );
    }
  }

  Future<void> markRead(String id) async {
    final list = state.items
        .map((n) => n.id == id ? n.copyWith(read: true) : n)
        .toList();
    state = state.copyWith(items: list);
    try {
      await ref.read(catalogRepositoryProvider).markNotificationRead(id);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    state = state.copyWith(
        items: state.items.map((n) => n.copyWith(read: true)).toList());
    try {
      await ref.read(catalogRepositoryProvider).markAllNotificationsRead();
    } catch (_) {}
  }
}

final notificationsControllerProvider =
    NotifierProvider.autoDispose<NotificationsController, NotificationsState>(
        NotificationsController.new);
