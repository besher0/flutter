import 'package:coursaty_student_and_teacher/core/error/failures.dart';
import 'package:coursaty_student_and_teacher/features/auth/data/sources/password_reset_remote.dart';
import 'package:coursaty_student_and_teacher/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:coursaty_student_and_teacher/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:coursaty_student_and_teacher/features/auth/presentation/widgets/reset_code_field.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinput/pinput.dart';

/// The app bar listens to the profile (globally provided in the app).
class _FakeAuthBloc extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _FakeAuthBloc() : super(AuthState());
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRemote extends PasswordResetRemote {
  _FakeRemote({this.info});

  final TelegramResetInfo? info;
  final calls = <String>[];
  String? wrongCodeMessage;

  @override
  Future<Either<Failure, TelegramResetInfo>> telegramInfo() async {
    final value = info;
    return value == null
        ? const Left(DioFailure(message: 'offline'))
        : Right(value);
  }

  @override
  Future<Either<Failure, String>> verifyCode({
    required String phone,
    required String code,
  }) async {
    calls.add('verify $phone $code');
    final wrong = wrongCodeMessage;
    if (wrong != null) return Left(DioFailure(message: wrong));
    return const Right('reset-token');
  }

  @override
  Future<Either<Failure, String>> complete({
    required String resetToken,
    required String newPassword,
  }) async {
    calls.add('complete $resetToken $newPassword');
    return const Right('تم تغيير كلمة المرور.');
  }
}

const _enabled = TelegramResetInfo(
  enabled: true,
  botUsername: 'CoursatyBot',
  botUrl: 'https://t.me/CoursatyBot?start=reset',
);

