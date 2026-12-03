import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/url_launcher_utils.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/news_providers.dart';

class NewsDetailScreen extends ConsumerStatefulWidget {
  const NewsDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends ConsumerState<NewsDetailScreen> {
  late bool _saved;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _saved = ref.read(localStoreProvider).isNewsSaved(widget.id);
  }

  String _sourceLabel(NewsModel news) => news.sourceName.isNotEmpty
      ? news.sourceName
      : (news.author.isNotEmpty ? news.author : 'فراز');

  Future<void> _toggleSave(NewsModel news) async {
    await ref.read(localStoreProvider).toggleSavedNews(news.id);
    if (!mounted) return;
    setState(() => _saved = !_saved);
    showAppSnack(context, _saved ? 'خبر ذخیره شد.' : 'از ذخیره‌ها حذف شد.',
        success: _saved);
  }

  Future<void> _share(NewsModel news) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final buffer = StringBuffer(news.title);
    if (news.sourceName.isNotEmpty) buffer.write('\nمنبع: ${news.sourceName}');
    if (news.sourceUrl != null && news.sourceUrl!.isNotEmpty) {
      buffer.write('\n${news.sourceUrl}');
    }
    buffer.write('\n\nفراز');
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: buffer.toString(),
          subject: news.title,
          title: news.title,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'اشتراک‌گذاری ممکن نشد.',
          error: true);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _openSource(NewsModel news) async {
    final url = news.sourceUrl;
    if (url == null || url.isEmpty) {
      showAppSnack(context, 'لینک منبع برای این خبر ثبت نشده است.',
          error: true);
      return;
    }
    final opened = await openExternalUrl(url);
    if (!opened && mounted) {
      showAppSnack(context, 'باز کردن لینک منبع ممکن نشد.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(newsDetailProvider(widget.id));
    final c = context.colors;
    return async.when(
      loading: () => const SimplePageScaffold(title: 'خبر', child: AppLoader()),
      error: (e, _) => SimplePageScaffold(
        title: 'خبر',
        child: ErrorState(
          message: e is ApiException ? e.message : e.toString(),
          onRetry: () => ref.invalidate(newsDetailProvider(widget.id)),
        ),
      ),
      data: (news) => DetailScaffold(
        title: news.title,
        expandedHeight: 270,
        coverUrl: news.coverImageUrl == null
            ? null
            : absoluteImageUrl(news.coverImageUrl),
        actions: [
          IconButton(
            onPressed: () => _toggleSave(news),
            icon: Icon(_saved
                ? Icons.bookmark_rounded
                : Icons.bookmark_border_rounded),
            style: IconButton.styleFrom(
              backgroundColor: c.isDark
                  ? Colors.black.withValues(alpha: 0.35)
                  : Colors.white,
              foregroundColor: c.primary,
              side: BorderSide(color: c.border),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: IconButton(
              onPressed: _sharing ? null : () => _share(news),
              icon: _sharing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.share_outlined),
              style: IconButton.styleFrom(
                backgroundColor: c.isDark
                    ? Colors.black.withValues(alpha: 0.35)
                    : Colors.white,
                side: BorderSide(color: c.border),
              ),
            ),
          ),
        ],
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      TagPill(
                          label: news.category, icon: Icons.category_outlined),
                      TagPill(
                        label: _sourceLabel(news),
                        icon: Icons.public_rounded,
                        color: c.accentBlue,
                      ),
                      TagPill(
                        label: readingTime(news.readingMinutes),
                        icon: Icons.schedule_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(news.title,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 14, color: c.textTertiary),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          jalaliDateTime(news.publishedAt),
                          style: TextStyle(
                              fontSize: 11,
                              color: c.textSecondary,
                              fontFamily: 'Yekan'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (news.summary.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.06),
                        borderRadius: AppRadius.r16,
                        border: Border.all(
                            color: c.primary.withValues(alpha: 0.12)),
                      ),
                      child: Text(
                        news.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.95,
                            ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (news.content.isNotEmpty &&
                      news.content.trim() != news.summary.trim())
                    ...news.content
                        .split(RegExp(r'\n\s*\n|\n'))
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .map(
                          (p) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              p,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(height: 2),
                            ),
                          ),
                        )
                  else
                    Text(
                      'این خبر به‌صورت خلاصه از منبع اصلی منتشر شده است. برای مطالعه متن کامل، از دکمه زیر استفاده کن.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(height: 1.9),
                    ),
                  const SizedBox(height: 18),
                  AppCard(
                    child: Row(
                      children: [
                        GradientIcon(
                          icon: Icons.public_rounded,
                          colors: [c.primary, c.accentBlue],
                          size: 46,
                          filled: false,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'منبع خبر',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: c.textTertiary,
                                  fontFamily: 'Yekan',
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _sourceLabel(news),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                jalaliDateTime(news.publishedAt),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: c.textTertiary,
                                  fontFamily: 'Yekan',
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.verified_outlined,
                            size: 17, color: c.success),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (news.sourceUrl != null && news.sourceUrl!.isNotEmpty) ...[
                    PrimaryButton(
                      label: 'مشاهده خبر در منبع اصلی',
                      icon: Icons.open_in_new_rounded,
                      onPressed: () => _openSource(news),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SecondaryButton(
                    label: 'اشتراک‌گذاری خبر',
                    icon: Icons.share_outlined,
                    onPressed: _sharing ? null : () => _share(news),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 15, color: c.textTertiary),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'محتوای این خبر از ${_sourceLabel(news)} گردآوری شده و متن کامل آن در وب‌سایت منبع منتشر شده است.',
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.9,
                            color: c.textTertiary,
                            fontFamily: 'Yekan',
                          ),
                        ),
                      ),
                    ],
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
