import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/driver/driver_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(DriverApp(prefs: prefs));
}
