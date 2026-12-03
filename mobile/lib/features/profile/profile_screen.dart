import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/home_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('خروج از حساب'),
        content: const Text('آیا مطمئنی می‌خواهی از حساب کاربری خارج شوی؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('انصراف')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style:
                FilledButton.styleFrom(backgroundColor: context.colors.error),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(authControllerProvider.notifier).logout();
  }

  void _themeSheet(BuildContext context, WidgetRef ref) {
    final current = ref.read(themeControllerProvider);
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 4, 20, 20 + MediaQuery.of(context).padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('حالت نمایش', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final (mode, label, icon) in [
              (
                ThemeMode.system,
                'هماهنگ با سیستم',
                Icons.brightness_auto_rounded
              ),
              (ThemeMode.light, 'روشن', Icons.light_mode_rounded),
              (ThemeMode.dark, 'تیره', Icons.dark_mode_rounded),
            ])
              ListTile(
                onTap: () {
                  ref.read(themeControllerProvider.notifier).setMode(mode);
                  Navigator.pop(context);
                },
                leading: Icon(icon,
                    color: current == mode ? context.colors.primary : null),
                title:
                    Text(label, style: Theme.of(context).textTheme.titleSmall),
                trailing: current == mode
                    ? Icon(Icons.check_circle_rounded,
                        color: context.colors.primary)
                    : null,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final c = context.colors;
    final stats = user?.stats ?? const {};
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(authControllerProvider.notifier).refreshUser();
            ref.invalidate(unreadCountProvider);
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: 116),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Row(
                  children: [
                    const AppWordmark(compact: true),
                    const Spacer(),
                    IconCircleButton(
                      icon: Icons.notifications_none_rounded,
                      badge: unread,
                      size: 40,
                      onPressed: () => context.push('/notifications'),
                    ),
                    const SizedBox(width: 8),
                    IconCircleButton(
                      icon: Icons.settings_outlined,
                      size: 40,
                      onPressed: () => context.push('/profile/settings'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: AppSpacing.page,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color(0xFF0A1A33),
                        Color(0xFF164B9E),
                        Color(0xFF246BFE)
                      ],
                    ),
                    borderRadius: AppRadius.r28,
                    boxShadow: [
                      BoxShadow(
                        color: BrandColors.blue.withValues(alpha: 0.25),
                        blurRadius: 26,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          AppAvatar(
                            url: user?.avatarUrl,
                            name: user?.fullName ?? 'فراز',
                            size: 66,
                            ring: true,
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        user?.fullName.isEmpty ?? true
                                            ? 'کاربر فراز'
                                            : user!.fullName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          fontFamily: 'Yekan',
                                        ),
                                      ),
                                    ),
                                    if (user?.verified ?? false) ...[
                                      const SizedBox(width: 5),
                                      const Icon(Icons.verified_rounded,
                                          color: BrandColors.electric,
                                          size: 17),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.place_outlined,
                                        size: 13, color: Colors.white70),
                                    const SizedBox(width: 3),
                                    Text(
                                      user?.city.isNotEmpty ?? false
                                          ? user!.city
                                          : 'ایران',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10.5,
                                        fontFamily: 'Yekan',
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                        borderRadius: AppRadius.pillR,
                                      ),
                                      child: Text(
                                        user?.role == 'user'
                                            ? 'عضو فراز'
                                            : 'مدیر محتوا',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 8.5,
                                          fontFamily: 'Yekan',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Material(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: AppRadius.r12,
                            child: InkWell(
                              borderRadius: AppRadius.r12,
                              onTap: () => context.push('/profile/edit'),
                              child: const Padding(
                                padding: EdgeInsets.all(9),
                                child: Icon(Icons.edit_outlined,
                                    color: Colors.white, size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'به مسیر رشدت خوش اومدی!',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11.5,
                          fontFamily: 'Yekan',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _miniStat('ایده', faNum(stats['ideas'] ?? 0),
                              Icons.lightbulb_outline_rounded),
                          _miniStat('گزارش', faNum(stats['reports'] ?? 0),
                              Icons.location_on_outlined),
                          _miniStat('دوره', faNum(stats['courses'] ?? 0),
                              Icons.school_outlined),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: AppSpacing.page,
                child: Row(
                  children: [
                    Expanded(
                      child: _ThemeToggleCard(
                        mode: ref.watch(themeControllerProvider),
                        onTap: () => _themeSheet(context, ref),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.notifications_active_outlined,
                        label: 'اعلان‌ها',
                        value: unread > 0
                            ? '${faNum(unread)} جدید'
                            : 'همه خوانده شد',
                        onTap: () => context.push('/notifications'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: AppSpacing.page,
                child: Text('فعالیت من',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: AppSpacing.page,
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.lightbulb_outline_rounded,
                        label: 'ایده‌های من',
                        value: faNum(stats['ideas'] ?? 0),
                        onTap: () => context.push('/profile/ideas'),
                      ),
                      Divider(color: c.divider, height: 1),
                      InfoRow(
                        icon: Icons.report_gmailerrorred_rounded,
                        label: 'گزارش‌های شهری من',
                        value: faNum(stats['reports'] ?? 0),
                        onTap: () => context.push('/profile/reports'),
                      ),
                      Divider(color: c.divider, height: 1),
                      InfoRow(
                        icon: Icons.school_outlined,
                        label: 'دوره‌های من',
                        value: faNum(stats['courses'] ?? 0),
                        onTap: () => context.push('/profile/courses'),
                      ),
                      Divider(color: c.divider, height: 1),
                      InfoRow(
                        icon: Icons.bookmark_border_rounded,
                        label: 'فرصت‌های ذخیره‌شده',
                        onTap: () => context.push('/profile/saved'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: AppSpacing.page,
                child: Text('حساب و تنظیمات',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: AppSpacing.page,
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'اطلاعات شخصی',
                        onTap: () => context.push('/profile/edit'),
                      ),
                      Divider(color: c.divider, height: 1),
                      InfoRow(
                        icon: Icons.settings_outlined,
                        label: 'تنظیمات حساب',
                        onTap: () => context.push('/profile/settings'),
                      ),
                      Divider(color: c.divider, height: 1),
                      InfoRow(
                        icon: Icons.palette_outlined,
                        label: 'تنظیمات نمایش',
                        value: _themeLabel(ref.watch(themeControllerProvider)),
                        onTap: () => _themeSheet(context, ref),
                      ),
                      Divider(color: c.divider, height: 1),
                      InfoRow(
                        icon: Icons.shield_outlined,
                        label: 'حریم خصوصی',
                        onTap: () => context.push('/profile/settings'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: AppSpacing.page,
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _logout(context, ref),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.error,
                      side: BorderSide(color: c.error.withValues(alpha: 0.4)),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('خروج از حساب'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'فراز — نسخه ۱.۰.۰ (MVP)',
                  style: TextStyle(
                      fontSize: 9.5,
                      color: c.textTertiary,
                      fontFamily: 'Yekan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _themeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'روشن',
        ThemeMode.dark => 'تیره',
        ThemeMode.system => 'سیستم',
      };

  Widget _miniStat(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2.5),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: AppRadius.r12,
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 15, color: Colors.white70),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                fontFamily: 'Yekan',
                height: 1.1,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 8.5,
                fontFamily: 'Yekan',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeToggleCard extends StatelessWidget {
  const _ThemeToggleCard({required this.mode, required this.onTap});
  final ThemeMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          GradientIcon(
            icon: mode == ThemeMode.dark
                ? Icons.dark_mode_rounded
                : mode == ThemeMode.light
                    ? Icons.light_mode_rounded
                    : Icons.brightness_auto_rounded,
            colors: [c.primary, c.accentBlue],
            size: 38,
            iconSize: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'حالت نمایش',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: c.textTertiary,
                    fontFamily: 'Yekan',
                  ),
                ),
                Text(
                  switch (mode) {
                    ThemeMode.dark => 'تیره',
                    ThemeMode.light => 'روشن',
                    _ => 'سیستم',
                  },
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                    fontFamily: 'Yekan',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          GradientIcon(
            icon: icon,
            colors: [c.electric, c.primary],
            size: 38,
            iconSize: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 10.5,
                        color: c.textTertiary,
                        fontFamily: 'Yekan')),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                    fontFamily: 'Yekan',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
