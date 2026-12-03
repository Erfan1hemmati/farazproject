import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../core/constants/alborz_geo.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/city_selector.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/city_providers.dart';
import 'report_sheet.dart';

class CityScreen extends ConsumerStatefulWidget {
  const CityScreen({super.key});

  @override
  ConsumerState<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends ConsumerState<CityScreen>
    with SingleTickerProviderStateMixin {
  final _mapController = MapController();
  late final AnimationController _moveController;
  LatLng? _moveFrom;
  LatLng? _moveTo;
  double _moveFromZoom = AlborzGeo.cityZoom;
  double _moveToZoom = AlborzGeo.cityZoom;
  double _zoom = AlborzGeo.cityZoom;
  LatLng? _userPosition;
  bool _locating = false;
  bool _listMode = false;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _moveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..addListener(_onMoveTick);
  }

  @override
  void dispose() {
    _moveController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onMoveTick() {
    final from = _moveFrom;
    final to = _moveTo;
    if (from == null || to == null) return;
    final t = Curves.easeInOutCubic.transform(_moveController.value);
    _mapController.move(
      LatLng(
        from.latitude + (to.latitude - from.latitude) * t,
        from.longitude + (to.longitude - from.longitude) * t,
      ),
      _moveFromZoom + (_moveToZoom - _moveFromZoom) * t,
    );
  }

  void _animateTo(LatLng target, {double zoom = AlborzGeo.cityZoom}) {
    if (!_mapReady) return;
    _moveFrom = _mapController.camera.center;
    _moveTo = target;
    _moveFromZoom = _mapController.camera.zoom;
    _moveToZoom = zoom;
    _moveController.forward(from: 0);
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          showAppSnack(context, 'سرویس موقعیت‌یاب دستگاه غیرفعال است.',
              error: true);
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          showAppSnack(
            context,
            'دسترسی به موقعیت داده نشد. می‌تونی با لمس نقشه، موقعیت را دستی انتخاب کنی.',
            error: true,
          );
        }
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      final point = LatLng(position.latitude, position.longitude);
      if (!AlborzGeo.contains(point)) {
        if (mounted) {
          showAppSnack(context, 'موقعیت شما خارج از محدوده استان البرز است.',
              error: true);
        }
        _animateTo(AlborzGeo.centerFor(ref.read(selectedCityProvider)));
        return;
      }
      setState(() => _userPosition = point);
      _animateTo(point, zoom: 15);
    } catch (_) {
      if (mounted) {
        showAppSnack(context, 'دریافت موقعیت فعلی ممکن نشد.', error: true);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  List<Marker> _buildMarkers(List<CityReportModel> reports) {
    if (_zoom >= 12.4) {
      return reports
          .map(
            (r) => Marker(
              point: LatLng(r.latitude, r.longitude),
              width: 50,
              height: 60,
              child: _ReportPin(
                category: r.category,
                onTap: () => showReportSheet(context, r),
              ),
            ),
          )
          .toList();
    }
    final cell = _zoom < 10 ? 0.08 : 0.022;
    final groups = <String, List<CityReportModel>>{};
    for (final r in reports) {
      final key =
          '${(r.latitude / cell).floor()}:${(r.longitude / cell).floor()}';
      groups.putIfAbsent(key, () => []).add(r);
    }
    return groups.values.map((group) {
      final lat =
          group.map((e) => e.latitude).reduce((a, b) => a + b) / group.length;
      final lng =
          group.map((e) => e.longitude).reduce((a, b) => a + b) / group.length;
      if (group.length == 1) {
        return Marker(
          point: LatLng(lat, lng),
          width: 50,
          height: 60,
          child: _ReportPin(
            category: group.first.category,
            onTap: () => showReportSheet(context, group.first),
          ),
        );
      }
      return Marker(
        point: LatLng(lat, lng),
        width: 58,
        height: 58,
        child: GestureDetector(
          onTap: () =>
              _animateTo(LatLng(lat, lng), zoom: (_zoom + 2.5).toDouble()),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: BrandColors.electricGradient,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: BrandColors.blue.withValues(alpha: 0.45),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              faNum(group.length),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                fontFamily: 'Yekan',
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cityReportsControllerProvider);
    final controller = ref.read(cityReportsControllerProvider.notifier);
    final selectedCity = ref.watch(selectedCityProvider);
    final c = context.colors;

    ref.listen<String>(selectedCityProvider, (previous, next) {
      if (previous == next) return;
      _animateTo(AlborzGeo.centerFor(next));
    });

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
              child: Row(
                children: [
                  if (context.canPop()) ...[
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: c.surface,
                        side: BorderSide(color: c.border),
                      ),
                    ),
                    const SizedBox(width: 9),
                  ],
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('شهر من',
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(
                        'مشارکت در ساختن شهر بهتر',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const CitySelector(compact: true),
                  const SizedBox(width: 6),
                  IconCircleButton(
                    icon: _listMode
                        ? Icons.map_outlined
                        : Icons.view_list_rounded,
                    size: 38,
                    tooltip: _listMode ? 'نمایش نقشه' : 'نمایش لیست',
                    onPressed: () => setState(() {
                      _listMode = !_listMode;
                      if (_listMode) {
                        _mapReady = false;
                        _moveController.stop();
                      }
                    }),
                  ),
                  const SizedBox(width: 6),
                  IconCircleButton(
                    icon: Icons.my_location_rounded,
                    size: 38,
                    tooltip: 'موقعیت من',
                    onPressed: _locating ? null : _locate,
                  ),
                ],
              ),
            ),
            CategoryChips(
              categories: ['همه', ...AppConstants.reportCategories],
              selected: state.category,
              onSelected: controller.setCategory,
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Stack(
                children: [
                  if (_listMode)
                    _ReportsList(state: state, onRetry: controller.refresh)
                  else
                    _buildMap(state, selectedCity),
                  Positioned(
                    top: 10,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: [
                        if (state.loading)
                          _GlassInfo(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'به‌روزرسانی گزارش‌ها...',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: c.textPrimary,
                                    fontFamily: 'Yekan',
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (state.error != null)
                          Expanded(
                            child: _GlassInfo(
                              child: Row(
                                children: [
                                  Icon(Icons.wifi_off_rounded,
                                      size: 14, color: c.error),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'دریافت گزارش‌ها ناموفق بود',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: c.textPrimary,
                                          fontFamily: 'Yekan'),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: controller.refresh,
                                    child: Text(
                                      'تلاش دوباره',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: c.primary,
                                          fontFamily: 'Yekan'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          _GlassInfo(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.location_on_outlined,
                                    size: 13, color: c.primary),
                                const SizedBox(width: 4),
                                Text(
                                  '${faNum(state.items.length)} گزارش در $selectedCity',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: c.textPrimary,
                                      fontFamily: 'Yekan'),
                                ),
                              ],
                            ),
                          ),
                        const Spacer(),
                        if (!_listMode)
                          _GlassInfo(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_user_outlined,
                                    size: 13, color: c.primary),
                                const SizedBox(width: 4),
                                Text(
                                  'استان البرز',
                                  style: TextStyle(
                                      fontSize: 9.5,
                                      color: c.textSecondary,
                                      fontFamily: 'Yekan'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!_listMode) _bottomScrim(c),
                  if (!_listMode)
                    Positioned(
                      bottom: 160,
                      left: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: c.surface.withValues(alpha: 0.9),
                          borderRadius: AppRadius.r12,
                          border: Border.all(color: c.border),
                        ),
                        child: Text(
                          '© OpenStreetMap',
                          style: TextStyle(
                              fontSize: 8,
                              color: c.textTertiary,
                              fontFamily: 'Yekan'),
                        ),
                      ),
                    ),
                  if (!_listMode)
                    Positioned(
                      right: 16,
                      bottom: 168,
                      child: _MapControlButton(
                        icon: Icons.center_focus_strong_rounded,
                        tooltip: 'رفتن به مرکز $selectedCity',
                        onTap: () =>
                            _animateTo(AlborzGeo.centerFor(selectedCity)),
                      ),
                    ),
                  Positioned(
                    bottom: 96,
                    left: 16,
                    right: 16,
                    child: PrimaryButton(
                      label: 'ثبت گزارش شهری',
                      icon: Icons.add_location_alt_rounded,
                      onPressed: () => context.push('/city/report/new'),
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

  Widget _bottomScrim(AppColorsX c) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 230,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                c.background.withValues(alpha: 0),
                c.background.withValues(alpha: 0.9),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMap(CityReportsState state, String selectedCity) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: AlborzGeo.centerFor(selectedCity),
        initialZoom: _zoom,
        minZoom: 9.6,
        maxZoom: 18,
        cameraConstraint: CameraConstraint.contain(
          bounds: LatLngBounds(AlborzGeo.southWest, AlborzGeo.northEast),
        ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: () => _mapReady = true,
        onPositionChanged: (camera, hasGesture) {
          if ((camera.zoom - _zoom).abs() >= 0.15) {
            setState(() => _zoom = camera.zoom);
          }
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'ir.faraz.app',
          maxZoom: 19,
        ),
        if (_userPosition != null)
          MarkerLayer(
            markers: [
              Marker(
                point: _userPosition!,
                width: 70,
                height: 70,
                child: const _UserLocationDot(),
              ),
            ],
          ),
        MarkerLayer(markers: _buildMarkers(state.items)),
      ],
    );
  }
}

class _ReportsList extends StatelessWidget {
  const _ReportsList({required this.state, required this.onRetry});
  final CityReportsState state;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (state.loading && state.items.isEmpty) {
      return const CardListSkeleton(count: 5);
    }
    if (state.error != null && state.items.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 40),
        ErrorState(message: state.error!, onRetry: onRetry),
      ]);
    }
    if (state.items.isEmpty) {
      return ListView(children: const [
        SizedBox(height: 30),
        EmptyState(
          title: 'گزارشی ثبت نشده',
          message: 'اولین گزارش شهر خودت را ثبت کن.',
          icon: Icons.add_location_alt_outlined,
        ),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
      itemCount: state.items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 9),
      itemBuilder: (context, i) {
        final report = state.items[i];
        return Material(
          color: c.surface,
          borderRadius: AppRadius.r16,
          child: InkWell(
            borderRadius: AppRadius.r16,
            onTap: () => showReportSheet(context, report),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                borderRadius: AppRadius.r16,
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  if (report.imageUrls.isNotEmpty)
                    AppImage(
                        url: report.imageUrls.first,
                        width: 58,
                        height: 58,
                        radius: 12)
                  else
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppConstants.reportColor(report.category)
                            .withValues(alpha: 0.12),
                        borderRadius: AppRadius.r12,
                      ),
                      child: Icon(
                        AppConstants.reportIcon(report.category),
                        color: AppConstants.reportColor(report.category),
                        size: 24,
                      ),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                report.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            StatusPill(status: report.status, compact: true),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          report.category,
                          style: TextStyle(
                              fontSize: 10,
                              color: c.textTertiary,
                              fontFamily: 'Yekan'),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(Icons.place_outlined,
                                size: 11, color: c.textTertiary),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                report.address.isEmpty
                                    ? '${faNum(report.latitude.toStringAsFixed(3))}, ${faNum(report.longitude.toStringAsFixed(3))}'
                                    : report.address,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 9.5,
                                    color: c.textTertiary,
                                    fontFamily: 'Yekan'),
                              ),
                            ),
                            Text(
                              relativeFa(report.createdAt),
                              style: TextStyle(
                                  fontSize: 9,
                                  color: c.textTertiary,
                                  fontFamily: 'Yekan'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReportPin extends StatelessWidget {
  const _ReportPin({required this.category, required this.onTap});
  final String category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppConstants.reportColor(category);
    return Semantics(
      button: true,
      label: 'گزارش $category',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color.lerp(color, Colors.white, 0.22)!, color],
                ),
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: color.withValues(alpha: 0.42),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Icon(AppConstants.reportIcon(category),
                  color: Colors.white, size: 21),
            ),
            Transform.translate(
              offset: const Offset(0, -4),
              child: CustomPaint(
                size: const Size(14, 9),
                painter: _PinTailPainter(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinTailPainter extends CustomPainter {
  const _PinTailPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PinTailPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _UserLocationDot extends StatefulWidget {
  const _UserLocationDot();

  @override
  State<_UserLocationDot> createState() => _UserLocationDotState();
}

class _UserLocationDotState extends State<_UserLocationDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 22 + 34 * t,
              height: 22 + 34 * t,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: BrandColors.blue.withValues(alpha: (1 - t) * 0.30),
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: BrandColors.blue,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: BrandColors.blue.withValues(alpha: 0.5),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton(
      {required this.icon, required this.onTap, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final button = Material(
      color: c.surface.withValues(alpha: 0.95),
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: c.isDark ? 0.45 : 0.12),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Icon(icon, size: 21, color: c.primary),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class _GlassInfo extends StatelessWidget {
  const _GlassInfo({required this.child});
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
            color: Colors.black.withValues(alpha: c.isDark ? 0.4 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}
