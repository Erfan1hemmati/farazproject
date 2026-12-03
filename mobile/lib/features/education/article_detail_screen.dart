import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/providers/education_providers.dart';

class ArticleDetailScreen extends ConsumerWidget {
  const ArticleDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(articleDetailProvider(id));
    final c = context.colors;
    return async.when(
      loading: () =>
          const SimplePageScaffold(title: 'مقاله', child: AppLoader()),
      error: (e, _) => SimplePageScaffold(
        title: 'مقاله',
        child: ErrorState(
          message: e is ApiException ? e.message : e.toString(),
          onRetry: () => ref.invalidate(articleDetailProvider(id)),
        ),
      ),
      data: (article) => DetailScaffold(
        title: article.title,
        expandedHeight: 260,
        coverUrl: article.coverImageUrl == null
            ? null
            : absoluteImageUrl(article.coverImageUrl),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: IconButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(
                    text: '${article.title}\nفراز — ${article.summary}'));
                showAppSnack(context, 'متن مقاله کپی شد.', success: true);
              },
              icon: const Icon(Icons.share_outlined),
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
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      TagPill(
                          label: article.category,
                          icon: Icons.category_outlined),
                      TagPill(
                          label: readingTime(article.readingMinutes),
                          icon: Icons.schedule_rounded),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(article.title,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      AppAvatar(name: article.author, size: 34),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            article.author,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                              fontFamily: 'Yekan',
                            ),
                          ),
                          Text(
                            jalaliDate(article.publishedAt, withWeekday: true),
                            style: TextStyle(
                                fontSize: 9.5,
                                color: c.textTertiary,
                                fontFamily: 'Yekan'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (article.summary.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.06),
                        borderRadius: AppRadius.r16,
                        border: Border.all(
                            color: c.primary.withValues(alpha: 0.12)),
                      ),
                      child: Text(
                        article.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.9,
                            ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  ..._paragraphs(article.content).map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        p,
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(height: 2.05),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          c.primary.withValues(alpha: 0.10),
                          c.accentBlue.withValues(alpha: 0.08)
                        ],
                      ),
                      borderRadius: AppRadius.r16,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome, color: c.primary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'این محتوا بخشی از اکوسیستم یادگیری فرازست. برای رشد بیشتر، دوره‌های مرتبط را ببین.',
                            style: TextStyle(
                                fontSize: 11,
                                height: 1.8,
                                color: c.textSecondary,
                                fontFamily: 'Yekan'),
                          ),
                        ),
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

  List<String> _paragraphs(String content) {
    if (content.trim().isEmpty) return ['محتوای این مقاله در حال تکمیل است.'];
    return content
        .split(RegExp(r'\n\s*\n|\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }
}
