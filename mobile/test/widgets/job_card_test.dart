import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:faraz/core/theme/app_theme.dart';
import 'package:faraz/shared/models/models.dart';
import 'package:faraz/shared/widgets/content_cards.dart';

const job = JobModel(
  id: 'job-1',
  title: 'توسعه‌دهنده Flutter',
  companyName: 'فناوری آینده‌ساز',
  category: 'فناوری',
  location: 'تهران',
  employmentType: 'تمام‌وقت',
  experienceLevel: 'میان‌رده',
  salary: 'توافقی',
);

Widget host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  testWidgets('job card shows core information', (tester) async {
    await tester.pumpWidget(host(const JobCard(job: job)));
    expect(find.text('توسعه‌دهنده Flutter'), findsOneWidget);
    expect(find.text('فناوری آینده‌ساز'), findsOneWidget);
    expect(find.text('تهران'), findsOneWidget);
    expect(find.text('تمام‌وقت'), findsOneWidget);
    expect(find.text('توافقی'), findsWidgets);
  });

  testWidgets('bookmark button invokes callback', (tester) async {
    var tapped = 0;
    await tester
        .pumpWidget(host(JobCard(job: job, onBookmark: () => tapped++)));
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('tapping the card navigates via callback', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(host(JobCard(job: job, onTap: () => tapped++)));
    await tester.tap(find.text('توسعه‌دهنده Flutter'));
    await tester.pump();
    expect(tapped, 1);
  });
}
