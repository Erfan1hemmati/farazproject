import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/providers/ideas_providers.dart';
import '../../shared/widgets/content_cards.dart';

class IdeasScreen extends ConsumerStatefulWidget {
  const IdeasScreen({super.key});

  @override
  ConsumerState<IdeasScreen> createState() => _IdeasScreenState();
}

class _IdeasScreenState extends ConsumerState<IdeasScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        ref.read(ideasControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ideasControllerProvider);
    final controller = ref.read(ideasControllerProvider.notifier);
    return SimplePageScaffold(
      title: 'ایده‌پردازی',
      subtitle: 'ایده‌های بزرگ از یک فکر کوچک شروع می‌شن.',
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.sort_rounded),
          tooltip: 'مرتب‌سازی',
          initialValue: state.sort,
          onSelected: controller.setSort,
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'newest', child: Text('جدیدترین')),
            PopupMenuItem(value: 'popular', child: Text('محبوب‌ترین')),
          ],
        ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 12),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color(0xFF0B2A66),
                    Color(0xFF246BFE),
                    Color(0xFF13B9FF)
                  ],
                ),
                borderRadius: AppRadius.r22,
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: -8,
                    top: -12,
                    child: Icon(Icons.lightbulb_rounded,
                        size: 120, color: Colors.white.withValues(alpha: 0.10)),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ایده‌ات می‌تونه آینده رو تغییر بده.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Yekan',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ایده‌ات را با دیگران به اشتراک بگذار و هم‌تیمی‌های مسیرت را پیدا کن.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 10.5,
                          fontFamily: 'Yekan',
                        ),
                      ),
                      const SizedBox(height: 10),
                      GradientPillButton(
                        label: 'ثبت ایده جدید',
                        icon: Icons.add_rounded,
                        compact: true,
                        onPressed: () => context.push('/ideas/new'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
            child: AppSearchField(
              controller: _search,
              hint: 'جستجوی ایده...',
              onChanged: controller.search,
              elevated: false,
            ),
          ),
          CategoryChips(
            categories: AppConstants.ideaCategories,
            selected: state.category,
            onSelected: controller.setCategory,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refresh,
              child: Builder(
                builder: (context) {
                  if (state.loading && state.items.isEmpty) {
                    return const CardListSkeleton(count: 4);
                  }
                  if (state.error != null && state.items.isEmpty) {
                    return ListView(children: [
                      const SizedBox(height: 30),
                      ErrorState(
                          message: state.error!, onRetry: controller.refresh),
                    ]);
                  }
                  if (state.items.isEmpty) {
                    return ListView(children: [
                      const SizedBox(height: 20),
                      EmptyState(
                        title: 'ایده‌ای پیدا نشد',
                        message: 'اولین ایده در این دسته را تو ثبت کن!',
                        icon: Icons.lightbulb_outline_rounded,
                        actionLabel: 'ثبت ایده جدید',
                        onAction: () => context.push('/ideas/new'),
                      ),
                    ]);
                  }
                  return ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                    itemCount: state.items.length + (state.loadingMore ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 11),
                    itemBuilder: (context, i) {
                      if (i >= state.items.length) {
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
                      final idea = state.items[i];
                      return IdeaCard(
                        idea: idea,
                        onTap: () => context.push('/ideas/${idea.id}'),
                        onLike: () => controller.toggleLike(idea.id),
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
