import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../models/models.dart';
import 'app_providers.dart';

class JobsState {
  const JobsState({
    this.items = const [],
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.page = 1,
    this.hasMore = false,
    this.search = '',
    this.category = 'همه',
    this.total = 0,
  });

  final List<JobModel> items;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final int page;
  final bool hasMore;
  final String search;
  final String category;
  final int total;

  JobsState copyWith({
    List<JobModel>? items,
    bool? loading,
    bool? loadingMore,
    String? error,
    bool clearError = false,
    int? page,
    bool? hasMore,
    String? search,
    String? category,
    int? total,
  }) =>
      JobsState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        error: clearError ? null : (error ?? this.error),
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        search: search ?? this.search,
        category: category ?? this.category,
        total: total ?? this.total,
      );
}

class JobsController extends AutoDisposeNotifier<JobsState> {
  Timer? _debounce;

  @override
  JobsState build() {
    ref.onDispose(() => _debounce?.cancel());
    Future.microtask(refresh);
    return const JobsState();
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearError: true, page: 1);
    try {
      final page = await ref.read(catalogRepositoryProvider).jobs(
            page: 1,
            search: state.search,
            category: state.category,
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
        error:
            e is ApiException ? e.message : 'دریافت فرصت‌های شغلی ناموفق بود.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || !state.hasMore) return;
    state = state.copyWith(loadingMore: true);
    try {
      final next = await ref.read(catalogRepositoryProvider).jobs(
            page: state.page + 1,
            search: state.search,
            category: state.category,
          );
      state = state.copyWith(
        items: [...state.items, ...next.items],
        page: next.page,
        hasMore: next.hasMore,
        total: next.total,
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
    if (state.category == value) return;
    state = state.copyWith(category: value);
    refresh();
  }

  Future<bool> toggleBookmark(String id) async {
    final index = state.items.indexWhere((j) => j.id == id);
    if (index == -1) return false;
    final current = state.items[index];
    final list = [...state.items];
    list[index] = _copyJob(current, saved: !current.isSaved);
    state = state.copyWith(items: list);
    try {
      final saved =
          await ref.read(catalogRepositoryProvider).toggleJobBookmark(id);
      final idx2 = state.items.indexWhere((j) => j.id == id);
      if (idx2 != -1) {
        final l2 = [...state.items];
        l2[idx2] = _copyJob(state.items[idx2], saved: saved);
        state = state.copyWith(items: l2);
      }
      return saved;
    } catch (_) {
      final idx2 = state.items.indexWhere((j) => j.id == id);
      if (idx2 != -1) {
        final l2 = [...state.items];
        l2[idx2] = _copyJob(state.items[idx2], saved: current.isSaved);
        state = state.copyWith(items: l2);
      }
      return current.isSaved;
    }
  }

  JobModel _copyJob(JobModel j, {bool? saved}) => JobModel(
        id: j.id,
        title: j.title,
        companyName: j.companyName,
        category: j.category,
        companyLogoUrl: j.companyLogoUrl,
        coverImageUrl: j.coverImageUrl,
        location: j.location,
        employmentType: j.employmentType,
        experienceLevel: j.experienceLevel,
        salary: j.salary,
        description: j.description,
        companyAbout: j.companyAbout,
        responsibilities: j.responsibilities,
        requirements: j.requirements,
        benefits: j.benefits,
        deadline: j.deadline,
        createdAt: j.createdAt,
        isSaved: saved ?? j.isSaved,
        hasApplied: j.hasApplied,
        applicantCount: j.applicantCount,
        remote: j.remote,
        sourceName: j.sourceName,
        sourceUrl: j.sourceUrl,
        isExternal: j.isExternal,
      );
}

final jobsControllerProvider =
    NotifierProvider.autoDispose<JobsController, JobsState>(JobsController.new);

final jobDetailProvider =
    FutureProvider.autoDispose.family<JobModel, String>((ref, id) {
  return ref.watch(catalogRepositoryProvider).job(id);
});

final bookmarkedJobsProvider =
    FutureProvider.autoDispose<List<JobModel>>((ref) {
  return ref.watch(catalogRepositoryProvider).bookmarkedJobs();
});
