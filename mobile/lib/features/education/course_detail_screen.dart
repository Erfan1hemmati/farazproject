import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/education_providers.dart';

class CourseDetailScreen extends ConsumerStatefulWidget {
  const CourseDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  bool _loading = false;

  Future<void> _enroll(CourseModel course) async {
    if (course.enrolled) {
      showAppSnack(context,
          'شما در این دوره ثبت‌نام کرده‌اید. ادامه یادگیری از بخش «دوره‌های من» در دسترس است.',
          success: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await ref.read(catalogRepositoryProvider).enroll(course.id);
      if (!mounted) return;
      ref.invalidate(courseDetailProvider(widget.id));
      ref.read(coursesControllerProvider.notifier).markEnrolled(course.id);
      showAppSnack(
          context, 'با موفقیت در دوره ثبت‌نام کردی. مسیر یادگیری شروع شد!',
          success: true);
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'ثبت‌نام ناموفق بود.',
          error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(courseDetailProvider(widget.id));
    final c = context.colors;
    return async.when(
      loading: () =>
          const SimplePageScaffold(title: 'دوره آموزشی', child: AppLoader()),
      error: (e, _) => SimplePageScaffold(
        title: 'دوره آموزشی',
        child: ErrorState(
          message: e is ApiException ? e.message : e.toString(),
          onRetry: () => ref.invalidate(courseDetailProvider(widget.id)),
        ),
      ),
      data: (course) => DetailScaffold(
        title: course.title,
        expandedHeight: 230,
        coverUrl: course.coverImageUrl == null
            ? null
            : absoluteImageUrl(course.coverImageUrl),
        bottomBar: PrimaryButton(
          label: course.enrolled ? 'ادامه یادگیری' : 'شروع یادگیری',
          icon:
              course.enrolled ? Icons.play_arrow_rounded : Icons.school_rounded,
          loading: _loading,
          onPressed: _loading ? null : () => _enroll(course),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      TagPill(
                          label: course.category,
                          icon: Icons.category_outlined),
                      TagPill(
                          label: course.level, icon: Icons.bar_chart_rounded),
                      TagPill(
                          label: durationFa(course.durationMinutes),
                          icon: Icons.schedule_rounded),
                      TagPill(
                          label: course.priceLabel,
                          icon: Icons.sell_outlined,
                          color: c.success),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(course.title,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      RatingStars(rating: course.rating),
                      const SizedBox(width: 10),
                      Text(
                        '${faNum(course.studentsCount)} دانشجو',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Spacer(),
                      if (course.enrolled)
                        TagPill(
                            label: 'ثبت‌نام‌شده',
                            color: c.success,
                            filled: true,
                            compact: true),
                    ],
                  ),
                  if (course.enrolled && course.progress > 0) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: AppRadius.pillR,
                            child: LinearProgressIndicator(
                              value: course.progress / 100,
                              minHeight: 7,
                              backgroundColor: c.surfaceAlt,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${faNum(course.progress)}٪',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.primary,
                            fontFamily: 'Yekan',
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  ContentSection(
                    title: 'درباره این دوره',
                    icon: Icons.info_outline_rounded,
                    child: Text(
                      course.description.isEmpty
                          ? 'توضیحی ثبت نشده است.'
                          : course.description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  ContentSection(
                    title: 'در این دوره یاد می‌گیری',
                    icon: Icons.checklist_rounded,
                    child: BulletList(items: course.objectives),
                  ),
                  Text('مدرس دوره',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 9),
                  AppCard(
                    child: Row(
                      children: [
                        AppAvatar(
                          url: course.instructorAvatarUrl,
                          name: course.instructor,
                          size: 48,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(course.instructor,
                                  style:
                                      Theme.of(context).textTheme.titleSmall),
                              const SizedBox(height: 3),
                              Text(
                                course.instructorBio.isEmpty
                                    ? 'مدرس فراز'
                                    : course.instructorBio,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        TagPill(
                            label: 'مدرس', color: c.accentBlue, compact: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text('سرفصل‌های دوره',
                          style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      Text(
                        '${faNum(course.lessons.length)} درس',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  if (course.lessons.isEmpty)
                    Text('سرفصل‌ها به‌زودی منتشر می‌شوند.',
                        style: Theme.of(context).textTheme.bodySmall)
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: AppRadius.r16,
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < course.lessons.length; i++) ...[
                            _LessonRow(
                              index: i + 1,
                              lesson: course.lessons[i],
                              isLast: i == course.lessons.length - 1,
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow(
      {required this.index, required this.lesson, required this.isLast});
  final int index;
  final LessonModel lesson;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.10),
              borderRadius: AppRadius.r12,
            ),
            child: Text(
              faNum(index),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: c.primary,
                  fontFamily: 'Yekan'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              lesson.title,
              style: TextStyle(
                  fontSize: 12.5, color: c.textPrimary, fontFamily: 'Yekan'),
            ),
          ),
          if (lesson.isPreview)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child:
                  TagPill(label: 'پیش‌نمایش', color: c.success, compact: true),
            ),
          Icon(Icons.play_circle_outline_rounded,
              size: 19, color: c.textTertiary),
          const SizedBox(width: 4),
          Text(
            durationFa(lesson.durationMinutes),
            style: TextStyle(
                fontSize: 9.5, color: c.textTertiary, fontFamily: 'Yekan'),
          ),
        ],
      ),
    );
  }
}
