import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/persian.dart';

class TagPill extends StatelessWidget {
  const TagPill({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.filled = false,
    this.compact = false,
  });

  final String label;
  final Color? color;
  final IconData? icon;
  final bool filled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.primary;
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10, vertical: compact ? 4 : 5),
      decoration: BoxDecoration(
        color: filled ? c : c.withValues(alpha: 0.10),
        borderRadius: AppRadius.pillR,
        border: Border.all(color: c.withValues(alpha: filled ? 0.6 : 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon,
                size: compact ? 11 : 13, color: filled ? Colors.white : c),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              color: filled ? Colors.white : c,
              fontFamily: 'Yekan',
            ),
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.compact = false});

  final String status;
  final bool compact;

  static const _map = {
    'submitted': ('ثبت‌شده', BrandColors.electric),
    'under_review': ('در حال بررسی', BrandColors.warning),
    'referred': ('ارجاع به واحد مربوطه', BrandColors.accentBlue),
    'in_progress': ('در حال پیگیری', BrandColors.blue),
    'resolved': ('حل‌شده', BrandColors.success),
    'rejected': ('رد‌شده', BrandColors.error),
    'open': ('در حال ثبت‌نام', BrandColors.success),
    'closed': ('بسته', BrandColors.textSecondary),
    'upcoming': ('به‌زودی', BrandColors.warning),
    'active': ('فعال', BrandColors.success),
    'pending': ('در انتظار', BrandColors.warning),
    'approved': ('تأیید‌شده', BrandColors.success),
    'accepted': ('پذیرفته‌شده', BrandColors.success),
  };

  @override
  Widget build(BuildContext context) {
    final entry = _map[status.toLowerCase()];
    final label = entry?.$1 ?? status;
    final color = entry?.$2 ?? context.colors.primary;
    return TagPill(label: label, color: color, compact: compact, filled: true);
  }
}

class CountBadge extends StatelessWidget {
  const CountBadge(
      {super.key,
      required this.count,
      this.icon = Icons.remove_red_eye_outlined});
  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c.textTertiary),
        const SizedBox(width: 4),
        Text(
          faNum(count),
          style: TextStyle(
              fontSize: 11.5, color: c.textTertiary, fontFamily: 'Yekan'),
        ),
      ],
    );
  }
}

class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: padding,
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final label = categories[index];
          final active = label == selected;
          return GestureDetector(
            onTap: () => onSelected(label),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
              decoration: BoxDecoration(
                gradient: active
                    ? LinearGradient(colors: [c.primary, c.accentBlue])
                    : null,
                color: active ? null : c.surface,
                borderRadius: AppRadius.pillR,
                border:
                    Border.all(color: active ? Colors.transparent : c.border),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: c.primary.withValues(alpha: 0.28),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? Colors.white : c.textSecondary,
                  fontFamily: 'Yekan',
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
