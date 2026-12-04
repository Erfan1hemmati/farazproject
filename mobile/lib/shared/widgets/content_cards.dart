import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/surfaces.dart';
import '../models/models.dart';

class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
    required this.job,
    this.onTap,
    this.onBookmark,
    this.compact = false,
  });

  final JobModel job;
  final VoidCallback? onTap;
  final VoidCallback? onBookmark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (compact) {
      return AppCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.lg)),
                  child: AppImage(
                      url: job.coverImageUrl,
                      height: 100,
                      width: double.infinity),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: _logo(context, size: 34),
                ),
                Positioned(
                  top: 6,
                  left: 6,
                  child: _bookmark(context, compact: true),
                ),
                Positioned(
                  bottom: 8,
                  right: 10,
                  child: TagPill(
                      label: job.employmentType,
                      color: Colors.white,
                      filled: false,
                      compact: true),
                ),
                if (job.sourceName.isNotEmpty)
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.48),
                        borderRadius: AppRadius.pillR,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18)),
                      ),
                      child: Text(
                        job.sourceName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontFamily: 'Yekan',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    job.companyName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        color: c.textTertiary,
                        fontFamily: 'Yekan'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.place_outlined,
                          size: 13, color: c.textTertiary),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          job.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 10.5,
                              color: c.textTertiary,
                              fontFamily: 'Yekan'),
                        ),
                      ),
                      Text(
                        job.salary,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: c.success,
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
      );
    }

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _logo(context, size: 46),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      job.companyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                  ],
                ),
              ),
              _bookmark(context),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TagPill(
                  label: job.location,
                  icon: Icons.place_outlined,
                  compact: true),
              TagPill(
                  label: job.employmentType,
                  icon: Icons.schedule_rounded,
                  compact: true),
              if (job.experienceLevel.isNotEmpty)
                TagPill(
                    label: job.experienceLevel,
                    icon: Icons.workspace_premium_outlined,
                    compact: true),
              if (job.remote)
                TagPill(
                    label: 'دورکاری',
                    icon: Icons.laptop_mac_rounded,
                    compact: true),
              if (job.sourceName.isNotEmpty)
                TagPill(
                  label: job.sourceName,
                  icon: Icons.public_rounded,
                  color: c.accentBlue,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: c.divider, height: 1),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.payments_outlined, size: 15, color: c.success),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        job.salary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: c.success,
                          fontFamily: 'Yekan',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                relativeFa(job.createdAt),
                style: TextStyle(
                    fontSize: 10.5, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _logo(BuildContext context, {required double size}) {
    final c = context.colors;
    if (job.companyLogoUrl != null && job.companyLogoUrl!.isNotEmpty) {
      return AppImage(
          url: job.companyLogoUrl, width: size, height: size, radius: 12);
    }
    return GradientIcon(
      icon: Icons.business_center_rounded,
      colors: [c.primary, c.accentBlue],
      size: size,
      iconSize: size * 0.45,
      radius: size * 0.28,
    );
  }

  Widget _bookmark(BuildContext context, {bool compact = false}) {
    final c = context.colors;
    return InkWell(
      borderRadius: AppRadius.pillR,
      onTap: onBookmark,
      child: Container(
        padding: EdgeInsets.all(compact ? 5 : 7),
        decoration: BoxDecoration(
          color: compact
              ? const Color(0x66000000)
              : c.surfaceAlt.withValues(alpha: c.isDark ? 0.8 : 1),
          borderRadius: AppRadius.r12,
        ),
        child: Icon(
          job.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          size: compact ? 16 : 18,
          color: job.isSaved
              ? c.primary
              : (compact ? Colors.white : c.textTertiary),
        ),
      ),
    );
  }
}

class CourseCard extends StatelessWidget {
  const CourseCard({
    super.key,
    required this.course,
    this.onTap,
    this.compact = false,
  });

