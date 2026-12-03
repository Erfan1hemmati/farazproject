import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/persian.dart';
import 'app_image.dart';

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    this.url,
    this.name = '',
    this.size = 46,
    this.ring = false,
    this.onTap,
  });

  final String? url;
  final String name;
  final double size;
  final bool ring;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final child = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring ? 2.4 : 0),
      decoration: ring
          ? BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [c.electric, c.accentBlue]),
            )
          : null,
      child: ClipOval(
        child: url == null || url!.isEmpty
            ? Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [BrandColors.blue, BrandColors.accentBlue]),
                ),
                alignment: Alignment.center,
                child: Text(
                  name.isEmpty ? 'ه' : name.trim().characters.first,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.36,
                    fontFamily: 'Yekan',
                  ),
                ),
              )
            : AppImage(url: url, width: size, height: size),
      ),
    );
    if (onTap == null) return child;
    return GestureDetector(onTap: onTap, child: child);
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    this.color,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = color ?? c.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: AppRadius.r16,
        border: Border.all(color: tint.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: tint, size: 19),
          const SizedBox(height: 6),
          Text(
            faNum(value),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
              fontFamily: 'Yekan',
              height: 1.1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: c.textSecondary,
              fontFamily: 'Yekan',
            ),
          ),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.trailing,
    this.color,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? trailing;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final child = Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: (color ?? c.primary).withValues(alpha: 0.10),
              borderRadius: AppRadius.r12,
            ),
            child: Icon(icon, size: 17, color: color ?? c.primary),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: c.textPrimary,
                fontFamily: 'Yekan',
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (value != null)
            Text(
              value!,
              style: TextStyle(
                  fontSize: 11.5, color: c.textSecondary, fontFamily: 'Yekan'),
            ),
          if (trailing != null) trailing!,
          if (onTap != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(Icons.arrow_forward_ios_rounded,
                  size: 12, color: c.textTertiary),
            ),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(borderRadius: AppRadius.r12, onTap: onTap, child: child);
  }
}

class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.size = 13});
  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, color: BrandColors.warning, size: size + 3),
        const SizedBox(width: 3),
        Text(
          faNum(rating.toStringAsFixed(1)),
          style: TextStyle(
            fontSize: size - 1,
            fontWeight: FontWeight.w700,
            color: context.colors.textSecondary,
            fontFamily: 'Yekan',
          ),
        ),
      ],
    );
  }
}

class LevelBadge extends StatelessWidget {
  const LevelBadge({super.key, required this.level});
  final String level;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: AppRadius.pillR,
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        level,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          fontFamily: 'Yekan',
        ),
      ),
    );
  }
}

void showAppSnack(BuildContext context, String message,
    {bool error = false, bool success = false}) {
  final c = context.colors;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error
                  ? Icons.error_outline_rounded
                  : success
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
              color: error
                  ? c.error
                  : success
                      ? c.success
                      : c.electric,
              size: 19,
            ),
            const SizedBox(width: 9),
            Expanded(child: Text(message)),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
}
