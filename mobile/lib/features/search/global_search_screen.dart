import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/content_cards.dart';

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  String _current = '';
  List<JobModel> _jobs = const [];
  List<CourseModel> _courses = const [];
  List<IdeaModel> _ideas = const [];
  List<NewsModel> _news = const [];
  late List<String> _recent = [...ref.read(localStoreProvider).savedSearches];

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () => _search(value));
  }

  Future<void> _search(String value) async {
    final q = value.trim();
    if (q.isEmpty) {
      setState(() {
        _current = '';
        _jobs = const [];
        _courses = const [];
        _ideas = const [];
        _news = const [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _current = q;
    });
    try {
      final repo = ref.read(catalogRepositoryProvider);
      final fJobs = repo.jobs(search: q, pageSize: 4);
      final fCourses = repo.courses(search: q, pageSize: 4);
      final fIdeas = repo.ideas(search: q, pageSize: 4);
      final fNews = repo.news(search: q, pageSize: 4);
      final jobs = await fJobs;
      final courses = await fCourses;
      final ideas = await fIdeas;
      final news = await fNews;
      if (!mounted) return;
      setState(() {
        _jobs = jobs.items;
        _courses = courses.items;
        _ideas = ideas.items;
        _news = news.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is ApiException ? e.message : 'جستجو ناموفق بود.';
      });
    }
  }

  Future<void> _commitRecent(String q) async {
    if (q.trim().length < 2) return;
    await ref.read(localStoreProvider).addSavedSearch(q.trim());
    if (mounted) {
      setState(() => _recent = [...ref.read(localStoreProvider).savedSearches]);
    }
  }

  bool get _hasResults =>
      _jobs.isNotEmpty ||
      _courses.isNotEmpty ||
      _ideas.isNotEmpty ||
      _news.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return SimplePageScaffold(
      title: 'جستجو',
      subtitle: 'در همه فرصت‌ها و آموزش‌ها',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
            child: AppSearchField(
              controller: _query,
              hint: 'جستجو در فرصت‌ها و آموزش‌ها...',
              autofocus: true,
              onChanged: _onChanged,
              onSubmitted: (v) {
                _search(v);
                _commitRecent(v);
              },
            ),
          ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final c = context.colors;
    if (_current.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          if (_recent.isNotEmpty) ...[
            Text('جستجوهای اخیر',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _recent
                  .map(
                    (q) => GestureDetector(
                      onTap: () {
                        _query.text = q;
                        _search(q);
                      },
                      child: TagPill(
                          label: q,
                          icon: Icons.history_rounded,
                          color: c.textSecondary),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 22),
          ],
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  c.primary.withValues(alpha: 0.10),
                  c.accentBlue.withValues(alpha: 0.07)
                ],
              ),
              borderRadius: AppRadius.r22,
              border: Border.all(color: c.border),
            ),
            child: Column(
              children: [
                Icon(Icons.travel_explore_rounded, size: 46, color: c.primary),
                const SizedBox(height: 10),
                Text('دنبال چه چیزی هستی؟',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 5),
                Text(
                  'شغل، دوره، ایده یا خبر را جستجو کن. نتایج از همه بخش‌های فراز جمع‌آوری می‌شوند.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      );
    }
    if (_loading) return const CardListSkeleton(count: 4);
    if (_error != null) {
      return ListView(children: [
        const SizedBox(height: 24),
        ErrorState(message: _error!, onRetry: () => _search(_current)),
      ]);
    }
    if (!_hasResults) {
      return ListView(children: [
        const SizedBox(height: 24),
        EmptyState(
          title: 'نتیجه‌ای پیدا نشد',
          message:
              'عبارت «$_current» به چیزی مرتبط نبود. عبارت دیگری را امتحان کن.',
          icon: Icons.search_off_rounded,
        ),
      ]);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        if (_jobs.isNotEmpty) ...[
          _heading(context, 'فرصت‌های شغلی', Icons.work_outline_rounded,
              _jobs.length),
          for (final job in _jobs) ...[
            JobCard(
                job: job, onTap: () => context.push('/employment/${job.id}')),
            const SizedBox(height: 10),
          ],
        ],
        if (_courses.isNotEmpty) ...[
          const SizedBox(height: 6),
          _heading(context, 'دوره‌های آموزشی', Icons.school_outlined,
              _courses.length),
          for (final course in _courses) ...[
            CourseCard(
                course: course,
                compact: true,
                onTap: () => context.push('/education/course/${course.id}')),
            const SizedBox(height: 10),
          ],
        ],
        if (_ideas.isNotEmpty) ...[
          const SizedBox(height: 6),
          _heading(context, 'ایده‌ها', Icons.lightbulb_outline_rounded,
              _ideas.length),
          for (final idea in _ideas) ...[
            IdeaCard(
                idea: idea,
                showCover: false,
                onTap: () => context.push('/ideas/${idea.id}')),
            const SizedBox(height: 10),
          ],
        ],
        if (_news.isNotEmpty) ...[
          const SizedBox(height: 6),
          _heading(context, 'اخبار', Icons.newspaper_outlined, _news.length),
          for (final item in _news) ...[
            NewsCard(
                news: item,
                mini: true,
                onTap: () => context.push('/news/${item.id}')),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  Widget _heading(
      BuildContext context, String title, IconData icon, int count) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: c.primary),
          const SizedBox(width: 6),
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(width: 6),
          TagPill(label: '$count', compact: true),
        ],
      ),
    );
  }
}
