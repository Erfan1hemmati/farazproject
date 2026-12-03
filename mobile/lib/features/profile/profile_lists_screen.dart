import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/education_providers.dart';
import '../../shared/providers/ideas_providers.dart';
import '../../shared/providers/jobs_providers.dart';
import '../../shared/providers/city_providers.dart';
import '../../shared/widgets/content_cards.dart';
import '../city/report_sheet.dart';

enum ProfileListType { savedJobs, ideas, reports, courses }

class ProfileListScreen extends ConsumerWidget {
  const ProfileListScreen({super.key, required this.type});
  final ProfileListType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = switch (type) {
      ProfileListType.savedJobs => (
          'فرصت‌های ذخیره‌شده',
          'فرصت‌هایی که برای بعد ذخیره کردی',
          Icons.bookmark_border_rounded
        ),
      ProfileListType.ideas => (
          'ایده‌های من',
          'ایده‌هایی که ثبت کردی',
          Icons.lightbulb_outline_rounded
        ),
      ProfileListType.reports => (
          'گزارش‌های شهری من',
          'وضعیت گزارش‌هایی که ثبت کردی',
          Icons.report_gmailerrorred_rounded
        ),
      ProfileListType.courses => (
          'دوره‌های من',
          'مسیر یادگیری تو',
          Icons.school_outlined
        ),
    };
    return SimplePageScaffold(
      title: meta.$1,
      subtitle: meta.$2,
      floatingActionButton: type == ProfileListType.ideas
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/ideas/new'),
              backgroundColor: context.colors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('ایده جدید'),
            )
          : type == ProfileListType.reports
              ? FloatingActionButton.extended(
                  onPressed: () => context.push('/city/report/new'),
                  backgroundColor: context.colors.primary,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_location_alt_rounded),
                  label: const Text('گزارش جدید'),
                )
              : null,
      child: _body(context, ref),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref) {
    switch (type) {
      case ProfileListType.savedJobs:
        final async = ref.watch(bookmarkedJobsProvider);
        return async.when(
          loading: () => const CardListSkeleton(count: 4),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 20),
            ErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(bookmarkedJobsProvider)),
          ]),
          data: (items) => _list(
            context,
            items.isEmpty,
            EmptyState(
              title: 'فرصتی ذخیره نکردی',
              message:
                  'فرصت‌های مورد علاقه‌ات را ذخیره کن تا بعداً راحت پیدایشان کنی.',
              icon: Icons.bookmark_border_rounded,
              actionLabel: 'دیدن فرصت‌ها',
              onAction: () => context.push('/employment'),
            ),
            ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) => JobCard(
                job: items[i],
                onTap: () => context.push('/employment/${items[i].id}'),
              ),
            ),
          ),
        );
      case ProfileListType.ideas:
        final async = ref.watch(myIdeasProvider);
        return async.when(
          loading: () => const CardListSkeleton(count: 4),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 20),
            ErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(myIdeasProvider)),
          ]),
          data: (items) => _list(
            context,
            items.isEmpty,
            EmptyState(
              title: 'هنوز ایده‌ای ثبت نکردی',
              message: 'اولین ایده‌ات را ثبت کن و مسیر رشدش را شروع کن.',
              icon: Icons.lightbulb_outline_rounded,
              actionLabel: 'ثبت ایده',
              onAction: () => context.push('/ideas/new'),
            ),
            ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) => IdeaCard(
                idea: items[i],
                onTap: () => context.push('/ideas/${items[i].id}'),
                onLike: () async {
                  try {
                    await ref
                        .read(catalogRepositoryProvider)
                        .toggleIdeaLike(items[i].id);
                    ref.invalidate(myIdeasProvider);
                  } catch (_) {}
                },
              ),
            ),
          ),
        );
      case ProfileListType.reports:
        final async = ref.watch(myReportsProvider);
        return async.when(
          loading: () => const CardListSkeleton(count: 4),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 20),
            ErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(myReportsProvider)),
          ]),
          data: (items) => _list(
            context,
            items.isEmpty,
            EmptyState(
              title: 'هنوز گزارشی ثبت نکردی',
              message: 'مشکلی در شهر دیدی؟ گزارشش کن تا برای حلش اقدام کنیم.',
              icon: Icons.add_location_alt_outlined,
              actionLabel: 'ثبت گزارش',
              onAction: () => context.push('/city/report/new'),
            ),
            ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _ReportTile(report: items[i]),
            ),
          ),
        );
      case ProfileListType.courses:
        final async = ref.watch(myCoursesProvider);
        return async.when(
          loading: () => const CardListSkeleton(count: 4),
          error: (e, _) => ListView(children: [
            const SizedBox(height: 20),
            ErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(myCoursesProvider)),
          ]),
          data: (items) => _list(
            context,
            items.isEmpty,
            EmptyState(
              title: 'دوره‌ای ثبت‌نام نکردی',
              message: 'یک مهارت تازه یاد بگیر و مسیر رشد را شروع کن.',
              icon: Icons.school_outlined,
              actionLabel: 'دیدن دوره‌ها',
              onAction: () => context.push('/education'),
            ),
            ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) => CourseCard(
                course: items[i],
                compact: true,
                onTap: () => context.push('/education/course/${items[i].id}'),
              ),
            ),
          ),
        );
    }
  }

  Widget _list(
      BuildContext context, bool empty, Widget emptyState, Widget list) {
    if (empty) {
      return ListView(children: [const SizedBox(height: 30), emptyState]);
    }
    return list;
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.report});
  final CityReportModel report;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      borderRadius: AppRadius.r16,
      child: InkWell(
        borderRadius: AppRadius.r16,
        onTap: () => showReportSheet(context, report),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: AppRadius.r16,
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              if (report.imageUrls.isNotEmpty)
                AppImage(
                    url: report.imageUrls.first,
                    width: 58,
                    height: 58,
                    radius: 12)
              else
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.10),
                    borderRadius: AppRadius.r12,
                  ),
                  child: Icon(Icons.report_gmailerrorred_rounded,
                      color: c.primary, size: 24),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            report.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        StatusPill(status: report.status, compact: true),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      report.category,
                      style: TextStyle(
                          fontSize: 10,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          'کد: ${faNum(report.trackingCode)}',
                          style: TextStyle(
                              fontSize: 9.5,
                              color: c.textTertiary,
                              fontFamily: 'Yekan'),
                        ),
                        const Spacer(),
                        Text(
                          relativeFa(report.createdAt),
                          style: TextStyle(
                              fontSize: 9,
                              color: c.textTertiary,
                              fontFamily: 'Yekan'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
