import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/url_launcher_utils.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/education_providers.dart';
import 'video_helpers.dart';

const _tabIcons = [
  Icons.menu_book_rounded,
  Icons.article_rounded,
  Icons.play_circle_outline_rounded,
  Icons.local_library_rounded,
];

class EducationScreen extends ConsumerStatefulWidget {
  const EducationScreen({super.key});

  @override
  ConsumerState<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends ConsumerState<EducationScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this)..addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SimplePageScaffold(
      title: 'آموزش و یادگیری',
      subtitle: 'مسیر یادگیری‌ات را انتخاب کن و قدم‌به‌قدم پیش برو.',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: AppSearchField(
              controller: _search,
              hint: 'جستجو در دوره‌ها، مقالات و ویدیوها...',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          _EducationTabBar(
            controller: _tabs,
            onTap: (i) => _tabs.animateTo(i),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _CoursesTab(query: _query, onClearSearch: _clearSearch),
                _ArticlesTab(query: _query, onClearSearch: _clearSearch),
                _VideosTab(query: _query, onClearSearch: _clearSearch),
                _LibraryTab(query: _query, onClearSearch: _clearSearch),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EducationTabBar extends StatelessWidget {
  const _EducationTabBar({required this.controller, required this.onTap});

  final TabController controller;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: AppRadius.r16,
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: List.generate(4, (i) {
          final active = controller.index == i;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  gradient: active
                      ? LinearGradient(colors: [c.primary, c.accentBlue])
                      : null,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: c.primary.withValues(alpha: 0.22),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _tabIcons[i],
                      size: 15,
                      color: active ? Colors.white : c.textTertiary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        AppConstants.educationTabs[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Yekan',
                          fontSize: 10.5,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? Colors.white : c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _CoursesTab extends ConsumerWidget {
  const _CoursesTab({required this.query, required this.onClearSearch});
  final String query;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(coursesControllerProvider);
    final controller = ref.read(coursesControllerProvider.notifier);
    final q = query.trim();
    final filtered = q.isEmpty
        ? state.items
        : state.items
            .where((c) =>
                c.title.contains(q) ||
                c.instructor.contains(q) ||
                c.category.contains(q))
            .toList();
    final showFeatured =
        q.isEmpty && state.category == 'همه' && filtered.length > 1;
    final listed = showFeatured ? filtered.skip(1).toList() : filtered;

    return Column(
      children: [
        CategoryChips(
          categories: AppConstants.courseCategories,
          selected: state.category,
          onSelected: controller.setCategory,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Builder(
            builder: (context) {
              if (state.loading && state.items.isEmpty) {
                return const CardListSkeleton(count: 4);
              }
              if (state.error != null && state.items.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                  children: [
                    ErrorState(
                      message: state.error!,
                      onRetry: controller.refresh,
                    ),
                  ],
                );
              }
              if (filtered.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
                  children: [
                    EmptyState(
                      title: 'دوره‌ای پیدا نشد',
                      message: q.isEmpty
                          ? 'در این دسته فعلاً دوره‌ای ثبت نشده است.'
                          : 'برای «$q» دوره‌ای پیدا نشد.',
                      icon: Icons.menu_book_outlined,
                      actionLabel: q.isEmpty ? null : 'پاک کردن جستجو',
                      onAction: q.isEmpty ? null : onClearSearch,
                    ),
                  ],
                );
              }
              return RefreshIndicator(
                onRefresh: controller.refresh,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.pixels >= n.metrics.maxScrollExtent - 260) {
                      controller.loadMore();
                    }
                    return false;
                  },
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                    children: [
                      if (showFeatured) ...[
                        _FeaturedCourse(
                          course: filtered.first,
                          onTap: () => context
                              .push('/education/course/${filtered.first.id}'),
                        ),
                        const SizedBox(height: 18),
                      ],
                      _ListHeading(
                        title: q.isEmpty
                            ? (state.category == 'همه'
                                ? 'دوره‌های آموزشی'
                                : 'دوره‌های این دسته')
                            : 'نتایج جستجو',
                        count: listed.length,
                      ),
                      const SizedBox(height: 8),
                      for (final course in listed) ...[
                        _CourseTile(
                          course: course,
                          onTap: () =>
                              context.push('/education/course/${course.id}'),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FeaturedCourse extends StatelessWidget {
  const _FeaturedCourse({required this.course, required this.onTap});
  final CourseModel course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 208,
        decoration: BoxDecoration(
          borderRadius: AppRadius.r22,
          boxShadow: [
            BoxShadow(
              color: BrandColors.blue.withValues(alpha: 0.22),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadius.r22,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(url: course.coverImageUrl),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      const Color(0xFF03091C).withValues(alpha: 0.9),
                    ],
                    stops: const [0.25, 1],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                left: 12,
                child: Row(
                  children: [
                    TagPill(
                      label: 'پیشنهاد فراز',
                      color: BrandColors.warning,
                      compact: true,
                      filled: true,
                    ),
                    const Spacer(),
                    TagPill(
                      label: course.level,
                      color: Colors.white,
                      compact: true,
                      filled: false,
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Yekan',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person_outline_rounded,
                            size: 13, color: Colors.white70),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            course.instructor,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Yekan',
                              fontSize: 10.5,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        const Icon(Icons.star_rounded,
                            size: 14, color: BrandColors.warning),
                        const SizedBox(width: 2),
                        Text(
                          faNum(course.rating.toStringAsFixed(1)),
                          style: const TextStyle(
                            fontFamily: 'Yekan',
                            fontSize: 10,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(width: 9),
                        const Icon(Icons.menu_book_rounded,
                            size: 13, color: Colors.white70),
                        const SizedBox(width: 3),
                        Text(
                          '${faNum(course.lessons.length)} درس',
                          style: const TextStyle(
                            fontFamily: 'Yekan',
                            fontSize: 10,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Material(
                          color: Colors.white,
                          borderRadius: AppRadius.pillR,
                          child: InkWell(
                            borderRadius: AppRadius.pillR,
                            onTap: onTap,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 13, vertical: 7),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'مشاهده دوره',
                                    style: TextStyle(
                                      fontFamily: 'Yekan',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: BrandColors.navy,
                                    ),
                                  ),
                                  SizedBox(width: 3),
                                  Icon(Icons.arrow_forward_rounded,
                                      size: 13, color: BrandColors.navy),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        TagPill(
                            label: course.isFree || course.priceToman <= 0
                                ? 'رایگان'
                                : '${faNum(course.priceToman)} تومان',
                            color: course.isFree
                                ? BrandColors.success
                                : BrandColors.warning,
                            compact: true,
                            filled: true),
                        const SizedBox(width: 6),
                        TagPill(
                            label: course.category,
                            color: Colors.white,
                            compact: true,
                            filled: false),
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

class _CourseTile extends StatelessWidget {
  const _CourseTile({required this.course, required this.onTap});
  final CourseModel course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppImage(
              url: course.coverImageUrl, width: 104, height: 88, radius: 14),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TagPill(label: course.category, compact: true),
                    const SizedBox(width: 5),
                    TagPill(label: course.level, compact: true),
                    const Spacer(),
                    Icon(Icons.arrow_forward_ios_rounded,
                        size: 11, color: c.textTertiary),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  course.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 3),
                Text(
                  course.instructor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10.5,
                      color: c.textTertiary,
                      fontFamily: 'Yekan'),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    RatingStars(rating: course.rating, size: 11),
                    const SizedBox(width: 6),
                    Icon(Icons.menu_book_rounded,
                        size: 11, color: c.textTertiary),
                    const SizedBox(width: 2),
                    Text(
                      '${faNum(course.lessons.length)} درس',
                      style: TextStyle(
                          fontSize: 9,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.schedule_rounded,
                        size: 12, color: c.textTertiary),
                    const SizedBox(width: 3),
                    Text(
                      durationFa(course.durationMinutes),
                      style: TextStyle(
                          fontSize: 9.5,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                    const Spacer(),
                    Text(
                      course.isFree || course.priceToman <= 0
                          ? 'رایگان'
                          : '${faNum(course.priceToman)} تومان',
                      style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: course.isFree ? c.success : c.primary,
                          fontFamily: 'Yekan'),
                    ),
                  ],
                ),
                if (course.enrolled && course.progress > 0) ...[
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: AppRadius.pillR,
                    child: LinearProgressIndicator(
                      value: course.progress / 100,
                      minHeight: 4,
                      backgroundColor: c.surfaceAlt,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArticlesTab extends ConsumerStatefulWidget {
  const _ArticlesTab({required this.query, required this.onClearSearch});
  final String query;
  final VoidCallback onClearSearch;

  @override
  ConsumerState<_ArticlesTab> createState() => _ArticlesTabState();
}

class _ArticlesTabState extends ConsumerState<_ArticlesTab> {
  String _category = 'همه';

  Future<void> _refresh() async {
    ref.invalidate(articlesProvider(_category));
    try {
      await ref.read(articlesProvider(_category).future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(articlesProvider(_category));
    final q = widget.query.trim();
    return Column(
      children: [
        CategoryChips(
          categories: AppConstants.articleCategories,
          selected: _category,
          onSelected: (v) => setState(() => _category = v),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: async.when(
            loading: () => const CardListSkeleton(count: 4),
            error: (e, _) => ListView(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
              children: [ErrorState(message: e.toString(), onRetry: _refresh)],
            ),
            data: (items) {
              final filtered = q.isEmpty
                  ? items
                  : items
                      .where((a) =>
                          a.title.contains(q) ||
                          a.summary.contains(q) ||
                          a.category.contains(q) ||
                          a.author.contains(q))
                      .toList();
              if (filtered.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
                  children: [
                    EmptyState(
                      title: 'مقاله‌ای پیدا نشد',
                      message: q.isEmpty
                          ? 'در این دسته فعلاً مقاله‌ای نیست.'
                          : 'برای «$q» مقاله‌ای پیدا نشد.',
                      icon: Icons.article_outlined,
                      actionLabel: q.isEmpty ? null : 'پاک کردن جستجو',
                      onAction: q.isEmpty ? null : widget.onClearSearch,
                    ),
                  ],
                );
              }
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _ArticleTile(
                    article: filtered[i],
                    onTap: () =>
                        context.push('/education/article/${filtered[i].id}'),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ArticleTile extends StatelessWidget {
  const _ArticleTile({required this.article, required this.onTap});
  final ArticleModel article;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppImage(
              url: article.coverImageUrl, width: 104, height: 96, radius: 14),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TagPill(label: article.category, compact: true),
                    const Spacer(),
                    Text(
                      readingTime(article.readingMinutes),
                      style: TextStyle(
                          fontSize: 9,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  article.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 4),
                Text(
                  article.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10.5,
                      height: 1.7,
                      color: c.textSecondary,
                      fontFamily: 'Yekan'),
                ),
                const SizedBox(height: 5),
                Text(
                  '${article.author} • ${relativeFa(article.publishedAt)}',
                  style: TextStyle(
                      fontSize: 9.5,
                      color: c.textTertiary,
                      fontFamily: 'Yekan'),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(top: 39),
            child: Icon(Icons.arrow_forward_ios_rounded,
                size: 11, color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _VideosTab extends ConsumerWidget {
  const _VideosTab({required this.query, required this.onClearSearch});
  final String query;
  final VoidCallback onClearSearch;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(videosProvider);
    try {
      await ref.read(videosProvider.future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(videosProvider);
    final q = query.trim();
    return async.when(
      loading: () => const CardListSkeleton(count: 4),
      error: (e, _) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          ErrorState(message: e.toString(), onRetry: () => _refresh(ref))
        ],
      ),
      data: (items) {
        final filtered = q.isEmpty
            ? items
            : items
                .where((v) => v.title.contains(q) || v.category.contains(q))
                .toList();
        if (filtered.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
            children: [
              EmptyState(
                title: 'ویدیویی پیدا نشد',
                message: q.isEmpty
                    ? 'فعلاً ویدیویی موجود نیست.'
                    : 'برای «$q» ویدیویی پیدا نشد.',
                icon: Icons.video_library_outlined,
                actionLabel: q.isEmpty ? null : 'پاک کردن جستجو',
                onAction: q.isEmpty ? null : onClearSearch,
              ),
            ],
          );
        }
        final showFeatured = q.isEmpty && filtered.length > 1;
        final listed = showFeatured ? filtered.skip(1).toList() : filtered;
        return RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
            children: [
              if (showFeatured) ...[
                _FeaturedVideo(
                  video: filtered.first,
                  onTap: () => context.push(
                      '/education/video/${filtered.first.id}',
                      extra: _videoExtra(filtered.first)),
                ),
                const SizedBox(height: 16),
              ],
              _ListHeading(
                  title: q.isEmpty ? 'ویدیوهای آموزشی' : 'نتایج جستجو',
                  count: listed.length),
              const SizedBox(height: 8),
              for (final video in listed) ...[
                _VideoTile(
                  video: video,
                  onTap: () => context.push('/education/video/${video.id}',
                      extra: _videoExtra(video)),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }
}

Map<String, dynamic> _videoExtra(VideoModel video) => {
      'title': video.title,
      'cover': video.coverImageUrl,
      'description': video.description,
      'duration': video.durationMinutes,
      'video_url': video.videoUrl,
      'category': video.category,
    };

class _FeaturedVideo extends StatelessWidget {
  const _FeaturedVideo({required this.video, required this.onTap});
  final VideoModel video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: AppRadius.r22,
        child: SizedBox(
          height: 206,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(url: video.coverImageUrl),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      const Color(0xFF03091C).withValues(alpha: 0.9)
                    ],
                    stops: const [0.2, 1],
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                        colors: [BrandColors.electric, BrandColors.blue]),
                    boxShadow: [
                      BoxShadow(
                          color: BrandColors.blue.withValues(alpha: 0.5),
                          blurRadius: 22),
                    ],
                  ),
                  child: const Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 32),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: TagPill(
                  label: isSampleVideoUrl(video.videoUrl)
                      ? 'نمونه ۲ ثانیه'
                      : video.category,
                  color: Colors.white,
                  compact: true,
                  filled: true,
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 13,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Yekan',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        height: 1.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        TagPill(
                            label: video.category,
                            color: Colors.white,
                            compact: true,
                            filled: false),
                        const SizedBox(width: 6),
                        TagPill(
                            label: videoLengthLabel(video),
                            color: Colors.white,
                            compact: true,
                            filled: false),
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

class _VideoTile extends StatelessWidget {
  const _VideoTile({required this.video, required this.onTap});
  final VideoModel video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              AppImage(
                  url: video.coverImageUrl, width: 114, height: 76, radius: 14),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.5),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.45)),
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    color: Colors.white, size: 18),
              ),
            ],
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TagPill(
                      label: isSampleVideoUrl(video.videoUrl)
                          ? 'نمونه ۲ ثانیه'
                          : videoLengthLabel(video),
                      compact: true,
                      color: c.accentBlue,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        video.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 9.5,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.arrow_forward_ios_rounded,
              size: 11, color: c.textTertiary),
        ],
      ),
    );
  }
}

class _LibraryTab extends ConsumerWidget {
  const _LibraryTab({required this.query, required this.onClearSearch});
  final String query;
  final VoidCallback onClearSearch;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(libraryProvider);
    try {
      await ref.read(libraryProvider.future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(libraryProvider);
    final q = query.trim();
    return async.when(
      loading: () => const CardListSkeleton(count: 4),
      error: (e, _) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          ErrorState(message: e.toString(), onRetry: () => _refresh(ref))
        ],
      ),
      data: (items) {
        final filtered = q.isEmpty
            ? items
            : items
                .where((i) =>
                    i.title.contains(q) ||
                    i.author.contains(q) ||
                    i.category.contains(q))
                .toList();
        if (filtered.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
            children: [
              EmptyState(
                title: 'منبعی پیدا نشد',
                message: q.isEmpty
                    ? 'فعلاً منبعی در کتابخانه نیست.'
                    : 'برای «$q» منبعی پیدا نشد.',
                icon: Icons.local_library_outlined,
                actionLabel: q.isEmpty ? null : 'پاک کردن جستجو',
                onAction: q.isEmpty ? null : onClearSearch,
              ),
            ],
          );
        }
        return RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
            children: [
              _ListHeading(title: 'کتابخانه دیجیتال', count: filtered.length),
              const SizedBox(height: 8),
              for (final item in filtered) ...[
                _LibraryTile(item: item),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({required this.item});
  final LibraryItemModel item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(11),
      child: Row(
        children: [
          AppImage(url: item.coverImageUrl, width: 58, height: 74, radius: 10),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(
                  '${item.author} • ${faNum(item.pages)} صفحه',
                  style: TextStyle(
                      fontSize: 10, color: c.textTertiary, fontFamily: 'Yekan'),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TagPill(
                        label: item.format, compact: true, color: c.accentBlue),
                    const SizedBox(width: 5),
                    TagPill(label: item.category, compact: true),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () async {
              final url = item.downloadUrl;
              if (url == null || url.isEmpty) {
                showAppSnack(
                    context, 'فایل این منبع در نسخه نمایشی موجود نیست.',
                    error: true);
                return;
              }
              final opened = await openExternalUrl(absoluteImageUrl(url));
              if (!opened && context.mounted) {
                showAppSnack(context, 'باز کردن فایل ممکن نشد.', error: true);
              }
            },
            borderRadius: AppRadius.r12,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.10),
                borderRadius: AppRadius.r12,
              ),
              child: Icon(Icons.download_rounded, size: 18, color: c.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ListHeading extends StatelessWidget {
  const _ListHeading({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(width: 6),
        TagPill(label: faNum(count), compact: true),
        const Spacer(),
      ],
    );
  }
}
