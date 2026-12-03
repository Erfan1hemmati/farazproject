import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../models/models.dart';
import 'app_providers.dart';

class CityReportsState {
  const CityReportsState({
    this.items = const [],
    this.loading = true,
    this.error,
    this.category = 'همه',
  });

  final List<CityReportModel> items;
  final bool loading;
  final String? error;
  final String category;

  CityReportsState copyWith({
    List<CityReportModel>? items,
    bool? loading,
    String? error,
    bool clearError = false,
    String? category,
  }) =>
      CityReportsState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        category: category ?? this.category,
      );
}

class CityReportsController extends AutoDisposeNotifier<CityReportsState> {
  @override
  CityReportsState build() {
    Future.microtask(refresh);
    return const CityReportsState();
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final page = await ref.read(catalogRepositoryProvider).cityReports(
            pageSize: 200,
            category: state.category,
          );
      state =
          state.copyWith(items: page.items, loading: false, clearError: true);
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error:
            e is ApiException ? e.message : 'دریافت گزارش‌های شهری ناموفق بود.',
      );
    }
  }

  void setCategory(String value) {
    state = state.copyWith(category: value);
    refresh();
  }
}

final cityReportsControllerProvider =
    NotifierProvider.autoDispose<CityReportsController, CityReportsState>(
        CityReportsController.new);

final myReportsProvider =
    FutureProvider.autoDispose<List<CityReportModel>>((ref) {
  return ref
      .watch(catalogRepositoryProvider)
      .cityReports(mine: true)
      .then((p) => p.items);
});

final reportDetailProvider =
    FutureProvider.autoDispose.family<CityReportModel, String>((ref, id) {
  return ref.watch(catalogRepositoryProvider).cityReport(id);
});
