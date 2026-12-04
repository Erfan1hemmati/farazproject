import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:faraz/core/theme/app_theme.dart';
import 'package:faraz/features/driver/driver_controller.dart';
import 'package:faraz/features/driver/driver_home_screen.dart';
import 'package:faraz/features/driver/driver_models.dart';

const _bus = DriverBus(
  id: 'bus-1',
  licensePlate: '11ع111-11',
  color: 'آبی',
  model: 'اتوبوس شهری',
  vehicleIdentifier: 'TEST-BUS-1',
);

const _route = DriverRoute(
  id: 'route-1',
  name: 'خط نمونه کرج',
  number: 'TEST-1',
  stops: [DriverStop(name: 'میدان کرج', lat: 35.84, lng: 50.98)],
);

const _profile = DriverProfile(
  id: 'driver-1',
  fullName: 'راننده نمونه',
  driverCode: 'DRV-L0AN46',
  bus: _bus,
  route: _route,
  tracking: DriverTracking(active: true),
);

class _FakeDriverController extends DriverController {
  _FakeDriverController(super.prefs);

  @override
  DriverProfile? get profile => _profile;
  @override
  bool get restoring => false;
  @override
  bool get authenticated => true;
  @override
  bool get busy => false;
  @override
  bool get tracking => true;
  @override
  int get pendingCount => 2;
  @override
  String? get error => null;
  @override
  String? get info => null;
  @override
  DateTime? get lastSuccessAt => DateTime(2026, 1, 1, 12, 30);
  @override
  DateTime? get lastPositionAt => DateTime(2026, 1, 1, 12, 30);
  @override
  double? get accuracy => 7.5;
  @override
  String get connection => 'online';
  @override
  String get serverStatus => 'live';
  @override
  bool get needsAppSettings => false;
  @override
  bool get needsLocationSettings => false;
  @override
  bool get serverTrackingActive => true;

  @override
  Future<void> refresh() async {}
  @override
  Future<void> logout() async {}
  @override
  Future<bool> startTracking() async => true;
  @override
  Future<void> stopTracking() async {}
}

void main() {
  testWidgets('driver home shows assignment and tracking state on a small phone', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = _FakeDriverController(prefs);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: DriverHomeScreen(controller: controller),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('فراز راننده'), findsOneWidget);
    expect(find.text('11ع111-11'), findsOneWidget);
    expect(find.text('راننده نمونه'), findsOneWidget);
    expect(find.text('توقف ارسال موقعیت'), findsOneWidget);
    expect(find.textContaining('خط نمونه کرج'), findsOneWidget);
    controller.dispose();
  });
}
