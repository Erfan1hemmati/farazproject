import 'package:flutter/widgets.dart';

class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double x3 = 32;
  static const double x4 = 40;

  static const all4 = EdgeInsets.all(4);
  static const all8 = EdgeInsets.all(8);
  static const all12 = EdgeInsets.all(12);
  static const all16 = EdgeInsets.all(16);
  static const all20 = EdgeInsets.all(20);
  static const all24 = EdgeInsets.all(24);
  static const page = EdgeInsets.symmetric(horizontal: 18);
  static const pageH = EdgeInsets.fromLTRB(18, 8, 18, 24);
}

class AppRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 999;

  static const r12 = BorderRadius.all(Radius.circular(sm));
  static const r14 = BorderRadius.all(Radius.circular(14));
  static const r16 = BorderRadius.all(Radius.circular(md));
  static const r22 = BorderRadius.all(Radius.circular(lg));
  static const r28 = BorderRadius.all(Radius.circular(xl));
  static const pillR = BorderRadius.all(Radius.circular(pill));

  static const card = r22;
}

class AppShadows {
  static List<BoxShadow> soft(BuildContext context) => [
        BoxShadow(
          color: const Color(0xFF0B1E46).withValues(alpha: 0.06),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  static List<BoxShadow> floating(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.30),
          blurRadius: 26,
          offset: const Offset(0, 12),
        ),
      ];
}
