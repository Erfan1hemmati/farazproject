import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:faraz/core/widgets/expandable_text.dart';

void main() {
  test('tidyBodyText normalizes spacing and bullet markers', () {
    final result =
        tidyBodyText('  متن   نمونه \r\n\r\n\r\n- مورد اول \n\n\n* مورد دوم ');
    expect(result, 'متن نمونه\n\n• مورد اول\n\n• مورد دوم');
  });

  test('tidyBodyText adds section breaks and keeps inline bullets', () {
    final result = tidyBodyText(
      'مقدمه متن. شرح وظایف و مسئولیت‌ها انجام کارها. * شرایط همکاری دورکاری است.',
    );
    expect(result, contains('\n\nشرح وظایف و مسئولیت‌ها'));
    expect(result, contains('\n• شرایط همکاری دورکاری است.'));
  });

  testWidgets('long text shows a more action that expands and collapses',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 180,
              child: ExpandableText('این یک متن بسیار طولانی است. ' * 60,
                  collapsedLines: 3),
            ),
          ),
        ),
      ),
    );

    expect(find.text('بیشتر'), findsOneWidget);
    expect(find.text('کمتر'), findsNothing);

    await tester.tap(find.text('بیشتر'));
    await tester.pumpAndSettle();

    expect(find.text('کمتر'), findsOneWidget);
    expect(find.text('بیشتر'), findsNothing);

    await tester.ensureVisible(find.text('کمتر'));
    await tester.tap(find.text('کمتر'));
    await tester.pumpAndSettle();

    expect(find.text('بیشتر'), findsOneWidget);
  });

  testWidgets('short text has no more action', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: ExpandableText('متن کوتاه', collapsedLines: 3),
          ),
        ),
      ),
    );

    expect(find.text('بیشتر'), findsNothing);
    expect(find.text('کمتر'), findsNothing);
  });
}
