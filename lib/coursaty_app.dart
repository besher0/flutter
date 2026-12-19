import 'package:coursaty_student_and_teacher/app/widgets/app_update_gate.dart';
import 'package:coursaty_student_and_teacher/core/security/windows_security.dart';
import 'package:coursaty_student_and_teacher/core/platform/desktop_back_navigation.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:coursaty_student_and_teacher/core/common/helper/show_message.dart';
import 'package:coursaty_student_and_teacher/features/app/presentation/bloc/app_bloc.dart';
import 'package:coursaty_student_and_teacher/services/localization_service.dart';
import 'package:coursaty_student_and_teacher/services/service_provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'core/routes/router.dart';
import 'core/security/screen_capture_policy.dart';
import 'core/theme/app_theme.dart';

class CoursatyApp extends StatefulWidget {
  const CoursatyApp({super.key});

  @override
  State<CoursatyApp> createState() => _CoursatyAppState();
}

class _CoursatyAppState extends State<CoursatyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ScreenCapturePolicy.instance.refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Phones scale the 375-wide design to the screen. A desktop window or a
    // tablet is drawn 1:1 (its own size as the design size): scaling the
    // phone design to a wide screen made everything 2 to 3.4x too large.
    return LayoutBuilder(
      builder: (context, constraints) {
        AppLayout.screenChanged(constraints.biggest);
        return _withScreenUtil(AppLayout.designSizeFor(constraints.biggest));
      },
    );
  }

  Widget _withScreenUtil(Size designSize) {
    return ScreenUtilInit(
      designSize: designSize,
      minTextAdapt: true,
      builder: (context, child) {
        if (AppLayout.isLargeScreen) {
          // ScreenUtil measures the whole window, but the app is drawn in the
          // centred frame (DesktopFrame): measure the frame instead, so the
          // scale stays 1:1 and `1.sw` is the frame's width, not the window's.
          // (A tablet has no frame; this keeps its scale exactly 1:1 too.)
          ScreenUtil.configure(
            data: MediaQueryData.fromView(
              View.of(context),
            ).copyWith(size: designSize),
            designSize: designSize,
          );
        }
        return LocalizationService(
          child: ServiceProvider(
            child: Builder(
              builder: (context) {
                final isLightTheme = context
                    .watch<AppBloc>()
                    .state
                    .isThemeLight;
                return MaterialApp.router(
                  scaffoldMessengerKey: AppMessenger.key,
                  scrollBehavior: const AppScrollBehavior(),
                  debugShowCheckedModeBanner: false,
                  title: "كورساتي",
                  locale: context.locale,
                  theme: isLightTheme ? AppTheme.light : AppTheme.dark,
                  builder: (context, child) {
                    // The size is the area the app is laid out in: the
                    // screen itself on a device (no change there).
                    final area = AppLayout.screen;
                    return MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.noScaling,
                        size: area.isFinite && !area.isEmpty ? area : null,
                      ),
                      // Desktop: Backspace / Alt+Left / the mouse's back
                      // button go back, as in the explorer.
                      // Windows: students' content is hidden from captures
                      // and from extra screens (WindowsContentGuard).
                      // Admin-set updates are drawn above every page
                      // (AppUpdateLayer): a pushed dialog was removed by
                      // the splash's move to the home page.
                      child: AppUpdateLayer(
                        child: WindowsContentGuard(
                          child: DesktopBackNavigation(
                            child: DesktopFrame(child: child!),
                          ),
                        ),
                      ),
                    );
                  },
                  supportedLocales: context.supportedLocales,
                  localizationsDelegates: context.localizationDelegates,
                  routerConfig: GRouter.router,
                );
              },
            ),
          ),
        );
      },
    );
  }
}
