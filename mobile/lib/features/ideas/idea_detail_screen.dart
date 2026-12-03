import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/ideas_providers.dart';

class IdeaDetailScreen extends ConsumerStatefulWidget {
  const IdeaDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<IdeaDetailScreen> createState() => _IdeaDetailScreenState();
}

class _IdeaDetailScreenState extends ConsumerState<IdeaDetailScreen> {
  final _comment = TextEditingController();
  bool _sendingComment = false;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _like(IdeaModel idea) async {
    try {
      await ref.read(catalogRepositoryProvider).toggleIdeaLike(idea.id);
      ref.invalidate(ideaDetailProvider(widget.id));
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'عملیات ناموفق بود.',
          error: true);
    }
  }

  Future<void> _save(IdeaModel idea) async {
    try {
      final saved =
          await ref.read(catalogRepositoryProvider).toggleIdeaBookmark(idea.id);
      if (!mounted) return;
      showAppSnack(context, saved ? 'ایده ذخیره شد.' : 'از ذخیره‌ها حذف شد.',
          success: saved);
      ref.invalidate(ideaDetailProvider(widget.id));
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'عملیات ناموفق بود.',
          error: true);
    }
  }

  Future<void> _collaborate(IdeaModel idea) async {
    final message = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 4, 20, 20 + MediaQuery.of(sheetContext).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (context, setSheet) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('درخواست همکاری',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'برای همکاری روی «${idea.title}» یک پیام کوتاه برای صاحب ایده بفرست.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: message,
                label: 'پیام تو',
                hint: 'چطور می‌تونی به این ایده کمک کنی؟',
                maxLines: 4,
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'ارسال درخواست',
                loading: _busy,
                onPressed: _busy
                    ? null
                    : () async {
                        setSheet(() => _busy = true);
                        try {
                          await ref.read(catalogRepositoryProvider).collaborate(
                                idea.id,
                                message: message.text.trim(),
                              );
                          if (!sheetContext.mounted) return;
                          Navigator.pop(sheetContext);
                          if (mounted) {
                            showAppSnack(
                                this.context, 'درخواست همکاری ارسال شد.',
                                success: true);
                          }
                        } catch (e) {
                          setSheet(() => _busy = false);
                          if (!sheetContext.mounted) return;
                          showAppSnack(
                              sheetContext,
                              e is ApiException
                                  ? e.message
                                  : 'ارسال درخواست ناموفق بود.',
                              error: true);
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
    message.dispose();
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    setState(() => _sendingComment = true);
    try {
      await ref.read(catalogRepositoryProvider).commentIdea(widget.id, text);
      _comment.clear();
      ref.invalidate(ideaDetailProvider(widget.id));
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'ثبت نظر ناموفق بود.',
          error: true);
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ideaDetailProvider(widget.id));
    final c = context.colors;
    return async.when(
      loading: () =>
          const SimplePageScaffold(title: 'ایده', child: AppLoader()),
      error: (e, _) => SimplePageScaffold(
        title: 'ایده',
        child: ErrorState(
          message: e is ApiException ? e.message : e.toString(),
          onRetry: () => ref.invalidate(ideaDetailProvider(widget.id)),
        ),
      ),
      data: (idea) => DetailScaffold(
        title: idea.title,
        expandedHeight: idea.coverImageUrl == null ? 80 : 230,
        coverUrl: idea.coverImageUrl == null
            ? null
            : absoluteImageUrl(idea.coverImageUrl),
        bottomBar: Row(
          children: [
            Expanded(
              child: PrimaryButton(
                label: idea.collaborationOpen
                    ? 'درخواست همکاری'
                    : 'همکاری بسته است',
                icon: Icons.handshake_outlined,
                onPressed:
                    idea.collaborationOpen ? () => _collaborate(idea) : null,
              ),
            ),
            const SizedBox(width: 8),
            _ActionButton(
              icon: idea.liked
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: idea.liked ? c.error : c.textSecondary,
              label: faNum(idea.likeCount),
              onTap: () => _like(idea),
            ),
            const SizedBox(width: 8),
            _ActionButton(
              icon: idea.saved
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: idea.saved ? c.primary : c.textSecondary,
              onTap: () => _save(idea),
            ),
          ],
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppAvatar(
                          url: idea.author.avatarUrl,
                          name: idea.author.name,
                          size: 40,
                          ring: true),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              idea.author.name,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                                fontFamily: 'Yekan',
                              ),
                            ),
                            Text(
                              '${idea.city} • ${relativeFa(idea.createdAt)}',
                              style: TextStyle(
                                  fontSize: 9.5,
                                  color: c.textTertiary,
                                  fontFamily: 'Yekan'),
                            ),
                          ],
                        ),
                      ),
                      TagPill(
                          label: idea.category, icon: Icons.category_outlined),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(idea.title,
                      style: Theme.of(context).textTheme.headlineSmall),
                  if (idea.summary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(idea.summary,
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      if (idea.collaborationOpen)
                        TagPill(
                            label: 'آماده همکاری',
                            icon: Icons.handshake_outlined,
                            color: c.success),
                      TagPill(
                          label: '${faNum(idea.commentCount)} نظر',
                          icon: Icons.chat_bubble_outline_rounded),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (idea.description.isNotEmpty)
                    ContentSection(
                      title: 'معرفی ایده',
                      icon: Icons.article_outlined,
                      child: Text(idea.description,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ),
                  ContentSection(
                    title: 'مسئله',
                    icon: Icons.report_problem_outlined,
                    child: _textBlock(context, idea.problem),
                  ),
                  ContentSection(
                    title: 'راهکار پیشنهادی',
                    icon: Icons.lightbulb_outline_rounded,
                    child: _textBlock(context, idea.solution),
                  ),
                  ContentSection(
                    title: 'تأثیر و مزایا',
                    icon: Icons.trending_up_rounded,
                    child: _textBlock(context, idea.impact),
                  ),
                  ContentSection(
                    title: 'منابع مورد نیاز',
                    icon: Icons.inventory_2_outlined,
                    child: _textBlock(context, idea.resources),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text('نظرات',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(width: 6),
                      TagPill(label: faNum(idea.commentCount), compact: true),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (idea.comments.isEmpty)
                    AppCard(
                      child: Row(
                        children: [
                          Icon(Icons.forum_outlined,
                              size: 19, color: c.textTertiary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'هنوز نظری ثبت نشده. اولین نظر را تو بنویس.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: idea.comments
                          .map((comment) => _CommentTile(comment: comment))
                          .toList(),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      AppAvatar(name: 'من', size: 34),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppTextField(
                          controller: _comment,
                          hint: 'نظرت را درباره این ایده بنویس...',
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: _sendingComment ? null : _sendComment,
                        icon: _sendingComment
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send_rounded, size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: c.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(44, 44),
                          shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.r12),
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

  Widget _textBlock(BuildContext context, String text) {
    if (text.trim().isEmpty) {
      return Text('اطلاعاتی ثبت نشده است.',
          style: Theme.of(context).textTheme.bodySmall);
    }
    return Text(text, style: Theme.of(context).textTheme.bodyMedium);
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment});
  final IdeaComment comment;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AppCard(
        padding: const EdgeInsets.all(11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppAvatar(
                url: comment.authorAvatarUrl,
                name: comment.authorName,
                size: 32),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        comment.authorName,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                          fontFamily: 'Yekan',
                        ),
                      ),
                      const Spacer(),
                      Text(
                        relativeFa(comment.createdAt),
                        style: TextStyle(
                            fontSize: 9,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    comment.content,
                    style: TextStyle(
                        fontSize: 11.5,
                        height: 1.8,
                        color: c.textSecondary,
                        fontFamily: 'Yekan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton(
      {required this.icon,
      required this.color,
      required this.onTap,
      this.label});
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: AppRadius.r16,
      onTap: onTap,
      child: Container(
        height: 52,
        padding: EdgeInsets.symmetric(horizontal: label == null ? 14 : 10),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: AppRadius.r16,
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(label!,
                  style: TextStyle(
                      fontSize: 11, color: color, fontFamily: 'Yekan')),
            ],
          ],
        ),
      ),
    );
  }
}
