import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';

String? assetFallbackFor(String? url) {
  if (url == null || url.isEmpty) return null;
  final clean = url.split('?').first;
  final name = clean.split('/').last;
  if (name.isEmpty) return null;
  if (name.contains('avatar')) {
    final n = RegExp(r'avatar-(\d+)').firstMatch(name)?.group(1);
    return 'assets/images/avatars/avatar-${n ?? '1'}.png';
  }
  if (name.contains('onboarding')) return 'assets/images/onboarding/$name';
  if (RegExp(r'^(job|course|idea|news|banner|ai-hero)').hasMatch(name)) {
    return 'assets/images/covers/$name';
  }
  return null;
}

String absoluteImageUrl(String? url) {
  if (url == null || url.isEmpty) return '';
  if (url.startsWith('http://') ||
      url.startsWith('https://') ||
      url.startsWith('assets/')) {
    return url;
  }
  if (url.startsWith('/')) return '${AppConfig.staticBaseUrl}$url';
  return url;
}

class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.assetFallback,
    this.placeholderIcon = Icons.image_outlined,
  });

  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final String? assetFallback;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolved = absoluteImageUrl(url);
    final fallback = assetFallback ?? assetFallbackFor(url);
    final br = BorderRadius.circular(radius);

    Widget fallbackWidget() {
      if (fallback != null) {
        return Image.asset(
          fallback,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => _placeholder(c),
        );
      }
      return _placeholder(c);
    }

    Widget placeholder() {
      return Shimmer.fromColors(
        baseColor: c.isDark ? const Color(0xFF16264C) : const Color(0xFFE9EEF9),
        highlightColor:
            c.isDark ? const Color(0xFF223764) : const Color(0xFFF7F9FE),
        child: Container(width: width, height: height, color: c.surfaceAlt),
      );
    }

    final image = resolved.isEmpty || resolved.startsWith('assets/')
        ? (resolved.startsWith('assets/')
            ? Image.asset(resolved,
                width: width,
                height: height,
                fit: fit,
                errorBuilder: (_, __, ___) => fallbackWidget())
            : fallbackWidget())
        : CachedNetworkImage(
            imageUrl: resolved,
            width: width,
            height: height,
            fit: fit,
            fadeInDuration: const Duration(milliseconds: 250),
            placeholder: (_, __) => placeholder(),
            errorWidget: (_, __, ___) => fallbackWidget(),
          );

    if (radius <= 0) return image;
    return ClipRRect(borderRadius: br, child: image);
  }

  Widget _placeholder(AppColorsX c) {
    return Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF16306B), Color(0xFF123A75)],
        ),
      ),
      child: Icon(placeholderIcon,
          color: Colors.white.withValues(alpha: 0.35), size: 30),
    );
  }
}

class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.url,
    this.height = 180,
    this.radius = 22,
    this.child,
    this.overlay = true,
    this.assetFallback,
  });

  final String? url;
  final double height;
  final double radius;
  final Widget? child;
  final bool overlay;
  final String? assetFallback;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AppImage(url: url, assetFallback: assetFallback),
            if (overlay)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      const Color(0xFF03091C).withValues(alpha: 0.72),
                    ],
                    stops: const [0.35, 1],
                  ),
                ),
              ),
            if (child != null) child!,
          ],
        ),
      ),
    );
  }
}
