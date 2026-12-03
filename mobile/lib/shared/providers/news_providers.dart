import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../models/models.dart';
import 'app_providers.dart';

class NewsState {
  const NewsState({
    this.items = const [],
    this.loading = true,
    this.error,
    this.category = 'همه',
    this.search = '',
    this.page = 1,
    this.hasMore = false,
    this.total = 0,
  });
  final List<NewsModel> items;
  final bool loading;
  final String? error;
  final String category;
  final String search;
  final int page;
  final bool hasMore;
  final int total;

  NewsState copyWith({
    List<NewsModel>? items,
    bool? loading,
    String? error,
    bool clearError = false,
    String? category,
    String? search,
    int? page,
    bool? hasMore,
    int? total,
  }) =>
      NewsState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        category: category ?? this.category,
        search: search ?? this.search,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        total: total ?? this.total,
      );
}

class NewsController extends AutoDisposeNotifier<NewsState> {
  Timer? _debounce;

  @override
  NewsState build() {
    ref.onDispose(() => _debounce?.cancel());
    Future.microtask(refresh);
    return const NewsState();
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final page = await ref.read(catalogRepositoryProvider).news(
            page: 1,
            category: state.category,
            search: state.search,
          );
      state = state.copyWith(
        items: page.items,
        loading: false,
        page: 1,
        hasMore: page.hasMore,
        total: page.total,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e is ApiException ? e.message : 'دریافت اخبار ناموفق بود.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    try {
      final next = await ref.read(catalogRepositoryProvider).news(
            page: state.page + 1,
            category: state.category,
            search: state.search,
          );
      state = state.copyWith(
        items: [...state.items, ...next.items],
        page: next.page,
        hasMore: next.hasMore,
        total: next.total,
      );
    } catch (_) {}
  }

  void setCategory(String value) {
    state = state.copyWith(category: value);
    refresh();
  }

  void search(String value) {
    state = state.copyWith(search: value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), refresh);
  }
}

final newsControllerProvider =
    NotifierProvider.autoDispose<NewsController, NewsState>(NewsController.new);

final newsDetailProvider =
    FutureProvider.autoDispose.family<NewsModel, String>((ref, id) {
  return ref.watch(catalogRepositoryProvider).newsItem(id);
});
