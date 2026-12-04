import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import 'driver_controller.dart';
import 'driver_models.dart';

class DriverHomeScreen extends StatelessWidget {
  const DriverHomeScreen({super.key, required this.controller});
  final DriverController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final profile = controller.profile;
            if (profile == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              children: [
                _Header(controller: controller),
                const SizedBox(height: 16),
                if (controller.error != null) ...[
                  InlineMessage(
                      type: InlineMessageType.error,
                      message: controller.error!),
                  const SizedBox(height: 12),
                ],
                if (controller.info != null) ...[
                  InlineMessage(
                      type: InlineMessageType.info, message: controller.info!),
                  const SizedBox(height: 12),
                ],
                _BusHero(profile: profile),
                const SizedBox(height: 14),
                _DriverCard(profile: profile),
                const SizedBox(height: 14),
                _TrackingCard(controller: controller, profile: profile),
                const SizedBox(height: 14),
                _BackgroundInfoCard(controller: controller),
                if (controller.needsLocationSettings ||
                    controller.needsAppSettings) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (controller.needsLocationSettings)
                        Expanded(
                          child: SecondaryButton(
                            label: 'تنظیمات موقعیت',
                            icon: Icons.location_on_outlined,
                            onPressed: controller.openLocationSettings,
                          ),
                        ),
                      if (controller.needsLocationSettings &&
                          controller.needsAppSettings)
                        const SizedBox(width: 8),
                      if (controller.needsAppSettings)
                        Expanded(
                          child: SecondaryButton(
                            label: 'تنظیمات برنامه',
                            icon: Icons.settings_outlined,
                            onPressed: controller.openAppSettings,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller});
  final DriverController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: AppRadius.r14,
            gradient: const LinearGradient(colors: [
              BrandColors.electric,
              BrandColors.blue,
              BrandColors.accentBlue
            ]),
            boxShadow: [
              BoxShadow(
                  color: BrandColors.blue.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: const Icon(Icons.directions_bus_rounded,
              color: Colors.white, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('فراز راننده',
                  style: Theme.of(context).textTheme.titleMedium),
              Text(
                'پنل ارسال موقعیت اتوبوس',
                style: TextStyle(
                    fontSize: 10, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'به‌روزرسانی',
          onPressed: controller.refresh,
          icon: const Icon(Icons.refresh_rounded),
          style: IconButton.styleFrom(
            backgroundColor: c.surface,
            side: BorderSide(color: c.border),
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'خروج',
          onPressed: () => _confirmLogout(context, controller),
          icon: const Icon(Icons.logout_rounded),
          style: IconButton.styleFrom(
            backgroundColor: c.surface,
            side: BorderSide(color: c.border),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmLogout(
      BuildContext context, DriverController controller) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('خروج از حساب'),
        content: const Text(
            'اگر در حال ارسال موقعیت هستی، با خروج متوقف می‌شود. خارج می‌شوی؟'),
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
    if (ok == true) await controller.logout();
  }
}

class _BusHero extends StatelessWidget {
  const _BusHero({required this.profile});
  final DriverProfile profile;

  @override
  Widget build(BuildContext context) {
    final bus = profile.bus;
    final route = profile.route;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: AppRadius.r28,
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            BrandColors.blue,
            BrandColors.accentBlue,
            BrandColors.electric
          ],
        ),
        boxShadow: [
          BoxShadow(
              color: BrandColors.blue.withValues(alpha: 0.35),
              blurRadius: 28,
              offset: const Offset(0, 14)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: AppRadius.pillR,
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.directions_bus_rounded,
                          color: Colors.white, size: 14),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'اتوبوس تخصیص‌یافته',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 10,
                            fontFamily: 'Yekan',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  bus?.vehicleIdentifier.isNotEmpty == true
                      ? bus!.vehicleIdentifier
                      : '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 9.5,
                    fontFamily: 'Yekan',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'پلاک اتوبوس',
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 10.5,
                fontFamily: 'Yekan'),
          ),
          const SizedBox(height: 2),
          Text(
            bus?.licensePlate ?? '—',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              fontFamily: 'Yekan',
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${bus?.color ?? ''}${(bus?.color.isNotEmpty ?? false) && (bus?.model.isNotEmpty ?? false) ? ' • ' : ''}${bus?.model ?? ''}',
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 11.5,
                fontFamily: 'Yekan'),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: AppRadius.r16,
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Row(
              children: [
                const Icon(Icons.route_rounded, color: Colors.white, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        route == null ? 'خط تعریف نشده' : 'خط ${route.number}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            fontFamily: 'Yekan'),
                      ),
                      Text(
                        route?.name ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 10.5,
                            fontFamily: 'Yekan'),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${faNum(route?.stops.length ?? 0)} ایستگاه',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 10,
                      fontFamily: 'Yekan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({required this.profile});
  final DriverProfile profile;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          GradientIcon(
            icon: Icons.person_outline_rounded,
            colors: [c.primary, c.accentBlue],
            size: 46,
            iconSize: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(profile.fullName,
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  'کد راننده: ${profile.driverCode}',
                  style: TextStyle(
                      fontSize: 10.5,
                      color: c.textTertiary,
                      fontFamily: 'Yekan'),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: c.success.withValues(alpha: 0.12),
              borderRadius: AppRadius.pillR,
            ),
            child: Text(
              'حساب فعال',
              style: TextStyle(
                  fontSize: 9.5,
                  color: c.success,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Yekan'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({required this.controller, required this.profile});
  final DriverController controller;
  final DriverProfile profile;

  String get _connectionLabel {
    switch (controller.connection) {
      case 'online':
        return 'متصل';
      case 'waiting':
        return 'در انتظار اولین ارسال';
      default:
        return 'قطع';
    }
  }

  Color _connectionColor(AppColorsX c) {
    if (controller.connection == 'online') return c.success;
    if (controller.connection == 'waiting') return c.warning;
    return c.error;
  }

  String get _statusLabel {
    if (!controller.tracking) return 'ارسال متوقف';
    switch (controller.serverStatus) {
      case 'live':
        return 'در حال ارسال زنده';
      case 'delayed':
        return 'تأخیر در به‌روزرسانی';
      case 'stale':
        return 'موقعیت قدیمی';
      default:
        return 'در حال آماده‌سازی';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final time = DateFormat('HH:mm:ss');
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: controller.tracking ? c.success : c.textTertiary,
                  boxShadow: controller.tracking
                      ? [
                          BoxShadow(
                              color: c.success.withValues(alpha: 0.4),
                              blurRadius: 10,
                              spreadRadius: 2)
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                  child: Text(_statusLabel,
                      style: Theme.of(context).textTheme.titleSmall)),
              Text(
                controller.serverTrackingActive
                    ? 'جلسه سرور: فعال'
                    : 'جلسه سرور: غیرفعال',
                style: TextStyle(
                    fontSize: 9.5, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StatusRow(
            icon: Icons.schedule_rounded,
            label: 'آخرین ارسال موفق',
            value: controller.lastSuccessAt == null
                ? '—'
                : time.format(controller.lastSuccessAt!),
          ),
          _StatusRow(
            icon: Icons.gps_fixed_rounded,
            label: 'دقت GPS',
            value: controller.accuracy == null
                ? '—'
                : '${faNum(controller.accuracy!.round())} متر',
          ),
          _StatusRow(
            icon: Icons.wifi_rounded,
            label: 'اتصال',
            value: _connectionLabel,
            color: _connectionColor(c),
          ),
          _StatusRow(
            icon: Icons.cloud_upload_outlined,
            label: 'در صف ارسال',
            value: faNum(controller.pendingCount),
            color: controller.pendingCount > 0 ? c.warning : null,
          ),
          const SizedBox(height: 14),
          if (controller.tracking)
            PrimaryButton(
              label: 'توقف ارسال موقعیت',
              icon: Icons.stop_circle_outlined,
              loading: controller.busy,
              gradient: const LinearGradient(
                  colors: [BrandColors.error, Color(0xFFFF8A5C)]),
              onPressed: controller.busy ? null : () => _confirmStop(context),
            )
          else
            PrimaryButton(
              label: controller.serverTrackingActive
                  ? 'ادامه ارسال موقعیت'
                  : 'شروع ارسال موقعیت',
              icon: Icons.play_arrow_rounded,
              loading: controller.busy,
              onPressed: controller.busy ? null : () => _start(context),
            ),
          const SizedBox(height: 8),
          Text(
            profile.bus == null
                ? 'هنوز اتوبوسی به حساب تو تخصیص داده نشده است.'
                : 'موقعیت فقط وقتی ارسال می‌شود که این جلسه را فعال کرده باشی.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 9.5, color: c.textTertiary, fontFamily: 'Yekan'),
          ),
        ],
      ),
    );
  }

  Future<void> _start(BuildContext context) async {
    final ok = await controller.startTracking();
    if (!context.mounted) return;
    if (ok) {
      showAppSnack(context, 'ارسال موقعیت شروع شد. حواست به باتری و GPS باشه.',
          success: true);
    } else if (controller.error != null) {
      showAppSnack(context, controller.error!, error: true);
    }
  }

  Future<void> _confirmStop(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('توقف ارسال موقعیت'),
        content:
            const Text('با توقف، اتوبوس تو از نقشه زنده حذف می‌شود. مطمئنی؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('توقف')),
        ],
      ),
    );
    if (ok == true) await controller.stopTracking();
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow(
      {required this.icon,
      required this.label,
      required this.value,
      this.color});
  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 15, color: c.textTertiary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 10.5, color: c.textSecondary, fontFamily: 'Yekan'),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 11,
              color: color ?? c.textPrimary,
              fontWeight: FontWeight.w700,
              fontFamily: 'Yekan',
            ),
          ),
        ],
      ),
    );
  }
}

class _BackgroundInfoCard extends StatelessWidget {
  const _BackgroundInfoCard({required this.controller});
  final DriverController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.06),
        borderRadius: AppRadius.r16,
        border: Border.all(color: c.primary.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 17, color: c.primary),
              const SizedBox(width: 7),
              Text('ارسال در پس‌زمینه',
                  style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'برای اینکه اتوبوس در نقشه زنده دیده شود، اپ باید حتی وقتی صفحه خاموش است موقعیت بفرستد. یک نوتیفیکیشن دائمی نمایش داده می‌شود و ممکن است مصرف باتری بیشتر شود. اگر GPS ضعیف باشد، دقت پایین‌تر گزارش می‌شود.',
            style: TextStyle(
                fontSize: 10.5,
                height: 1.8,
                color: c.textSecondary,
                fontFamily: 'Yekan'),
          ),
        ],
      ),
    );
  }
}
