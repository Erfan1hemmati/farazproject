import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/providers/app_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final store = ref.read(localStoreProvider);
  late bool _push = store.notifPush;
  late bool _email = store.notifEmail;
  late bool _location = store.locationShare;
  late bool _public = store.profilePublic;

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeControllerProvider);
    final user = ref.watch(currentUserProvider);
    final c = context.colors;
    return SimplePageScaffold(
      title: 'تنظیمات',
      subtitle: 'تجربه فراز را برای خودت شخصی کن.',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        children: [
          _sectionTitle(context, 'نمایش'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('حالت نمایش',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 3),
                Text('رنگ‌بندی اپلیکیشن را انتخاب کن.',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final (mode, label, icon) in [
                      (
                        ThemeMode.system,
                        'سیستم',
                        Icons.brightness_auto_rounded
                      ),
                      (ThemeMode.light, 'روشن', Icons.light_mode_rounded),
                      (ThemeMode.dark, 'تیره', Icons.dark_mode_rounded),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => ref
                              .read(themeControllerProvider.notifier)
                              .setMode(mode),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              gradient: themeMode == mode
                                  ? LinearGradient(
                                      colors: [c.primary, c.accentBlue])
                                  : null,
                              color: themeMode == mode ? null : c.surfaceAlt,
                              borderRadius: AppRadius.r12,
                              border: Border.all(
                                color: themeMode == mode
                                    ? Colors.transparent
                                    : c.border,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  icon,
                                  size: 19,
                                  color: themeMode == mode
                                      ? Colors.white
                                      : c.textSecondary,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: themeMode == mode
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: themeMode == mode
                                        ? Colors.white
                                        : c.textSecondary,
                                    fontFamily: 'Yekan',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle(context, 'اعلان‌ها'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                _switchTile(
                  context,
                  icon: Icons.notifications_active_outlined,
                  title: 'اعلان‌های فوری',
                  subtitle: 'خبر وضعیت گزارش‌ها و فرصت‌ها',
                  value: _push,
                  onChanged: (v) {
                    setState(() => _push = v);
                    store.setNotifPush(v);
                  },
                ),
                Divider(color: c.divider, height: 1),
                _switchTile(
                  context,
                  icon: Icons.mail_outline_rounded,
                  title: 'خبرنامه ایمیلی',
                  subtitle: 'خلاصه هفتگی فرصت‌ها و محتوا',
                  value: _email,
                  onChanged: (v) {
                    setState(() => _email = v);
                    store.setNotifEmail(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle(context, 'زبان'),
          AppCard(
            child: Row(
              children: [
                GradientIcon(
                    icon: Icons.translate_rounded,
                    colors: [c.primary, c.accentBlue],
                    size: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('زبان اپلیکیشن',
                          style: Theme.of(context).textTheme.titleSmall),
                      Text('فارسی',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                const TagPill(
                    label: 'English به‌زودی',
                    color: BrandColors.textSecondary,
                    compact: true),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle(context, 'حریم خصوصی'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                _switchTile(
                  context,
                  icon: Icons.public_rounded,
                  title: 'نمایش عمومی پروفایل',
                  subtitle: 'نام و شهر تو برای دیگران نمایش داده شود',
                  value: _public,
                  onChanged: (v) {
                    setState(() => _public = v);
                    store.setProfilePublic(v);
                  },
                ),
                Divider(color: c.divider, height: 1),
                _switchTile(
                  context,
                  icon: Icons.location_on_outlined,
                  title: 'استفاده از موقعیت مکانی',
                  subtitle: 'برای ثبت گزارش شهری و پیشنهادهای نزدیک',
                  value: _location,
                  onChanged: (v) {
                    setState(() => _location = v);
                    store.setLocationShare(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle(context, 'حساب کاربری'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                InfoRow(
                  icon: Icons.phone_android_rounded,
                  label: 'شماره موبایل',
                  value: faNum(user?.mobile ?? '—'),
                ),
                Divider(color: c.divider, height: 1),
                InfoRow(
                  icon: Icons.badge_outlined,
                  label: 'نوع حساب',
                  value: user?.role == 'user' ? 'کاربر' : 'مدیر محتوا',
                ),
                Divider(color: c.divider, height: 1),
                InfoRow(
                  icon: Icons.info_outline_rounded,
                  label: 'نسخه اپلیکیشن',
                  value: '۱.۰.۰ MVP',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('خروج از حساب'),
                    content: const Text('از حساب کاربری خارج می‌شوی؟'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('انصراف')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('خروج')),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await ref.read(authControllerProvider.notifier).logout();
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: c.error,
                side: BorderSide(color: c.error.withValues(alpha: 0.4)),
              ),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('خروج از حساب'),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'اطلاعات شخصی و موقعیت مکانی تو با احترام به حریم خصوصی نگهداری می‌شود. برای حذف حساب با پشتیبانی فراز در تماس باش.',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 10, height: 1.9),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 4),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  Widget _switchTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.08),
              borderRadius: AppRadius.r12,
            ),
            child: Icon(icon, size: 18, color: c.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                    fontFamily: 'Yekan',
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                      fontSize: 9.5,
                      color: c.textTertiary,
                      fontFamily: 'Yekan'),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
