import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/ads/tapsell_native_ad.dart';
import '../../shared/providers/jobs_providers.dart';
import '../../shared/widgets/content_cards.dart';

class EmploymentScreen extends ConsumerStatefulWidget {
  const EmploymentScreen({super.key});

  @override
  ConsumerState<EmploymentScreen> createState() => _EmploymentScreenState();
}

class _EmploymentScreenState extends ConsumerState<EmploymentScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 320) {
        ref.read(jobsControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _openFilters() {
    final controller = ref.read(jobsControllerProvider.notifier);
    final current = ref.read(jobsControllerProvider).category;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 4, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (context, setSheet) {
            var selected = current;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('فیلتر فرصت‌ها',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text('دسته‌بندی مورد نظرت را انتخاب کن.',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppConstants.jobCategories.map((cat) {
                    final active = cat == selected;
                    return GestureDetector(
                      onTap: () => setSheet(() => selected = cat),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          gradient: active
                              ? LinearGradient(colors: [
                                  context.colors.primary,
                                  context.colors.accentBlue
                                ])
                              : null,
                          color: active ? null : context.colors.surfaceAlt,
                          borderRadius: AppRadius.pillR,
                          border: Border.all(
                              color: active
                                  ? Colors.transparent
                                  : context.colors.border),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? Colors.white
                                : context.colors.textSecondary,
                            fontFamily: 'Yekan',
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      controller.setCategory(selected);
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('اعمال فیلتر'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(jobsControllerProvider);
    final controller = ref.read(jobsControllerProvider.notifier);
    return SimplePageScaffold(
      title: 'فرصت‌های شغلی',
      subtitle: 'موقعیت‌های استان البرز از جابینجا و جاب‌ویژن.',
      actions: [
        IconButton(
          onPressed: () => context.push('/profile/saved'),
          icon: const Icon(Icons.bookmark_border_rounded),
          tooltip: 'فرصت‌های ذخیره‌شده',
        ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
            child: AppSearchField(
              controller: _search,
              hint: 'جستجوی شغل، شرکت یا مهارت...',
              onChanged: controller.search,
              onFilter: _openFilters,
            ),
          ),
          CategoryChips(
            categories: AppConstants.jobCategories,
            selected: state.category,
            onSelected: controller.setCategory,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Icon(Icons.verified_outlined,
                    size: 14, color: context.colors.success),
                const SizedBox(width: 4),
                Text(
                  state.loading && state.items.isEmpty
                      ? 'در حال دریافت فرصت‌ها...'
                      : '${faNum(state.total)} فرصت فعال در البرز',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textSecondary,
                    fontFamily: 'Yekan',
                  ),
                ),
                const Spacer(),
                Text(
                  'جابینجا + جاب‌ویژن',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: context.colors.textTertiary,
                    fontFamily: 'Yekan',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refresh,
              child: Builder(
                builder: (context) {
                  if (state.loading && state.items.isEmpty) {
                    return const CardListSkeleton(count: 5);
                  }
                  if (state.error != null && state.items.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 40),
                        ErrorState(
                            message: state.error!, onRetry: controller.refresh),
                      ],
                    );
                  }
                  if (state.items.isEmpty) {
                    return ListView(
                      children: const [
                        SizedBox(height: 40),
                        EmptyState(
                          title: 'فرصتی پیدا نشد',
                          message:
                              'فیلترها را تغییر بده یا عبارت دیگری جستجو کن.',
                          icon: Icons.work_off_outlined,
                        ),
                      ],
                    );
                  }
                  final showAd = state.items.length >= 3;
                  final adIndex = showAd ? 2 : -1;
                  final extra = showAd ? 1 : 0;
                  final itemCount =
                      state.items.length + extra + (state.loadingMore ? 1 : 0);
                  return ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                    itemCount: itemCount,
                    separatorBuilder: (_, __) => const SizedBox(height: 11),
                    itemBuilder: (context, i) {
                      if (showAd && i == adIndex) {
                        return const TapsellNativeAdBanner(
                          key: ValueKey('jobs-ad'),
                        );
                      }
                      if (i >= state.items.length + extra) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2.2),
                            ),
                          ),
                        );
                      }
                      final index = showAd && i > adIndex ? i - 1 : i;
                      final job = state.items[index];
                      return JobCard(
                        job: job,
                        onTap: () => context.push('/employment/${job.id}'),
                        onBookmark: () async {
                          final saved = await controller.toggleBookmark(job.id);
                          if (context.mounted) {
                            showAppSnack(
                              context,
                              saved ? 'فرصت ذخیره شد.' : 'از ذخیره‌ها حذف شد.',
                              success: saved,
                            );
                          }
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
