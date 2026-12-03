import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Widget appWith(GoRouter router) => MaterialApp.router(routerConfig: router);

void main() {
  testWidgets('pushes a detail route and returns to the list', (tester) async {
    final router = GoRouter(
      initialLocation: '/list',
      routes: [
        GoRoute(
          path: '/list',
          builder: (context, state) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => context.push('/list/detail/42'),
                child: const Text('باز کردن'),
              ),
            ),
          ),
          routes: [
            GoRoute(
              path: 'detail/:id',
              builder: (context, state) => Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('شناسه: ${state.pathParameters['id']}'),
                      TextButton(
                        onPressed: () => context.pop(),
                        child: const Text('بازگشت'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(appWith(router));
    expect(find.text('باز کردن'), findsOneWidget);

    await tester.tap(find.text('باز کردن'));
    await tester.pumpAndSettle();
    expect(find.text('شناسه: 42'), findsOneWidget);

    await tester.tap(find.text('بازگشت'));
    await tester.pumpAndSettle();
    expect(find.text('باز کردن'), findsOneWidget);
  });

  testWidgets('RTL host renders Persian text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: Text('آینده شهر، با مشارکت تو')),
        ),
      ),
    );
    expect(find.text('آینده شهر، با مشارکت تو'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
          (w) => w is Directionality && w.textDirection == TextDirection.rtl),
      findsWidgets,
    );
  });
}