  final CourseModel course;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (compact) {
      return AppCard(
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Row(
          children: [
            Stack(
              children: [
                AppImage(
                    url: course.coverImageUrl,
                    width: 88,
                    height: 88,
                    radius: 14),
                Positioned(
                  bottom: 6,
                  right: 6,
                  child: LevelBadge(level: course.level),
                ),
              ],
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    course.instructor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        color: c.textTertiary,
                        fontFamily: 'Yekan'),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      RatingStars(rating: course.rating),
                      const SizedBox(width: 6),
                      Icon(Icons.menu_book_rounded,
                          size: 11, color: c.textTertiary),
                      const SizedBox(width: 2),
                      Text(
                        '${faNum(course.lessons.length)} درس',
                        style: TextStyle(
                            fontSize: 9.5,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                      const Spacer(),
                      Icon(Icons.schedule_rounded,
                          size: 12, color: c.textTertiary),
                      const SizedBox(width: 3),
                      Text(
                        durationFa(course.durationMinutes),
                        style: TextStyle(
                            fontSize: 10,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg)),
                child: AppImage(
                    url: course.coverImageUrl,
                    height: 118,
                    width: double.infinity),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: TagPill(
                  label: course.category,
                  color: Colors.white,
                  compact: true,
                  filled: false,
                ),
              ),
              if (course.enrolled)
                Positioned(
                  top: 9,
                  left: 9,
                  child: TagPill(
                      label: 'ثبت‌نام‌شده',
                      color: c.success,
                      compact: true,
                      filled: true),
                ),
              Positioned(
                bottom: 9,
                right: 9,
                child: LevelBadge(level: course.level),
              ),
              Positioned(
                bottom: 9,
                left: 9,
                child: TagPill(
                  label: course.isFree || course.priceToman <= 0
                      ? 'رایگان'
                      : '${faNum(course.priceToman)} تومان',
                  color: course.isFree ? c.success : c.primary,
                  compact: true,
                  filled: true,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 5),
                Text(
                  course.instructor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10.5,
                      color: c.textTertiary,
                      fontFamily: 'Yekan'),
                ),
                const SizedBox(height: 8),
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
                          fontSize: 9.5,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                    const Spacer(),
                    Icon(Icons.schedule_rounded,
                        size: 12, color: c.textTertiary),
                    const SizedBox(width: 2),
                    Text(
                      durationFa(course.durationMinutes),
                      style: TextStyle(
                          fontSize: 9.5,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                  ],
                ),
                if (course.enrolled && course.progress > 0) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: AppRadius.pillR,
                    child: LinearProgressIndicator(
                      value: course.progress / 100,
                      minHeight: 5,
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

class NewsCard extends StatelessWidget {
  const NewsCard(
      {super.key, required this.news, this.onTap, this.mini = false});

  final NewsModel news;
  final VoidCallback? onTap;
  final bool mini;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (mini) {
      return AppCard(
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Row(
          children: [
            AppImage(
                url: news.coverImageUrl, width: 96, height: 78, radius: 14),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TagPill(label: news.category, compact: true),
                      const Spacer(),
                      Text(
                        relativeFa(news.publishedAt),
                        style: TextStyle(
                            fontSize: 9.5,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    news.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          news.sourceName.isEmpty ? 'فراز' : news.sourceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            color: c.primary,
                            fontFamily: 'Yekan',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(
                            color: c.textTertiary, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        readingTime(news.readingMinutes),
                        style: TextStyle(
                            fontSize: 9.5,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg)),
                child: AppImage(
                    url: news.coverImageUrl,
                    height: 160,
                    width: double.infinity),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: TagPill(
                    label: news.category,
                    color: Colors.white,
                    compact: true,
                    filled: true),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  news.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(height: 1.55),
                ),
                const SizedBox(height: 6),
                Text(
                  news.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Text(
                      relativeFa(news.publishedAt),
                      style: TextStyle(
                          fontSize: 10,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                    const SizedBox(width: 8),
                    Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(
                            color: c.textTertiary, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(
                      readingTime(news.readingMinutes),
                      style: TextStyle(
                          fontSize: 10,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        news.sourceName.isEmpty ? 'فراز' : news.sourceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: c.primary,
                          fontFamily: 'Yekan',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class IdeaCard extends StatelessWidget {
  const IdeaCard(
      {super.key,
      required this.idea,
      this.onTap,
      this.onLike,
      this.showCover = true});
  final IdeaModel idea;
  final VoidCallback? onTap;
  final VoidCallback? onLike;
  final bool showCover;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(
                  url: idea.author.avatarUrl, name: idea.author.name, size: 34),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      idea.author.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                        fontFamily: 'Yekan',
                      ),
                    ),
                    Text(
                      idea.city.isNotEmpty ? idea.city : 'فراز',
                      style: TextStyle(
                          fontSize: 9.5,
                          color: c.textTertiary,
                          fontFamily: 'Yekan'),
                    ),
                  ],
                ),
              ),
              TagPill(label: idea.category, compact: true),
            ],
          ),
          const SizedBox(height: 11),
          if (showCover && idea.coverImageUrl != null) ...[
            AppImage(url: idea.coverImageUrl, height: 120, radius: 14),
            const SizedBox(height: 11),
          ],
          Text(
            idea.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style:
                Theme.of(context).textTheme.titleMedium?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 5),
          Text(
            idea.summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.7),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              InkWell(
                borderRadius: AppRadius.pillR,
                onTap: onLike,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        idea.liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 17,
                        color: idea.liked ? c.error : c.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        faNum(idea.likeCount),
                        style: TextStyle(
                            fontSize: 11,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(Icons.chat_bubble_outline_rounded,
                  size: 15, color: c.textTertiary),
              const SizedBox(width: 4),
              Text(
                faNum(idea.commentCount),
                style: TextStyle(
                    fontSize: 11, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
              const Spacer(),
              if (idea.collaborationOpen)
                TagPill(label: 'آماده همکاری', color: c.success, compact: true),
              const SizedBox(width: 6),
              Text(
                relativeFa(idea.createdAt),
                style: TextStyle(
                    fontSize: 9.5, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
