import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../models/models.dart';
import 'app_providers.dart';

class CoursesState {
  const CoursesState({
    this.items = const [],
    this.loading = true,
    this.error,
    this.category = 'همه',
    this.search = '',
    this.page = 1,
    this.hasMore = false,
  });
  final List<CourseModel> items;
  final bool loading;
  final String? error;
  final String category;
  final String search;
  final int page;
  final bool hasMore;

  CoursesState copyWith({
    List<CourseModel>? items,
    bool? loading,
    String? error,
    bool clearError = false,
    String? category,
    String? search,
    int? page,
    bool? hasMore,
  }) =>
      CoursesState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        category: category ?? this.category,
        search: search ?? this.search,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
      );
}

class CoursesController extends AutoDisposeNotifier<CoursesState> {
  Timer? _debounce;

  @override
  CoursesState build() {
    ref.onDispose(() => _debounce?.cancel());
    Future.microtask(refresh);
    return const CoursesState();
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final page = await ref.read(catalogRepositoryProvider).courses(
            page: 1,
            search: state.search,
            category: state.category,
          );
      state = state.copyWith(
          items: page.items,
          loading: false,
          page: 1,
          hasMore: page.hasMore,
          clearError: true);
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e is ApiException ? e.message : 'دریافت دوره‌ها ناموفق بود.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    try {
      final next = await ref.read(catalogRepositoryProvider).courses(
            page: state.page + 1,
            search: state.search,
            category: state.category,
          );
      state = state.copyWith(
          items: [...state.items, ...next.items],
          page: next.page,
          hasMore: next.hasMore);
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

  void markEnrolled(String id) {
    final list = state.items.map((c) {
      if (c.id != id) return c;
      return CourseModel(
        id: c.id,
        title: c.title,
        category: c.category,
        instructor: c.instructor,
        instructorBio: c.instructorBio,
        instructorAvatarUrl: c.instructorAvatarUrl,
        durationMinutes: c.durationMinutes,
        level: c.level,
        rating: c.rating,
        studentsCount: c.studentsCount,
        coverImageUrl: c.coverImageUrl,
        description: c.description,
        objectives: c.objectives,
        lessons: c.lessons,
        enrolled: true,
        progress: c.progress,
        isFree: c.isFree,
        priceLabel: c.priceLabel,
      );
    }).toList();
    // ignore: unnecessary_cast
    state = state.copyWith(items: list);
  }
}

final coursesControllerProvider =
    NotifierProvider.autoDispose<CoursesController, CoursesState>(
        CoursesController.new);

final courseDetailProvider =
    FutureProvider.autoDispose.family<CourseModel, String>((ref, id) {
  return ref.watch(catalogRepositoryProvider).course(id);
});

final articlesProvider = FutureProvider.autoDispose
    .family<List<ArticleModel>, String>((ref, category) async {
  final page = await ref
      .watch(catalogRepositoryProvider)
      .articles(pageSize: 30, category: category);
  return page.items;
});

final articleDetailProvider =
    FutureProvider.autoDispose.family<ArticleModel, String>((ref, id) {
  return ref.watch(catalogRepositoryProvider).article(id);
});

final videosProvider = FutureProvider.autoDispose<List<VideoModel>>((ref) {
  return ref.watch(catalogRepositoryProvider).videos();
});

final myCoursesProvider =
    FutureProvider.autoDispose<List<CourseModel>>((ref) async {
  final page = await ref.watch(catalogRepositoryProvider).courses(mine: true);
  return page.items;
});

final libraryProvider =
    FutureProvider.autoDispose<List<LibraryItemModel>>((ref) async {
  final data = await ref.watch(apiClientProvider).getMap('/education/library');
  return Paginated.fromJson(data, LibraryItemModel.fromJson).items;
});
