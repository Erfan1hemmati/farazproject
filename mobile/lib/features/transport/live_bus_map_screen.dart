import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../core/constants/alborz_geo.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/pills.dart';
import '../../shared/ads/tapsell_native_ad.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/bus_providers.dart';

const _fallbackRoutePalette = <Color>[
  Color(0xFF2563EB), // blue
  Color(0xFFDC2626), // red
  Color(0xFF16A34A), // green
  Color(0xFFEA580C), // orange
  Color(0xFF7C3AED), // violet
  Color(0xFF0D9488), // teal
  Color(0xFFDB2777), // pink
  Color(0xFF92400E), // brown
];

Color? _parseRouteColor(String? value) {
  if (value == null) return null;
  final hex = value.trim().replaceFirst('#', '');
  if (hex.length != 6) return null;
  final parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) return null;
  return Color(0xFF000000 | parsed);
}

Color _stableRouteColor(String key) {
  var hash = 0;
  for (final code in key.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return _fallbackRoutePalette[hash % _fallbackRoutePalette.length];
}

class LiveBusMapScreen extends ConsumerStatefulWidget {
  const LiveBusMapScreen({super.key});

  @override
  ConsumerState<LiveBusMapScreen> createState() => _LiveBusMapScreenState();
}

class _LiveBusMapScreenState extends ConsumerState<LiveBusMapScreen> {
  final _mapController = MapController();
  Timer? _poll;
  String _routeFilter = 'همه';
  LiveBusData? _lastData;
  bool _adVisible = true;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) ref.invalidate(busLiveProvider);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    ref.listen<AsyncValue<LiveBusData>>(busLiveProvider, (previous, next) {
      if (next.hasValue) _lastData = next.value;
    });
    final async = ref.watch(busLiveProvider);
    final data = async.valueOrNull ?? _lastData;
    final routeColors = <String, Color>{};
    if (data != null) {
      for (final route in data.routes) {
        routeColors[route.id] =
            _parseRouteColor(route.color) ?? _stableRouteColor(route.number);
      }
    }
    final routes = data?.routes ?? const <LiveBusRouteModel>[];
    final routeNumbers = <String>[
      'همه',
      ...routes.map((route) => route.number).where((n) => n.isNotEmpty).toSet()
    ];
    final allBuses = data?.buses ?? const <LiveBusModel>[];
    final buses = _routeFilter == 'همه'
        ? allBuses
        : allBuses.where((bus) => bus.route?.number == _routeFilter).toList();
    final visibleRoutes = _routeFilter == 'همه'
        ? routes
        : routes.where((route) => route.number == _routeFilter).toList();
    final liveCount = allBuses.where((bus) => bus.status == 'live').length;
    final staleCount = allBuses.where((bus) => bus.status == 'stale').length;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.r16,
                      gradient: const LinearGradient(colors: [
                        BrandColors.electric,
                        BrandColors.blue,
                        BrandColors.accentBlue
                      ]),
                      boxShadow: [
                        BoxShadow(
                            color: BrandColors.blue.withValues(alpha: 0.32),
                            blurRadius: 16,
                            offset: const Offset(0, 6)),
                      ],
                    ),
                    child: const Icon(Icons.directions_bus_rounded,
                        color: Colors.white, size: 23),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('حمل‌ونقل عمومی',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(
                          'اتوبوس‌های زنده استان البرز',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: c.success.withValues(alpha: 0.10),
                      borderRadius: AppRadius.pillR,
                      border:
                          Border.all(color: c.success.withValues(alpha: 0.18)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                                color: c.success, shape: BoxShape.circle)),
                        const SizedBox(width: 5),
                        Text(
                          '${faNum(liveCount)} زنده',
                          style: TextStyle(
                              fontSize: 10,
                              color: c.success,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Yekan'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconCircleButton(
                    icon: Icons.refresh_rounded,
                    size: 38,
                    tooltip: 'به‌روزرسانی',
                    onPressed: () => ref.invalidate(busLiveProvider),
                  ),
                ],
              ),
            ),
            CategoryChips(
              categories: routeNumbers,
              selected: _routeFilter,
              onSelected: (value) => setState(() => _routeFilter = value),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Stack(
                children: [
                  _buildMap(context, buses, visibleRoutes, routeColors),
                  Positioned(
                    top: 10,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: [
                        _GlassPill(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.directions_bus_filled_outlined,
                                  size: 14, color: c.primary),
                              const SizedBox(width: 5),
                              Text(
                                '${faNum(buses.length)} اتوبوس${_routeFilter == 'همه' ? '' : ' · خط $_routeFilter'}',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: c.textPrimary,
                                    fontFamily: 'Yekan',
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        if (staleCount > 0) ...[
                          const SizedBox(width: 8),
                          _GlassPill(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.schedule_rounded,
                                    size: 13, color: c.warning),
                                const SizedBox(width: 4),
                                Text(
                                  '${faNum(staleCount)} قدیمی',
                                  style: TextStyle(
                                      fontSize: 9.5,
                                      color: c.warning,
                                      fontFamily: 'Yekan'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (async.isLoading && data != null)
                          _GlassPill(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                    width: 11,
                                    height: 11,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 1.8)),
                                const SizedBox(width: 5),
                                Text('به‌روزرسانی...',
                                    style: TextStyle(
                                        fontSize: 9.5,
                                        color: c.textSecondary,
                                        fontFamily: 'Yekan')),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (async.hasError && data != null)
                    Positioned(
                      top: 54,
                      left: 14,
                      right: 14,
                      child: _GlassPill(
                        child: Row(
                          children: [
                            Icon(Icons.wifi_off_rounded,
                                size: 14, color: c.error),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'اتصال قطع است؛ آخرین موقعیت‌های دریافتی نمایش داده می‌شود.',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: c.textPrimary,
                                    fontFamily: 'Yekan'),
                              ),
                            ),
                            InkWell(
                              onTap: () => ref.invalidate(busLiveProvider),
                              child: Text('تلاش دوباره',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: c.primary,
                                      fontFamily: 'Yekan')),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (data == null && async.hasError)
                    Center(
                      child: _OverlayCard(
                        icon: Icons.wifi_off_rounded,
                        title: 'دریافت اتوبوس‌های زنده ناموفق بود',
                        message: async.error is Object
                            ? 'اتصال اینترنت یا سرور را بررسی کن.'
                            : 'خطای نامشخص',
                        actionLabel: 'تلاش دوباره',
                        onAction: () => ref.invalidate(busLiveProvider),
                      ),
                    ),
                  if (data == null && async.isLoading)
                    const Center(
                      child: _GlassPill(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2)),
                            SizedBox(width: 8),
                            Text('در حال دریافت موقعیت اتوبوس‌ها...',
                                style: TextStyle(
                                    fontSize: 10, fontFamily: 'Yekan')),
                          ],
                        ),
                      ),
                    ),
                  if (data != null && buses.isEmpty)
                    Center(
                      child: _OverlayCard(
                        icon: Icons.directions_bus_outlined,
                        title: 'اتوبوسی در حال ارسال موقعیت نیست',
                        message:
                            'وقتی راننده‌ها ردیابی را فعال کنند، اتوبوس‌ها اینجا روی نقشه نمایش داده می‌شوند.',
                        actionLabel: 'به‌روزرسانی',
                        onAction: () => ref.invalidate(busLiveProvider),
                      ),
                    ),
                  if (_adVisible &&
                      !kIsWeb &&
                      defaultTargetPlatform == TargetPlatform.android)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 96,
                      child: TapsellNativeAdBanner(
                        compact: true,
                        onClose: () => setState(() => _adVisible = false),
                      ),
                    ),
                  Positioned(
                    bottom: _adVisible &&
                            !kIsWeb &&
                            defaultTargetPlatform == TargetPlatform.android
                        ? 190
                        : 98,
                    left: 14,
                    child: _GlassPill(
                      child: Text(
                        '© OpenStreetMap',
                        style: TextStyle(
                            fontSize: 8,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(
    BuildContext context,
    List<LiveBusModel> buses,
    List<LiveBusRouteModel> routes,
    Map<String, Color> routeColors,
  ) {
    final c = context.colors;
    final polylines = <Polyline>[];
    for (final route in routes) {
      if (route.geometry.length < 2) continue;
      final color = routeColors[route.id] ?? c.primary;
      polylines.add(
        Polyline(
          points: route.geometry
              .map((point) => LatLng(point[0], point[1]))
              .toList(),
          color: color.withValues(alpha: 0.75),
          strokeWidth: 4,
          borderColor: Colors.white.withValues(alpha: 0.7),
          borderStrokeWidth: 1.2,
        ),
      );
    }
    final stopMarkers = <Marker>[];
    if (buses.isNotEmpty || polylines.isNotEmpty) {
      for (final route in routes) {
        if (route.stops.isEmpty) continue;
        for (final stop in route.stops) {
          stopMarkers.add(
            Marker(
              point: LatLng(stop.lat, stop.lng),
              width: 14,
              height: 14,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                      color: routeColors[route.id] ?? c.primary, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                        offset: const Offset(0, 1)),
                  ],
                ),
              ),
            ),
          );
        }
      }
    }
    final markers = <Marker>[];
    for (final bus in buses) {
      if (bus.latitude == 0 && bus.longitude == 0) continue;
      final color = routeColors[bus.route?.id] ?? c.primary;
      markers.add(
        Marker(
          point: LatLng(bus.latitude, bus.longitude),
          width: 72,
          height: 86,
          child: _BusMarker(
              bus: bus, color: color, onTap: () => _showBusDetails(bus, color)),
        ),
      );
    }
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: AlborzGeo.defaultCenter,
        initialZoom: 11,
        minZoom: 9.6,
        maxZoom: 18,
        cameraConstraint: CameraConstraint.contain(
          bounds: LatLngBounds(AlborzGeo.southWest, AlborzGeo.northEast),
        ),
        interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'ir.faraz.app',
          maxZoom: 19,
        ),
        PolylineLayer(polylines: polylines),
        MarkerLayer(markers: stopMarkers),
        MarkerLayer(markers: markers),
      ],
    );
  }

  Future<void> _showBusDetails(LiveBusModel bus, Color routeColor) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final cc = sheetContext.colors;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.48,
          minChildSize: 0.32,
          maxChildSize: 0.86,
          builder: (context, controller) => Container(
            decoration: BoxDecoration(
              color: cc.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: cc.border),
            ),
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                        color: cc.border, borderRadius: AppRadius.pillR),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [
                          routeColor,
                          Color.lerp(routeColor, Colors.white, 0.35)!
                        ]),
                        border: Border.all(color: cc.surface, width: 3),
                        boxShadow: [
                          BoxShadow(
                              color: routeColor.withValues(alpha: 0.3),
                              blurRadius: 16,
                              offset: const Offset(0, 6)),
                        ],
                      ),
                      child: const Icon(Icons.directions_bus_rounded,
                          color: Colors.white, size: 25),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(bus.licensePlate,
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 2),
                          Text(
                            '${bus.color}${bus.color.isNotEmpty && bus.model.isNotEmpty ? ' · ' : ''}${bus.model}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    _StatusChip(status: bus.status),
                  ],
                ),
                const SizedBox(height: 16),
                _DetailRow(
                    icon: Icons.person_outline_rounded,
                    label: 'راننده',
                    value: bus.driverName.isEmpty ? '—' : bus.driverName),
                _DetailRow(
                  icon: Icons.route_rounded,
                  label: 'خط',
                  value: bus.route == null
                      ? '—'
                      : 'خط ${bus.route!.number} · ${bus.route!.name}',
                ),
                _DetailRow(
                  icon: Icons.schedule_rounded,
                  label: 'آخرین به‌روزرسانی',
                  value: bus.lastUpdateAt == null
                      ? '—'
                      : relativeFa(bus.lastUpdateAt),
                ),
                _DetailRow(
                  icon: Icons.gps_fixed_rounded,
                  label: 'دقت موقعیت',
                  value: bus.accuracy == null
                      ? '—'
                      : '${faNum(bus.accuracy!.round())} متر',
                ),
                if (bus.speed != null)
                  _DetailRow(
                    icon: Icons.speed_rounded,
                    label: 'سرعت گزارش‌شده',
                    value: '${faNum((bus.speed! * 3.6).round())} km/h',
                  ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cc.surfaceAlt,
                    borderRadius: AppRadius.r16,
                    border: Border.all(color: cc.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 16, color: cc.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'این موقعیت آخرین گزارش GPS معتبر راننده است. اگر وضعیت «قدیمی» باشد، ممکن است اتوبوس جابه‌جا شده باشد.',
                          style: TextStyle(
                              fontSize: 10,
                              height: 1.7,
                              color: cc.textSecondary,
                              fontFamily: 'Yekan'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _mapController.move(
                        LatLng(bus.latitude, bus.longitude), 15);
                  },
                  icon: const Icon(Icons.center_focus_strong_rounded, size: 18),
                  label: const Text('نمایش اتوبوس روی نقشه'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BusMarker extends StatelessWidget {
  const _BusMarker(
      {required this.bus, required this.color, required this.onTap});
  final LiveBusModel bus;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = bus.status == 'live'
        ? color
        : bus.status == 'delayed'
            ? BrandColors.warning
            : BrandColors.error;
    final heading = bus.heading;
    return Semantics(
      button: true,
      label:
          'اتوبوس ${bus.licensePlate}${bus.route == null ? '' : '، خط ${bus.route!.number}'}',
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 54,
              height: 54,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (heading != null)
                    Positioned(
                      top: -6,
                      child: Transform.rotate(
                        angle: heading * math.pi / 180,
                        child: Icon(Icons.navigation_rounded,
                            size: 13, color: statusColor),
                      ),
                    ),
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          statusColor,
                          Color.lerp(statusColor, Colors.white, 0.28)!
                        ],
                      ),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 8,
                            offset: const Offset(0, 4)),
                        BoxShadow(
                            color: statusColor.withValues(alpha: 0.38),
                            blurRadius: 14,
                            spreadRadius: 1),
                      ],
                    ),
                    child: const Icon(Icons.directions_bus_rounded,
                        color: Colors.white, size: 23),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Container(
              constraints: const BoxConstraints(maxWidth: 68),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.r12,
                border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 6,
                      offset: const Offset(0, 2)),
                ],
              ),
              child: Text(
                bus.licensePlate,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Yekan',
                    color: Color(0xFF152343)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (label, color) = switch (status) {
      'live' => ('زنده', c.success),
      'delayed' => ('تأخیر', c.warning),
      _ => ('قدیمی', c.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.pillR,
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 10,
            color: color,
            fontWeight: FontWeight.w700,
            fontFamily: 'Yekan'),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Icon(icon, size: 16, color: c.textTertiary),
          const SizedBox(width: 7),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: c.textSecondary, fontFamily: 'Yekan')),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                  fontSize: 11.5,
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Yekan'),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.94),
        borderRadius: AppRadius.pillR,
        border: Border.all(color: c.border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: c.isDark ? 0.35 : 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}

class _OverlayCard extends StatelessWidget {
  const _OverlayCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 300,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.96),
        borderRadius: AppRadius.r22,
        border: Border.all(color: c.border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: c.isDark ? 0.4 : 0.10),
              blurRadius: 24,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 34, color: c.primary),
          const SizedBox(height: 10),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 5),
          Text(message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