void main() {
  setUp(() {
    // showMessage uses the toast plugin on phones.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('PonnamKarthik/fluttertoast'),
          (_) async => true,
        );
  });

  Future<List<String?>> pumpScreen(
    WidgetTester tester,
    _FakeRemote remote, {
    double width = 390,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final popped = <String?>[];
    final auth = _FakeAuthBloc();
    addTearDown(auth.close);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => BlocProvider<AuthBloc>.value(
          value: auth,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popped.add(
                        await Navigator.of(context).push<String>(
                          MaterialPageRoute(
                            builder: (_) => ForgotPasswordScreen(
                              initialPhone: '0912345678',
                              remote: remote,
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return popped;
  }

  testWidgets('code, then new password, then back with the phone', (
    tester,
  ) async {
    final remote = _FakeRemote(info: _enabled);
    final popped = await pumpScreen(tester, remote);

    expect(find.text('فتح بوت كورساتي'), findsOneWidget);
    expect(find.text('@CoursatyBot'), findsOneWidget);
    for (final step in ResetStepsCard.steps) {
      expect(find.text(step), findsOneWidget);
    }

    // No code yet: nothing is sent.
    await tester.tap(find.text('تحقق من الرمز'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب الرمز الذي وصلك من البوت'), findsOneWidget);
    expect(remote.calls, isEmpty);

    // The sixth digit sends the code by itself.
    await tester.enterText(find.byType(Pinput), '123456');
    await tester.pump();
    await tester.pump();
    expect(remote.calls, ['verify 0912345678 123456']);
    // Green for a moment, then the password step.
    expect(
      tester.widget<ResetCodeField>(find.byType(ResetCodeField)).status,
      ResetCodeStatus.success,
    );
    expect(find.text('الرمز صحيح'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('اكتب كلمة مرور جديدة'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'new-password');
    await tester.enterText(find.byType(TextFormField).at(1), 'other-password');
    await tester.tap(find.text('حفظ كلمة المرور'));
    await tester.pumpAndSettle();
    expect(find.text('كلمتا المرور غير متطابقتين'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'new-password');
    await tester.tap(find.text('حفظ كلمة المرور'));
    await tester.pumpAndSettle();
    expect(remote.calls.last, 'complete reset-token new-password');
    expect(popped, ['0912345678']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a wrong code keeps the code step', (tester) async {
    final remote = _FakeRemote(info: _enabled)
      ..wrongCodeMessage = 'الرمز غير صحيح. بقي لديك 4 من المحاولات.';
    await pumpScreen(tester, remote);

    await tester.enterText(find.byType(Pinput), '000000');
    await tester.pump();
    await tester.pump();
    expect(remote.calls, ['verify 0912345678 000000']);
    ResetCodeField field() =>
        tester.widget<ResetCodeField>(find.byType(ResetCodeField));
    expect(field().status, ResetCodeStatus.error);
    expect(field().errorCount, 1);

    // The boxes shake, then come back to their place.
    final rest = tester.getTopLeft(find.byType(Pinput));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(find.byType(Pinput)).dx, isNot(rest.dx));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Pinput)), rest);

    // A second wrong code shakes again; typing clears the red.
    await tester.enterText(find.byType(Pinput), '000001');
    await tester.pump();
    await tester.pump();
    expect(field().errorCount, 2);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(Pinput), '00000');
    await tester.pump();
    expect(field().status, ResetCodeStatus.idle);
    expect(find.text('تحقق من الرمز'), findsOneWidget);
    expect(find.text('اكتب كلمة مرور جديدة'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('says so when the bot is off or the server is unreachable', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      _FakeRemote(info: const TelegramResetInfo(enabled: false)),
    );
    expect(find.text('فتح بوت كورساتي'), findsNothing);
    expect(find.textContaining('غير متاحة حالياً'), findsOneWidget);
  });

  /// The app goes to Telegram and comes back.
  void leaveAndReturn(WidgetTester tester) {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  group('copied code', () {
    String? clipboard;
    var clipboardReads = 0;

    setUp(() {
      clipboard = null;
      clipboardReads = 0;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          clipboardReads++;
          return clipboard == null ? null : {'text': clipboard};
        }
        return null;
      });
      // «فتح بوت كورساتي» (url_launcher's channel in tests).
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (_) async => true,
      );
    });

    test('only a code alone is taken from the clipboard', () {
      expect(resetCodeIn('123456'), '123456');
      expect(resetCodeIn(' 123 456\n'), '123456');
      expect(resetCodeIn('١٢٣٤٥٦'), '123456');
      expect(resetCodeIn('12345'), isNull);
      expect(resetCodeIn('1234567'), isNull);
      expect(resetCodeIn('code12'), isNull);
      expect(resetCodeIn('رمزك: 123456'), isNull);
      expect(resetCodeIn(null), isNull);
    });

    testWidgets('«لصق الرمز» puts the code in and checks it', (tester) async {
      final remote = _FakeRemote(info: _enabled);
      await pumpScreen(tester, remote);

      await tester.tap(find.text('لصق الرمز'));
      await tester.pump();
      expect(remote.calls, isEmpty);

      clipboard = '٦٥٤٣٢١';
      await tester.tap(find.text('لصق الرمز'));
      await tester.pump();
      await tester.pump();
      expect(remote.calls, ['verify 0912345678 654321']);
      await tester.pumpAndSettle();
      expect(find.text('اكتب كلمة مرور جديدة'), findsOneWidget);
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
      testWidgets('coming back from the bot fills it ($platform)', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final remote = _FakeRemote(info: _enabled)
          ..wrongCodeMessage = 'الرمز غير صحيح.';
        await pumpScreen(tester, remote);

        // Not before the bot was opened from here.
        clipboard = '111111';
        leaveAndReturn(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(clipboardReads, 0);

        await tester.tap(find.text('فتح بوت كورساتي'));
        await tester.pump();
        leaveAndReturn(tester);
        await tester.pump();
        await tester.pump();
        expect(remote.calls, ['verify 0912345678 111111']);

        // The same wrong code is not sent again on every return.
        await tester.pumpAndSettle();
        leaveAndReturn(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(remote.calls, hasLength(1));
        await tester.pump(const Duration(seconds: 5));
      });
    }

    testWidgets('the iPhone reads it only with the button', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpScreen(tester, _FakeRemote(info: _enabled));

      await tester.tap(find.text('فتح بوت كورساتي'));
      await tester.pump();
      leaveAndReturn(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(clipboardReads, 0);
    });
  });

  testWidgets('fits a small phone', (tester) async {
    await pumpScreen(tester, _FakeRemote(info: _enabled), width: 320);
    expect(tester.takeException(), isNull);
    // Six code boxes on one line inside the page's padding.
    final boxes = tester.getRect(find.byType(Pinput));
    expect(boxes.left, greaterThanOrEqualTo(16));
    expect(boxes.right, lessThanOrEqualTo(304));
    expect(find.text('فتح بوت كورساتي'), findsOneWidget);
  });
}
