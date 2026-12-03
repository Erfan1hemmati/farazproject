import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../models/models.dart';
import 'app_providers.dart';

class IdeasState {
  const IdeasState({
    this.items = const [],
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.page = 1,
    this.hasMore = false,
    this.search = '',
    this.category = 'همه',
    this.sort = 'newest',
    this.mine = false,
  });

  final List<IdeaModel> items;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final int page;
  final bool hasMore;
  final String search;
  final String category;
  final String sort;
  final bool mine;

  IdeasState copyWith({
    List<IdeaModel>? items,
    bool? loading,
    bool? loadingMore,
    String? error,
    bool clearError = false,
    int? page,
    bool? hasMore,
    String? search,
    String? category,
    String? sort,
    bool? mine,
  }) =>
      IdeasState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        error: clearError ? null : (error ?? this.error),
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        search: search ?? this.search,
        category: category ?? this.category,
        sort: sort ?? this.sort,
        mine: mine ?? this.mine,
      );
}

class IdeasController extends AutoDisposeNotifier<IdeasState> {
  Timer? _debounce;

  @override
  IdeasState build() {
    ref.onDispose(() => _debounce?.cancel());
    Future.microtask(refresh);
    return const IdeasState();
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final page = await ref.read(catalogRepositoryProvider).ideas(
            page: 1,
            search: state.search,
            category: state.category,
            sort: state.sort,
            mine: state.mine,
          );
      state = state.copyWith(
        items: page.items,
        loading: false,
        page: 1,
        hasMore: page.hasMore,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e is ApiException ? e.message : 'دریافت ایده‌ها ناموفق بود.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || !state.hasMore) return;
    state = state.copyWith(loadingMore: true);
    try {
      final next = await ref.read(catalogRepositoryProvider).ideas(
            page: state.page + 1,
            search: state.search,
            category: state.category,
            sort: state.sort,
            mine: state.mine,
          );
      state = state.copyWith(
        items: [...state.items, ...next.items],
        page: next.page,
        hasMore: next.hasMore,
        loadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(loadingMore: false);
    }
  }

  void search(String value) {
    state = state.copyWith(search: value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), refresh);
  }

  void setCategory(String value) {
    state = state.copyWith(category: value);
    refresh();
  }

  void setSort(String value) {
    state = state.copyWith(sort: value);
    refresh();
  }

  Future<void> toggleLike(String id) async {
    final i = state.items.indexWhere((e) => e.id == id);
    if (i == -1) return;
    final item = state.items[i];
    final list = [...state.items];
    list[i] = _copy(item,
        liked: !item.liked, likeCount: item.likeCount + (item.liked ? -1 : 1));
    state = state.copyWith(items: list);
    try {
      final liked =
          await ref.read(catalogRepositoryProvider).toggleIdeaLike(id);
      final j = state.items.indexWhere((e) => e.id == id);
      if (j != -1) {
        final l = [...state.items];
        l[j] = _copy(state.items[j], liked: liked);
        state = state.copyWith(items: l);
      }
    } catch (_) {
      final j = state.items.indexWhere((e) => e.id == id);
      if (j != -1) {
        final l = [...state.items];
        l[j] =
            _copy(state.items[j], liked: item.liked, likeCount: item.likeCount);
        state = state.copyWith(items: l);
      }
    }
  }

  IdeaModel _copy(IdeaModel i, {bool? liked, int? likeCount}) => IdeaModel(
        id: i.id,
        title: i.title,
        category: i.category,
        summary: i.summary,
        description: i.description,
        problem: i.problem,
        solution: i.solution,
        impact: i.impact,
        resources: i.resources,
        city: i.city,
        coverImageUrl: i.coverImageUrl,
        author: i.author,
        likeCount: likeCount ?? i.likeCount,
        commentCount: i.commentCount,
        liked: liked ?? i.liked,
        saved: i.saved,
        collaborationStatus: i.collaborationStatus,
        collaborationOpen: i.collaborationOpen,
        createdAt: i.createdAt,
        comments: i.comments,
      );
}

final ideasControllerProvider =
    NotifierProvider.autoDispose<IdeasController, IdeasState>(
        IdeasController.new);

final ideaDetailProvider =
    FutureProvider.autoDispose.family<IdeaModel, String>((ref, id) {
  return ref.watch(catalogRepositoryProvider).idea(id);
});

final myIdeasProvider =
    FutureProvider.autoDispose<List<IdeaModel>>((ref) async {
  final page = await ref
      .watch(catalogRepositoryProvider)
      .ideas(mine: true, pageSize: 50);
  return page.items;
});
