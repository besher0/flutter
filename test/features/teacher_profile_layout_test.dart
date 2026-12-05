import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/features/app/presentation/bloc/app_bloc.dart';
import 'package:coursaty_student_and_teacher/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:coursaty_student_and_teacher/features/teachers/presentation/screens/teacher_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _FakePrefs implements PrefsRepository {
  @override
  String? get name => 'يمان قرطل';
  @override
  String? get phone => '0900000000';
  @override
  bool get isStudent => false;
  @override
  bool get isGuest => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeAuthBloc extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _FakeAuthBloc() : super(AuthState());
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeAppBloc extends Bloc<AppEvent, AppState> implements AppBloc {
  _FakeAppBloc() : super(AppState());
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The teacher's «ملفي» tab (phone): it overflowed ~6 px at the bottom on
/// shorter phones. The page (tab area above the bottom bar) must fit or
/// scroll at every common phone height.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    PackageInfo.setMockInitialValues(
      appName: 'coursaty',
      packageName: 'coursaty',
      version: '2.2.5',
      buildNumber: '1',
      buildSignature: '',
    );
    GetIt.I.registerSingleton<PrefsRepository>(_FakePrefs());
  });

  tearDownAll(() => GetIt.I.reset());

  // Width × height of the area the tab gets (screen minus status bar, app
  // bar and bottom bar), from a small phone to a large one.
  for (final size in const [
    Size(360, 560),
    Size(375, 600),
    Size(393, 650),
    Size(412, 700),
  ]) {
    testWidgets('no overflow at ${size.width}×${size.height}', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: _FakeAuthBloc()),
            BlocProvider<AppBloc>.value(value: _FakeAppBloc()),
          ],
          child: ScreenUtilInit(
            designSize: const Size(375, 812),
            builder: (_, _) => const MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: TeacherProfile(),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      // The logout button is reachable (on screen or by scrolling).
      await tester.scrollUntilVisible(
        find.text('تسجيل خروج'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('تسجيل خروج'), findsOneWidget);
    });
  }
}
