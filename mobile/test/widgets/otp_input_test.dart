import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/core/theme/app_theme.dart';
import 'package:faraz/features/auth/auth_widgets.dart';

Widget host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: child)),
    );

void main() {
  testWidgets('renders six OTP boxes and reports the completed code',
      (tester) async {
    String? completed;
    await tester.pumpWidget(host(OtpInput(onCompleted: (v) => completed = v)));
    expect(find.byType(TextField), findsNWidgets(6));

    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.pump();

    expect(completed, '123456');
  });

  testWidgets('clear resets every box', (tester) async {
    final key = GlobalKey<OtpInputState>();
    await tester.pumpWidget(host(OtpInput(key: key, onCompleted: (_) {})));
    await tester.enterText(find.byType(TextField).first, '654321');
    await tester.pump();
    key.currentState!.clear();
    await tester.pump();
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.every((f) => f.controller!.text.isEmpty), isTrue);
  });
}
