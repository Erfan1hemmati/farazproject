import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/core/theme/app_theme.dart';
import 'package:faraz/core/widgets/states.dart';

Widget host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('empty state renders title, message and action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      host(
        EmptyState(
          title: 'چیزی پیدا نشد',
          message: 'دوباره تلاش کن',
          actionLabel: 'تلاش دوباره',
          onAction: () => tapped = true,
        ),
      ),
    );
    expect(find.text('چیزی پیدا نشد'), findsOneWidget);
    expect(find.text('دوباره تلاش کن'), findsOneWidget);
    await tester.tap(find.text('تلاش دوباره'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('error state shows retry and calls handler', (tester) async {
    var retried = false;
    await tester.pumpWidget(host(ErrorState(onRetry: () => retried = true)));
    expect(find.text('مشکلی پیش آمد'), findsOneWidget);
    await tester.tap(find.text('تلاش دوباره'));
    await tester.pump();
    expect(retried, isTrue);
  });
}
