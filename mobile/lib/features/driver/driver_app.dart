import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'driver_controller.dart';
import 'driver_home_screen.dart';
import 'driver_login_screen.dart';

class DriverApp extends StatefulWidget {
  const DriverApp({super.key, required this.prefs});
  final SharedPreferences prefs;

  @override
  State<DriverApp> createState() => _DriverAppState();
}

class _DriverAppState extends State<DriverApp> {
  late final DriverController _controller = DriverController(widget.prefs);

  @override
  void initState() {
    super.initState();
    _controller.bootstrap();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'فراز راننده',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.restoring) return const _Splash();
          if (_controller.authenticated) {
            return DriverHomeScreen(controller: _controller);
          }
          return DriverLoginScreen(controller: _controller);
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: c.isDark
                ? const [Color(0xFF07132F), Color(0xFF000000)]
                : const [Color(0xFFEAF1FF), Color(0xFFF6F7FB)],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 154,
                height: 82,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppRadius.r22,
                  border: Border.all(color: c.border),
                ),
                child: Image.asset('assets/images/logormb.png',
                    fit: BoxFit.contain),
              ),
              const SizedBox(height: 22),
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              const SizedBox(height: 10),
              Text(
                'در حال آماده‌سازی پنل راننده...',
                style: TextStyle(
                    fontSize: 11, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
