import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'buttons.dart';
import 'surfaces.dart';

class AppLoader extends StatelessWidget {
  const AppLoader({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 2.6),
          ),
          if (message != null) ...[
            const SizedBox(height: 14),
            Text(message!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class ShimmerBox extends StatelessWidget {
  const ShimmerBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Shimmer.fromColors(
      baseColor: c.isDark ? const Color(0xFF16264C) : const Color(0xFFE9EEF9),
      highlightColor:
          c.isDark ? const Color(0xFF223764) : const Color(0xFFF7F9FE),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class CardListSkeleton extends StatelessWidget {
  const CardListSkeleton(
      {super.key, this.count = 4, this.padding = AppSpacing.page});

  final int count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => AppCard(
        child: Row(
          children: [
            const ShimmerBox(width: 64, height: 64, radius: 16),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  ShimmerBox(width: 160, height: 14),
                  SizedBox(height: 9),
                  ShimmerBox(width: 110, height: 11),
                  SizedBox(height: 7),
                  ShimmerBox(width: 80, height: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const ShimmerBox(width: 190, height: 22),
        const SizedBox(height: 10),
        const ShimmerBox(width: 240, height: 12),
        const SizedBox(height: 20),
        const ShimmerBox(height: 172, radius: 22),
        const SizedBox(height: 20),
        const ShimmerBox(height: 52, radius: 16),
        const SizedBox(height: 20),
        Row(
          children: const [
            Expanded(child: ShimmerBox(height: 116, radius: 22)),
            SizedBox(width: 12),
            Expanded(child: ShimmerBox(height: 116, radius: 22)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: const [
            Expanded(child: ShimmerBox(height: 116, radius: 22)),
            SizedBox(width: 12),
            Expanded(child: ShimmerBox(height: 116, radius: 22)),
          ],
        ),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_rounded,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? 20 : 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 64 : 82,
              height: compact ? 64 : 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    c.primary.withValues(alpha: 0.14),
                    c.accentBlue.withValues(alpha: 0.10),
                  ],
                ),
                border: Border.all(color: c.border),
              ),
              child: Icon(icon, size: compact ? 28 : 36, color: c.primary),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: 200,
                child: PrimaryButton(
                    label: actionLabel!, onPressed: onAction, height: 46),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'مشکلی پیش آمد',
    this.message = 'اتصال به سرور برقرار نشد. لطفاً دوباره تلاش کن.',
    this.onRetry,
    this.compact = false,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      title: title,
      message: message,
      icon: Icons.wifi_off_rounded,
      actionLabel: onRetry == null ? null : 'تلاش دوباره',
      onAction: onRetry,
      compact: compact,
    );
  }
}

class InlineMessage extends StatelessWidget {
  const InlineMessage({
    super.key,
    required this.message,
    this.type = InlineMessageType.info,
    this.onAction,
    this.actionLabel,
  });

  final String message;
  final InlineMessageType type;
  final VoidCallback? onAction;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (color, icon) = switch (type) {
      InlineMessageType.info => (c.primary, Icons.info_outline_rounded),
      InlineMessageType.success => (
          c.success,
          Icons.check_circle_outline_rounded
        ),
      InlineMessageType.warning => (c.warning, Icons.warning_amber_rounded),
      InlineMessageType.error => (c.error, Icons.error_outline_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: AppRadius.r16,
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: 'Yekan',
                fontSize: 12.5,
                height: 1.6,
                color: c.textPrimary,
              ),
            ),
          ),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel ?? 'بیشتر',
                  style: TextStyle(color: color, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

enum InlineMessageType { info, success, warning, error }
