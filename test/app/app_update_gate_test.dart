import 'package:coursaty_student_and_teacher/app/widgets/app_update_gate.dart';
import 'package:coursaty_student_and_teacher/services/app_update_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// The splash answers the update check, then `context.go(home)` replaces the
/// route stack: a pushed dialog vanished with it (seen on a phone, optional
/// update). The dialog now lives above the router.
void main() {
  setUp(AppUpdateGate.resetForTest);

  GoRouter router() => GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => const Scaffold(body: Text('splash')),
      ),
      GoRoute(
        path: '/home',
        builder: (_, _) => Scaffold(
          body: TextButton(onPressed: () {}, child: const Text('home')),
        ),
      ),
    ],
  );

  Future<GoRouter> pumpApp(WidgetTester tester) async {
    final r = router();
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: r,
        builder: (context, child) => AppUpdateLayer(child: child!),
      ),
    );
    return r;
  }

  const optional = AppUpdateInfo(
    updateAvailable: true,
    required: false,
    latestVersion: '2.2.6',
    latestBuild: 12,
    downloadUrl: 'https://example.com/app.apk',
  );
  const mandatory = AppUpdateInfo(
    updateAvailable: true,
    required: true,
    latestVersion: '2.2.6',
    latestBuild: 12,
    downloadUrl: 'https://example.com/app.apk',
  );

  testWidgets('an optional update stays on screen when the splash goes home', (
    tester,
  ) async {
    final r = await pumpApp(tester);
    AppUpdateGate.offer(optional);
    await tester.pump();
    expect(find.text('تحديث متوفر'), findsOneWidget);

    r.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('تحديث متوفر'), findsOneWidget);

    // «لاحقاً» closes it, and the same version is not offered again.
    await tester.tap(find.text('لاحقاً'));
    await tester.pump();
    expect(find.text('تحديث متوفر'), findsNothing);
    AppUpdateGate.offer(optional);
    await tester.pump();
    expect(find.text('تحديث متوفر'), findsNothing);
  });

  testWidgets('a mandatory update cannot be closed and blocks the app', (
    tester,
  ) async {
    final r = await pumpApp(tester);
    AppUpdateGate.offer(mandatory);
    await tester.pump();
    r.go('/home');
    await tester.pumpAndSettle();

    expect(find.text('تحديث مطلوب'), findsOneWidget);
    expect(find.text('لاحقاً'), findsNothing);
    AppUpdateGate.dismiss();
    await tester.pump();
    expect(find.text('تحديث مطلوب'), findsOneWidget);
    // The page behind does not get the tap.
    await tester.tap(find.text('home'), warnIfMissed: false);
    expect(find.text('تحديث مطلوب'), findsOneWidget);
  });

  testWidgets('no update, no dialog', (tester) async {
    await pumpApp(tester);
    AppUpdateGate.offer(
      const AppUpdateInfo(updateAvailable: false, required: false),
    );
    AppUpdateGate.offer(null);
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
