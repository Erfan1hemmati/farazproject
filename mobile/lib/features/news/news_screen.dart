import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/models/models.dart';
import '../../shared/ads/tapsell_native_ad.dart';
import '../../shared/providers/news_providers.dart';
import '../../shared/widgets/content_cards.dart';

class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key});

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends ConsumerState<NewsScreen> {
  final _scroll = ScrollController();
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        ref.read(newsControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(newsControllerProvider);
    final controller = ref.read(newsControllerProvider.notifier);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
              child: Row(
                children: [
                  if (context.canPop()) ...[
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: context.colors.surface,
                        side: BorderSide(color: context.colors.border),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('اخبار و رویدادها',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 2),
                        Text(
                          'آخرین خبرهای استان البرز از منابع معتبر.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => context.push('/notifications'),
                    icon: const Icon(Icons.notifications_none_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: context.colors.surface,
                      side: BorderSide(color: context.colors.border),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: AppSearchField(
                controller: _search,
                hint: 'جستجو در اخبار البرز...',
                onChanged: controller.search,
              ),
            ),
            const SizedBox(height: 10),
            CategoryChips(
              categories: AppConstants.newsCategories,
              selected: state.category,
              onSelected: controller.setCategory,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: RefreshIndicator(
                onRefresh: controller.refresh,
                child: Builder(
                  builder: (context) {
                    if (state.loading && state.items.isEmpty) {
                      return const CardListSkeleton(count: 5);
                    }
                    if (state.error != null && state.items.isEmpty) {
                      return ListView(children: [
                        const SizedBox(height: 40),
                        ErrorState(
                            message: state.error!, onRetry: controller.refresh),
                      ]);
                    }
                    if (state.items.isEmpty) {
                      return ListView(children: [
                        const SizedBox(height: 30),
                        EmptyState(
                          title: 'خبری پیدا نشد',
                          message: state.search.isNotEmpty
                              ? 'برای «${state.search}» خبری پیدا نشد. عبارت دیگری را امتحان کن.'
                              : 'در این دسته فعلاً خبری منتشر نشده است.',
                          icon: Icons.newspaper_outlined,
                        ),
                      ]);
                    }
                    final searching = state.search.trim().isNotEmpty;
                    final showFeatured = !searching && state.items.isNotEmpty;
                    final featured = state.items.first;
                    final rest = showFeatured
                        ? state.items.skip(1).toList()
                        : state.items;
                    return ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                      children: [
                        if (showFeatured) ...[
                          _FeaturedNews(news: featured),
                          const SizedBox(height: 16),
                        ],
                        Row(
                          children: [
                            Text(
                              searching ? 'نتایج جستجو' : 'آخرین اخبار',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(width: 6),
                            TagPill(label: faNum(state.total), compact: true),
                            const Spacer(),
                            Icon(Icons.verified_outlined,
                                size: 13, color: context.colors.success),
                            const SizedBox(width: 3),
                            Text(
                              'منابع معتبر',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: context.colors.textTertiary,
                                fontFamily: 'Yekan',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (var i = 0; i < rest.length; i++) ...[
                          NewsCard(
                            news: rest[i],
                            mini: true,
                            onTap: () => context.push('/news/${rest[i].id}'),
                          ),
                          const SizedBox(height: 10),
                          if (!searching && i == 1) ...[
                            const TapsellNativeAdBanner(
                                key: ValueKey('news-ad')),
                            const SizedBox(height: 12),
                          ],
                        ],
                        if (state.hasMore)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.2),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedNews extends StatelessWidget {
  const _FeaturedNews({required this.news});
  final NewsModel news;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: () => context.push('/news/${news.id}'),
      child: ClipRRect(
        borderRadius: AppRadius.r22,
        child: SizedBox(
          height: 244,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(url: news.coverImageUrl),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF03091C).withValues(alpha: 0.18),
                      const Color(0xFF03091C).withValues(alpha: 0.92),
                    ],
                    stops: const [0.2, 1],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                left: 12,
                child: Row(
                  children: [
                    _OverlayLabel(
                        label: news.category, icon: Icons.category_outlined),
                    const Spacer(),
                    _OverlayLabel(
                      label: news.sourceName.isEmpty ? 'فراز' : news.sourceName,
                      icon: Icons.public_rounded,
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 15,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      news.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.55,
                        fontFamily: 'Yekan',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded,
                            size: 12, color: Colors.white60),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            jalaliDateTime(news.publishedAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 9.5,
                              fontFamily: 'Yekan',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 3,
                          height: 3,
                          decoration: const BoxDecoration(
                            color: Colors.white54,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          readingTime(news.readingMinutes),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 9.5,
                            fontFamily: 'Yekan',
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'ادامه خبر',
                          style: TextStyle(
                            color: c.electric,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Yekan',
                          ),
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

class _OverlayLabel extends StatelessWidget {
  const _OverlayLabel({required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 150),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: AppRadius.pillR,
        border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.white70),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontFamily: 'Yekan',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
