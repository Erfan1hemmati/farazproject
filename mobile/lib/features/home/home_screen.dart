import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/city_selector.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/home_providers.dart';
import '../../shared/widgets/content_cards.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(homeFeedProvider);
    ref.invalidate(unreadCountProvider);
    try {
      await ref.read(homeFeedProvider.future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(homeFeedProvider);
    final user = ref.watch(currentUserProvider);
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          edgeOffset: 90,
          child: feed.when(
            loading: () => const HomeSkeleton(),
            error: (e, _) => ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                _Header(user: user, unread: unread),
                const SizedBox(height: 30),
                ErrorState(
                  message: e.toString(),
                  onRetry: () => ref.invalidate(homeFeedProvider),
                ),
              ],
            ),
            data: (data) => _Content(feed: data, user: user, unread: unread),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({this.user, this.unread = 0});
  final UserModel? user;
  final int unread;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppWordmark(compact: true, logoSize: 34),
              const SizedBox(width: 8),
              const CitySelector(compact: true),
              const Spacer(),
              IconCircleButton(
                icon: Icons.notifications_none_rounded,
                badge: unread,
                size: 40,
                onPressed: () => context.push('/notifications'),
              ),
              const SizedBox(width: 8),
              AppAvatar(
                url: user?.avatarUrl,
                name: user?.fullName ?? 'فراز',
                size: 42,
                ring: true,
                onTap: () => context.go('/profile'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          RichText(
            textDirection: TextDirection.rtl,
            text: TextSpan(
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontSize: 21),
              children: [
                const TextSpan(text: 'سلام، '),
                TextSpan(
                  text: '${user?.firstName ?? 'دوست'} عزیز!',
                  style: TextStyle(color: c.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'از اندیشه تا آینده، با توان مردم',
            style:
                Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({
    required this.feed,
    this.user,
    this.unread = 0,
  });

  final HomeFeedModel feed;
  final UserModel? user;
  final int unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.only(bottom: 118),
      children: [
        _HomeTopBackdrop(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(user: user, unread: unread),
              const SizedBox(height: 16),
              Padding(
                padding: AppSpacing.page,
                child: _CityParticipationCard(
                  onTap: () => context.push('/city/report/new'),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: AppSpacing.page,
                child: AppSearchField(
                  readOnly: true,
                  hint: 'جستجو در فرصت‌ها و آموزش‌ها...',
                  onTap: () => context.push('/search'),
                ),
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
        const SizedBox(height: 4),
        const SectionHeader(
          title: 'دسترسی سریع',
          subtitle: 'مسیرت رو انتخاب کن',
          padding: AppSpacing.page,
        ),
        Padding(
          padding: AppSpacing.page,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: AppRadius.r22,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.35 : 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: AppRadius.r22,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ColorFiltered(
                        colorFilter: ColorFilter.mode(
                          (c.isDark ? BrandColors.electric : BrandColors.blue)
                              .withValues(alpha: c.isDark ? 0.22 : 0.16),
                          BlendMode.srcIn,
                        ),
                        child: Image.asset(
                          'assets/images/1_00000.png',
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.low,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            c.surface.withValues(alpha: 0.56),
                            c.surface.withValues(alpha: 0.80),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final tiles = [
                          (
                            title: 'اشتغال',
                            icon: Icons.work_rounded,
                            colors: const [
                              Color(0xFF1D4ED8),
                              Color(0xFF3B82F6)
                            ],
                            onTap: () => context.push('/employment'),
                          ),
                          (
                            title: 'آموزش',
                            icon: Icons.school_rounded,
                            colors: const [
                              Color(0xFF0E9F6E),
                              Color(0xFF34D399)
                            ],
                            onTap: () => context.push('/education'),
                          ),
                          (
                            title: 'ایده‌پردازی',
                            icon: Icons.lightbulb_rounded,
                            colors: const [
                              Color(0xFF84CC16),
                              Color(0xFFEAB308)
                            ],
                            onTap: () => context.push('/ideas'),
                          ),
                          (
                            title: 'اخبار',
                            icon: Icons.newspaper_rounded,
                            colors: const [
                              Color(0xFFE11D48),
                              Color(0xFFF15B72)
                            ],
                            onTap: () => context.push('/news'),
                          ),
                          (
                            title: 'شهر من',
                            icon: Icons.location_city_rounded,
                            colors: const [
                              Color(0xFF0D9488),
                              Color(0xFF22D3EE)
                            ],
                            onTap: () => context.push('/city'),
                          ),
                          (
                            title: 'حمل‌ونقل',
                            icon: Icons.directions_bus_rounded,
                            colors: const [
                              Color(0xFF13B9FF),
                              Color(0xFF246BFE)
                            ],
                            onTap: () => context.go('/transport'),
                          ),
                        ];
                        final tileWidth = (constraints.maxWidth - 16) / 3;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final tile in tiles)
                              SizedBox(
                                width: tileWidth,
                                child: _QuickTile(
                                  title: tile.title,
                                  icon: tile.icon,
                                  colors: tile.colors,
                                  onTap: tile.onTap,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.r22,
                          border: Border.all(color: c.border),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (feed.featuredJobs.isNotEmpty) ...[
          const SizedBox(height: 24),
          SectionHeader(
            title: 'فرصت‌های ویژه',
            subtitle: 'فرصت‌هایی که می‌تونن شروع مسیر جدیدت باشن',
            actionLabel: 'همه فرصت‌ها',
            onAction: () => context.push('/employment'),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: AppSpacing.page,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < feed.featuredJobs.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    SizedBox(
                      width: 264,
                      child: JobCard(
                        job: feed.featuredJobs[i],
                        compact: false,
                        onTap: () => context
                            .push('/employment/${feed.featuredJobs[i].id}'),
                        onBookmark: () async {
                          try {
                            await ref
                                .read(catalogRepositoryProvider)
                                .toggleJobBookmark(feed.featuredJobs[i].id);
                          } catch (_) {}
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (feed.latestNews.isNotEmpty) ...[
          const SizedBox(height: 24),
          SectionHeader(
            title: 'تازه‌های فراز',
            subtitle: 'خبرهایی برای تو و شهرت',
            actionLabel: 'همه اخبار',
            onAction: () => context.push('/news'),
          ),
          Padding(
            padding: AppSpacing.page,
            child: Column(
              children: [
                for (final n in feed.latestNews.take(2)) ...[
                  NewsCard(
                      news: n,
                      mini: true,
                      onTap: () => context.push('/news/${n.id}')),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
        if (feed.featuredCourses.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionHeader(
            title: 'یادگیری برای رشد',
            subtitle: 'هر روز یک قدم به مهارت تازه نزدیک‌تر شو',
            actionLabel: 'همه دوره‌ها',
            onAction: () => context.push('/education'),
          ),
          SizedBox(
            height: 258,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: AppSpacing.page,
              itemCount: feed.featuredCourses.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final course = feed.featuredCourses[i];
                return SizedBox(
                  width: 240,
                  child: CourseCard(
                    course: course,
                    onTap: () => context.push('/education/course/${course.id}'),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 24),
        SectionHeader(
          title: 'فرصت‌های شغلی',
          subtitle: 'فرصت‌های تازه برای شروع مسیر حرفه‌ای تو',
          actionLabel: 'همه فرصت‌ها',
          onAction: () => context.push('/employment'),
          padding: AppSpacing.page,
        ),
        Padding(
          padding: AppSpacing.page,
          child: const _HomeBanner(),
        ),
        if (feed.featuredIdeas.isNotEmpty) ...[
          const SizedBox(height: 24),
          SectionHeader(
            title: 'ایده‌های الهام‌بخش',
            subtitle: 'ایده‌هایی از جنس آینده',
            actionLabel: 'همه ایده‌ها',
            onAction: () => context.push('/ideas'),
          ),
          Padding(
            padding: AppSpacing.page,
            child: IdeaCard(
              idea: feed.featuredIdeas.first,
              showCover: false,
              onTap: () =>
                  context.push('/ideas/${feed.featuredIdeas.first.id}'),
              onLike: () async {
                try {
                  await ref
                      .read(catalogRepositoryProvider)
                      .toggleIdeaLike(feed.featuredIdeas.first.id);
                  ref.invalidate(homeFeedProvider);
                } catch (_) {}
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _HomeTopBackdrop extends StatelessWidget {
  const _HomeTopBackdrop({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gridColor = (c.isDark ? BrandColors.electric : BrandColors.blue)
        .withValues(alpha: c.isDark ? 0.42 : 0.30);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColorFiltered(
                  colorFilter: ColorFilter.mode(gridColor, BlendMode.srcIn),
                  child: Image.asset(
                    'assets/images/1_00000.png',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.low,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        c.background.withValues(alpha: c.isDark ? 0.55 : 0.76),
                        c.background.withValues(alpha: 0),
                        c.background.withValues(alpha: 0),
                        c.background,
                      ],
                      stops: const [0, 0.2, 0.55, 1],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _HomeBanner extends StatelessWidget {
  const _HomeBanner();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/employment'),
      child: ClipRRect(
        borderRadius: AppRadius.r22,
        child: AspectRatio(
          aspectRatio: 1920 / 720,
          child: Image.asset(
            'assets/images/back_00000.webp',
            width: double.infinity,
            fit: BoxFit.cover,
            semanticLabel: 'فرصت‌های شغلی',
          ),
        ),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.title,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.r16,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              GradientIcon(
                icon: icon,
                colors: colors,
                size: 60,
                iconSize: 30,
                radius: 18,
              ),
              const SizedBox(height: 7),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                  fontFamily: 'Yekan',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityParticipationCard extends StatelessWidget {
  const _CityParticipationCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: AppRadius.r22,
        child: AspectRatio(
          aspectRatio: 1920 / 720,
          child: Image.asset(
            'assets/images/10_00000.jpg',
            width: double.infinity,
            fit: BoxFit.cover,
            semanticLabel: 'ثبت گزارش شهری',
          ),
        ),
      ),
    );
  }
}
