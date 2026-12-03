import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:faraz/core/theme/app_theme.dart';
import 'package:faraz/features/ai/ai_screen.dart';

void main() {
  testWidgets('AI welcome screen fits a small phone without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AiScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('دستیار هوشمند فراز'), findsOneWidget);
    expect(find.text('می‌تونی از این‌ها شروع کنی'), findsOneWidget);
    expect(find.text('راهنمایی شغلی'), findsOneWidget);
  });
}
