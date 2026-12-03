import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Atmospheric true-black backdrop with soft blue glows.
class ImmersiveBackground extends StatelessWidget {
  const ImmersiveBackground(
      {super.key, required this.child, this.skyline = true});

  final Widget child;
  final bool skyline;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0B0B0D),
            BrandColors.deepBackground,
            Color(0xFF030304)
          ],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -120,
            right: -90,
            child: _Orb(color: BrandColors.blue, size: 320, opacity: 0.30),
          ),
          Positioned(
            top: 120,
            left: -140,
            child:
                _Orb(color: BrandColors.accentBlue, size: 340, opacity: 0.24),
          ),
          Positioned(
            bottom: -140,
            right: 40,
            child: _Orb(color: BrandColors.electric, size: 300, opacity: 0.14),
          ),
          if (skyline)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 230,
              child: IgnorePointer(
                  child: CustomPaint(painter: CitySkylinePainter())),
            ),
          child,
        ],
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.color, required this.size, required this.opacity});
  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0)
          ],
        ),
      ),
    );
  }
}

/// Stylish, lightweight city skyline drawn entirely with vectors.
class CitySkylinePainter extends CustomPainter {
  const CitySkylinePainter(
      {this.seed = 7, this.color = const Color(0xFF0A0A0A)});

  final int seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final w = size.width;
    final h = size.height;
    final base = h;

    // Back skyline
    final back = Paint()..color = color.withValues(alpha: 0.55);
    var x = -20.0;
    while (x < w + 30) {
      final bw = 26 + rnd.nextDouble() * 60;
      final bh = h * (0.22 + rnd.nextDouble() * 0.36);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, base - bh, bw, bh),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(rect, back);
      x += bw + 6 + rnd.nextDouble() * 14;
    }

    // Front skyline with windows
    final front = Paint()..color = color;
    final window = Paint();
    x = -30;
    while (x < w + 40) {
      final bw = 38 + rnd.nextDouble() * 78;
      final bh = h * (0.14 + rnd.nextDouble() * 0.30);
      final top = base - bh;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, top, bw, bh),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(rect, front);

      if (rnd.nextDouble() < 0.22) {
        canvas.drawRect(
            Rect.fromLTWH(
                x + bw / 2 - 1, top - 18 - rnd.nextDouble() * 22, 2, 24),
            back);
      }

      for (var wy = top + 12; wy < base - 10; wy += 15) {
        for (var wx = x + 9; wx < x + bw - 9; wx += 13) {
          if (rnd.nextDouble() < 0.5) {
            final c = rnd.nextDouble();
            final col = c < 0.55
                ? BrandColors.electric
                : c < 0.82
                    ? BrandColors.skyBlue
                    : const Color(0xFFFFC978);
            window.color =
                col.withValues(alpha: 0.24 + rnd.nextDouble() * 0.55);
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromLTWH(wx, wy, 4, 6), const Radius.circular(1)),
              window,
            );
          }
        }
      }
      x += bw + 4 + rnd.nextDouble() * 12;
    }

    // Horizon glow
    final glowRect = Rect.fromLTWH(0, base - 2, w, 60);
    canvas.drawRect(
      glowRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            BrandColors.electric.withValues(alpha: 0.22),
            Colors.transparent
          ],
        ).createShader(glowRect),
    );
  }

  @override
  bool shouldRepaint(covariant CitySkylinePainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.color != color;
}

/// Decorative grid + radial glow used for premium cards.
class GridGlowPainter extends CustomPainter {
  const GridGlowPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    const gap = 34.0;
    for (var x = 0.0; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
