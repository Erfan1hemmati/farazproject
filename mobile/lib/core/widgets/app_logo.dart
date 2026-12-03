import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart' show BrandColors;

/// FARAZ brand mark (transparent PNG).
class AppLogo extends StatelessWidget {
  const AppLogo(
      {super.key, this.size = 84, this.glow = true, this.light = false});

  final double size;
  final bool glow;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/logormb.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
      ),
    );
  }
}

class AppWordmark extends StatelessWidget {
  const AppWordmark(
      {super.key, this.compact = false, this.light = false, this.logoSize});

  final bool compact;
  final bool light;
  final double? logoSize;

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.white : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppLogo(
            size: logoSize ?? (compact ? 30 : 42), glow: false, light: light),
        SizedBox(width: compact ? 7 : 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'فراز',
              style: TextStyle(
                fontFamily: 'Yekan',
                fontSize: compact ? 17 : 23,
                fontWeight: FontWeight.w800,
                color: color,
                height: 1.1,
              ),
            ),
            if (!compact)
              Text(
                'FARAZ',
                style: TextStyle(
                  fontFamily: 'Yekan',
                  fontSize: 7.5,
                  letterSpacing: 3.2,
                  fontWeight: FontWeight.w700,
                  color: color?.withValues(alpha: 0.6) ??
                      BrandColors.textSecondary.withValues(alpha: 0.8),
                  height: 1.1,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Animated brand mark used on the splash screen.
class AnimatedLogo extends StatefulWidget {
  const AnimatedLogo({super.key, this.size = 96});
  final double size;

  @override
  State<AnimatedLogo> createState() => _AnimatedLogoState();
}

class _AnimatedLogoState extends State<AnimatedLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    final fade = CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut));
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.72, end: 1).animate(scale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              angle: math.sin(_controller.value * math.pi) * 0.04,
              child: AppLogo(size: widget.size, light: true),
            ),
            const SizedBox(height: 18),
            const Text(
              'فراز',
              style: TextStyle(
                fontFamily: 'Yekan',
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
