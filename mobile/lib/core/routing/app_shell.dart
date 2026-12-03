import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _items = <_NavSpec>[
    _NavSpec(
        icon: Icons.home_outlined, active: Icons.home_rounded, label: 'خانه'),
    _NavSpec(
        icon: Icons.location_city_outlined,
        active: Icons.location_city_rounded,
        label: 'شهر من'),
    _NavSpec(
        icon: Icons.auto_awesome_outlined,
        active: Icons.auto_awesome,
        label: 'AI',
        accent: true),
    _NavSpec(
        icon: Icons.person_outline_rounded,
        active: Icons.person_rounded,
        label: 'پروفایل'),
  ];

  void _onTap(int index) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(index,
        initialLocation: index == navigationShell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(
            16, 0, 16, bottomInset > 0 ? bottomInset * 0.55 : 10),
        child: Container(
          decoration: BoxDecoration(
            color: c.isDark
                ? const Color(0xF20A0A0A)
                : Colors.white.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
                color:
                    c.isDark ? Colors.white.withValues(alpha: 0.08) : c.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: c.isDark ? 0.7 : 0.12),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
              if (!c.isDark)
                BoxShadow(
                  color: c.primary.withValues(alpha: 0.06),
                  blurRadius: 22,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Material(
              color: Colors.transparent,
              child: SizedBox(
                height: 74,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(
                          child: _NavItem(
                            spec: _items[i],
                            selected: navigationShell.currentIndex == i,
                            onTap: () => _onTap(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavSpec {
  const _NavSpec({
    required this.icon,
    required this.active,
    required this.label,
    this.accent = false,
  });

  final IconData icon;
  final IconData active;
  final String label;
  final bool accent;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final _NavSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = spec.accent;
    final softAccent = accent && !selected;

    final gradientColors = selected || accent
        ? accent
            ? const [
                BrandColors.electric,
                BrandColors.blue,
                BrandColors.accentBlue
              ]
            : [c.primary, c.accentBlue]
        : const [Colors.transparent, Colors.transparent];

    final iconColor = selected
        ? Colors.white
        : softAccent
            ? c.electric
            : c.textTertiary;

    final labelColor = selected
        ? c.primary
        : accent
            ? c.electric
            : c.textTertiary;

    return InkWell(
      borderRadius: AppRadius.r22,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            width: selected ? 46 : 40,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: softAccent
                    ? [
                        BrandColors.electric.withValues(alpha: 0.14),
                        BrandColors.accentBlue.withValues(alpha: 0.14),
                      ]
                    : gradientColors,
              ),
              borderRadius: AppRadius.pillR,
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: gradientColors.last.withValues(alpha: 0.34),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                selected ? spec.active : spec.icon,
                key: ValueKey(selected),
                size: 21,
                color: iconColor,
              ),
            ),
          ),
          const SizedBox(height: 3),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontFamily: 'Yekan',
              fontSize: 9.5,
              height: 1.2,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: labelColor,
            ),
            child: Text(spec.label),
          ),
        ],
      ),
    );
  }
}
