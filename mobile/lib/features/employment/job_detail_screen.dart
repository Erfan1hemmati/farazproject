import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/url_launcher_utils.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/expandable_text.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/jobs_providers.dart';

class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  bool _applying = false;

  Future<void> _toggleSave(JobModel job) async {
    try {
      final saved =
          await ref.read(catalogRepositoryProvider).toggleJobBookmark(job.id);
      if (!mounted) return;
      ref.invalidate(jobDetailProvider(widget.id));
      showAppSnack(context, saved ? 'فرصت ذخیره شد.' : 'از ذخیره‌ها حذف شد.',
          success: saved);
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'عملیات ناموفق بود.',
          error: true);
    }
  }

  Future<void> _openSource(JobModel job) async {
    final url = job.sourceUrl;
    if (url == null || url.isEmpty) {
      showAppSnack(context, 'لینک منبع برای این فرصت ثبت نشده است.',
          error: true);
      return;
    }
    final opened = await openExternalUrl(url);
    if (!opened && mounted) {
      showAppSnack(context, 'باز کردن لینک منبع ممکن نشد.', error: true);
    }
  }

  Future<void> _openApplySheet(JobModel job) async {
    final letter = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final c = sheetContext.colors;
        return Padding(
          padding: EdgeInsets.fromLTRB(
              20, 4, 20, 20 + MediaQuery.of(sheetContext).viewInsets.bottom),
          child: StatefulBuilder(
            builder: (context, setSheet) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ارسال درخواست همکاری',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'درخواست تو برای «${job.title}» در ${job.companyName} ارسال می‌شود.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: letter,
                  label: 'متن معرفی (اختیاری)',
                  hint: 'چرا برای این موقعیت مناسب هستی؟',
                  maxLines: 4,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.07),
                    borderRadius: AppRadius.r12,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 16, color: c.primary),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'پروفایل و اطلاعات تماس تو به‌صورت امن برای کارفرما ارسال می‌شود.',
                          style: TextStyle(
                              fontSize: 10.5,
                              height: 1.7,
                              color: c.textSecondary,
                              fontFamily: 'Yekan'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'ارسال درخواست',
                  loading: _applying,
                  onPressed: _applying
                      ? null
                      : () async {
                          setSheet(() => _applying = true);
                          try {
                            await ref.read(catalogRepositoryProvider).applyJob(
                                  job.id,
                                  coverLetter: letter.text.trim(),
                                );
                            if (!sheetContext.mounted) return;
                            ref.invalidate(jobDetailProvider(widget.id));
                            Navigator.pop(sheetContext);
                            if (mounted) {
                              showAppSnack(this.context,
                                  'درخواست همکاری با موفقیت ارسال شد.',
                                  success: true);
                            }
                          } catch (e) {
                            setSheet(() => _applying = false);
                            if (!sheetContext.mounted) return;
                            showAppSnack(
                              sheetContext,
                              e is ApiException
                                  ? e.message
                                  : 'ارسال درخواست ناموفق بود.',
                              error: true,
                            );
                          }
                        },
                ),
              ],
            ),
          ),
        );
      },
    );
    letter.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(jobDetailProvider(widget.id));
    final c = context.colors;
    return async.when(
      loading: () =>
          const SimplePageScaffold(title: 'فرصت شغلی', child: AppLoader()),
      error: (e, _) => SimplePageScaffold(
        title: 'فرصت شغلی',
        child: ErrorState(
          message: e is ApiException ? e.message : e.toString(),
          onRetry: () => ref.invalidate(jobDetailProvider(widget.id)),
        ),
      ),
      data: (job) {
        return DetailScaffold(
          title: job.title,
          expandedHeight: 80,
          coverUrl: null,
          actions: [
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: IconButton(
                onPressed: () => _toggleSave(job),
                icon: Icon(
                  job.isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: c.primary,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: c.isDark
                      ? Colors.black.withValues(alpha: 0.35)
                      : Colors.white,
                  side: BorderSide(color: c.border),
                ),
              ),
            ),
          ],
          bottomBar: Row(
            children: [
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: job.isExternal
                      ? 'مشاهده و ارسال رزومه در منبع اصلی'
                      : (job.hasApplied
                          ? 'درخواست ارسال شد'
                          : 'ارسال درخواست همکاری'),
                  icon: job.isExternal
                      ? Icons.open_in_new_rounded
                      : (job.hasApplied
                          ? Icons.check_circle_rounded
                          : Icons.send_rounded),
                  onPressed: job.isExternal
                      ? () => _openSource(job)
                      : (job.hasApplied || _applying
                          ? null
                          : () => _openApplySheet(job)),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                onPressed: () => _toggleSave(job),
                icon: Icon(
                  job.isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: c.surfaceAlt,
                  foregroundColor: c.primary,
                  minimumSize: const Size(52, 52),
                  shape:
                      const RoundedRectangleBorder(borderRadius: AppRadius.r16),
                ),
              ),
            ],
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (job.companyLogoUrl != null &&
                            job.companyLogoUrl!.isNotEmpty)
                          AppImage(
                            url: job.companyLogoUrl,
                            width: 54,
                            height: 54,
                            radius: 16,
                          )
                        else
                          GradientIcon(
                            icon: Icons.business_center_rounded,
                            colors: [c.primary, c.accentBlue],
                            size: 54,
                            radius: 16,
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(job.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall),
                              const SizedBox(height: 4),
                              Text(job.companyName,
                                  style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        TagPill(
                            label: job.category, icon: Icons.category_outlined),
                        TagPill(
                            label: job.location, icon: Icons.place_outlined),
                        TagPill(
                            label: job.employmentType,
                            icon: Icons.schedule_rounded),
                        if (job.remote)
                          TagPill(
                              label: 'دورکاری',
                              icon: Icons.laptop_mac_rounded,
                              color: c.success),
                        if (job.sourceName.isNotEmpty)
                          TagPill(
                              label: job.sourceName,
                              icon: Icons.public_rounded,
                              color: c.accentBlue),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: AppRadius.r16,
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          _stat(context, 'حقوق', job.salary,
                              Icons.payments_outlined, c.success),
                          _divider(c),
                          _stat(
                              context,
                              'سطح',
                              job.experienceLevel.isEmpty
                                  ? '—'
                                  : job.experienceLevel,
                              Icons.workspace_premium_outlined,
                              c.accentBlue),
                          _divider(c),
                          _stat(
                              context,
                              'مهلت',
                              job.deadline == null
                                  ? '—'
                                  : jalaliDate(job.deadline),
                              Icons.event_outlined,
                              c.warning),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    ContentSection(
                      title: 'درباره فرصت',
                      icon: Icons.article_outlined,
                      child: ExpandableText(
                        tidyBodyText(job.description.isEmpty
                            ? 'توضیحی ثبت نشده است.'
                            : job.description),
                        collapsedLines: 6,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    if (job.responsibilities.isNotEmpty)
                      ContentSection(
                        title: 'شرح وظایف',
                        icon: Icons.list_alt_rounded,
                        child: BulletList(items: job.responsibilities),
                      ),
                    if (job.requirements.isNotEmpty)
                      ContentSection(
                        title: 'نیازمندی‌ها',
                        icon: Icons.rule_rounded,
                        child: BulletList(
                            items: job.requirements,
                            icon: Icons.check_circle_outline_rounded),
                      ),
                    if (job.benefits.isNotEmpty)
                      ContentSection(
                        title: 'مزایا',
                        icon: Icons.card_giftcard_rounded,
                        child: BulletList(items: job.benefits),
                      ),
                    if (job.companyAbout.isNotEmpty) ...[
                      Text('درباره شرکت',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 7),
                      AppCard(
                        child: Row(
                          children: [
                            GradientIcon(
                              icon: Icons.apartment_rounded,
                              colors: [c.electric, c.primary],
                              size: 44,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(job.companyName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall),
                                  const SizedBox(height: 3),
                                  ExpandableText(
                                    tidyBodyText(job.companyAbout),
                                    collapsedLines: 4,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (job.isExternal) ...[
                      const SizedBox(height: 16),
                      AppCard(
                        onTap: () => _openSource(job),
                        child: Row(
                          children: [
                            GradientIcon(
                              icon: Icons.public_rounded,
                              colors: [c.primary, c.accentBlue],
                              size: 44,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'منبع این فرصت: ${job.sourceName}',
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'توضیحات کامل و ارسال رزومه در سایت منبع اصلی انجام می‌شود.',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.open_in_new_rounded,
                                size: 18, color: c.primary),
                          ],
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        Icon(Icons.people_outline_rounded,
                            size: 15, color: c.textTertiary),
                        const SizedBox(width: 5),
                        Text(
                          '${faNum(job.applicantCount)} نفر تاکنون درخواست داده‌اند',
                          style: TextStyle(
                              fontSize: 11,
                              color: c.textTertiary,
                              fontFamily: 'Yekan'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _stat(BuildContext context, String label, String value, IconData icon,
      Color color) {
    final c = context.colors;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
                fontFamily: 'Yekan'),
          ),
          Text(label,
              style: TextStyle(
                  fontSize: 9, color: c.textTertiary, fontFamily: 'Yekan')),
        ],
      ),
    );
  }

  Widget _divider(AppColorsX c) =>
      Container(width: 1, height: 34, color: c.divider);
}
