import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/features/bundles/presentation/bloc/bundles_bloc.dart';
import 'package:coursaty_student_and_teacher/features/bundles/presentation/bundle_navigation.dart';
import 'package:coursaty_student_and_teacher/features/bundles/presentation/screens/bundles_screen.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/bloc/course_content_management_bloc.dart';
import 'package:coursaty_student_and_teacher/features/courses/presentation/screens/courses_screen.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/bloc/home_bloc.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/pages/home_content.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/pages/subscriptions_screen.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/pages/teacher/teacher_home_page.dart';
import 'package:coursaty_student_and_teacher/features/sales_points/presentation/bloc/sales_points_bloc.dart';
import '../../../../core/common/constant/configuration/feature_flags.dart';
import '../../../../core/common/constant/configuration/paid_content_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/widgets/closing_app_dialog.dart';
import '../../../../app/widgets/title_app_bar.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/routes/router.dart';
import '../../../app/presentation/bloc/app_bloc.dart';
import '../../../auth/domain/use_case/edit_profile_usecase.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../teachers/presentation/screens/teacher_profile.dart';
import '../../../courses/presentation/bloc/courses_bloc.dart';
import '../../../courses/presentation/screens/teacher/teacher_courses_page.dart';
import '../../../my_downloads/presentation/pages/downloads_screen.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/desktop_shell.dart';
import '../../../norifications/presentation/screens/notifications_screen.dart';
import '../../../norifications/presentation/screens/teacher_notifications_screen.dart';
import '../../../teachers/presentation/screens/revenue_screen.dart';
import '../../../teachers/presentation/screens/teacher_affiliations_screen.dart';
import '../../../teachers/presentation/screens/withdrawals_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _navIndex = 0;
  final PrefsRepository _prefsRepository = GetIt.I<PrefsRepository>();
  final ValueNotifier<String> currentSelectedCategory = ValueNotifier('all');
  final ValueNotifier<bool> openSearch = ValueNotifier(false);

  /// Desktop: the sidebar beside another page, or a shortcut, asked for a
  /// section.
  void _onSectionRequested() {
    final section = TeacherShellNavigation.requested.value;
    if (section == null) return;
    TeacherShellNavigation.requested.value = null;
    final index = TeacherSection.visible().indexOf(section);
    if (index >= 0 && mounted) setState(() => _navIndex = index);
  }

  void _onStudentSectionRequested() {
    final section = StudentShellNavigation.requested.value;
    if (section == null) return;
    StudentShellNavigation.requested.value = null;
    final index = StudentSection.visible().indexOf(section);
    if (index < 0 || !mounted) return;
    if (section == StudentSection.home) openSearch.value = false;
    setState(() => _navIndex = index);
  }

  /// A bundle page asked for by a tapped notification (students only).
  void _onBundleRequested() {
    final bundleId = BundleNavigation.pendingOpen.value;
    if (bundleId == null || !mounted || !_prefsRepository.isStudent) return;
    BundleNavigation.pendingOpen.value = null;
    openBundleDetails(context, bundleId);
  }

  @override
  void initState() {
    super.initState();
    TeacherShellNavigation.requested.addListener(_onSectionRequested);
    StudentShellNavigation.requested.addListener(_onStudentSectionRequested);
    BundleNavigation.pendingOpen.addListener(_onBundleRequested);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onSectionRequested();
      _onStudentSectionRequested();
      _onBundleRequested();
    });

    if (_prefsRepository.isStudent) {
      final isAuthenticatedStudent =
          !_prefsRepository.isGuest && _prefsRepository.token != null;
      if (isAuthenticatedStudent && SubscriptionFeatureFlags.showPointsOfSale) {
        BlocProvider.of<SalesPointsBloc>(context).add(GetSalesPointsEvent());
      }
      BlocProvider.of<HomeBloc>(context).add(GetMyActiveCourses());
      BlocProvider.of<HomeBloc>(context).add(GetMyInActiveCourses());
      BlocProvider.of<HomeBloc>(context).add(GetAdvertisementsEvent());
      BlocProvider.of<HomeBloc>(context).add(GetHomeContentEvent());
      if (!PaidContentPolicy.hidePaid) {
        BlocProvider.of<BundlesBloc>(context)
          ..add(LoadHomeBundles())
          ..add(LoadMyBundles());
      }
      BlocProvider.of<AppBloc>(context).add(GetCustomerServiceEvent());
      BlocProvider.of<CoursesBloc>(context).add(GetCoursesCategoriesEvent());
      BlocProvider.of<CoursesBloc>(
        context,
      ).add(GetCoursesWithFilteringEvent(filter: 'all', reset: true));
    } else {
      BlocProvider.of<CourseContentManagementBloc>(
        context,
      ).add(GetAllSeasonsEvent());
      BlocProvider.of<HomeBloc>(context).add(GetTeacherSummaryEvent());
      BlocProvider.of<CoursesBloc>(
        context,
      ).add(GetTeacherCourses(getActive: true, reset: true));
      BlocProvider.of<CoursesBloc>(
        context,
      ).add(GetTeacherCourses(getActive: false, reset: true));
    }
    if (!_prefsRepository.isGuest && _prefsRepository.token != null) {
      BlocProvider.of<AuthBloc>(
        context,
      ).add(UpdateProfileEvent(params: UpdateProfileParams()));
    }
  }

  void _onNavTap(int i) {
    if (i == 0 && openSearch.value) {
      openSearch.value = false;
      return;
    }
    setState(() => _navIndex = i);
  }

  void _closeApp() {
    SystemNavigator.pop();
  }

  @override
  void dispose() {
    TeacherShellNavigation.requested.removeListener(_onSectionRequested);
    StudentShellNavigation.requested.removeListener(_onStudentSectionRequested);
    BundleNavigation.pendingOpen.removeListener(_onBundleRequested);
    currentSelectedCategory.dispose();
    openSearch.dispose();
    super.dispose();
  }

  /// Desktop teacher: a section of [TeacherDesktopShell].
  Widget _teacherSection(TeacherSection section) {
    switch (section) {
      case TeacherSection.home:
        final firstName = (_prefsRepository.name ?? '').trim().split(' ').first;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopPageHeader(
              title: firstName.isEmpty ? 'مرحباً بك' : 'مرحباً، $firstName',
              subtitle: 'إليك ملخص نشاطك على كورساتي',
              actions: [
                DesktopRefreshButton(
                  onRefresh: () => refreshTeacherHome(context),
                ),
              ],
            ),
            Expanded(
              child: TeacherHomePage(
                goToCourses: () => setState(() => _navIndex = 1),
              ),
            ),
          ],
        );
      case TeacherSection.courses:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopPageHeader(
              title: 'كورساتي',
              subtitle: 'كورساتك الجارية والمنتهية مرتبة حسب السنة',
              actions: [
                DesktopRefreshButton(
                  onRefresh: () => _refreshTeacherCourses(context),
                ),
              ],
            ),
            const Expanded(child: TeacherCoursesPage()),
          ],
        );
      case TeacherSection.notifications:
        return const TeacherNotificationsScreen();
      case TeacherSection.revenue:
        return TeacherRevenueScreen();
      case TeacherSection.withdrawals:
        return TeacherWithdrawalsScreen();
      case TeacherSection.affiliations:
        return TeacherAffiliationsScreen();
    }
  }

  /// Desktop student: a section of [StudentDesktopShell]. The phone's tab
  /// pages, with a page header for the home (it has no title bar there).
  Widget _studentSection(StudentSection section) {
    switch (section) {
      case StudentSection.home:
        final firstName = (_prefsRepository.name ?? '').trim().split(' ').first;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopPageHeader(
              title: _prefsRepository.isGuest || firstName.isEmpty
                  ? 'مرحباً بك'
                  : 'مرحباً، $firstName',
              subtitle: 'ماذا ستدرس اليوم؟',
              actions: [
                ValueListenableBuilder<bool>(
                  valueListenable: openSearch,
                  builder: (context, searching, _) => IconButton.filledTonal(
                    tooltip: searching ? 'إغلاق البحث' : 'بحث',
                    onPressed: () => openSearch.value = !searching,
                    icon: Icon(
                      searching ? Icons.close_rounded : Icons.search_rounded,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DesktopRefreshButton(
                  onRefresh: () async {
                    // The same content looks unchanged: confirm it.
                    if (await refreshStudentHome(context)) {
                      showMessage('تم تحديث الصفحة الرئيسية');
                    }
                  },
                ),
              ],
            ),
            Expanded(child: HomeContent(openSearch: openSearch)),
          ],
        );
      case StudentSection.courses:
        return CoursesScreen(currentSelectedCategory: currentSelectedCategory);
      case StudentSection.bundles:
        return const BundlesScreen();
      case StudentSection.subscriptions:
        return SubscriptionsScreen();
      case StudentSection.downloads:
        return DownloadsScreen();
      case StudentSection.notifications:
        return const NotificationsScreen();
    }
  }

  /// Reloads the active and finished courses; completes when both arrived.
  Future<void> _refreshTeacherCourses(BuildContext context) async {
    final courses = context.read<CoursesBloc>();
    final done = courses.stream
        .where(
          (state) =>
              !state.teacherActiveCourses.isLoading &&
              !state.teacherExpiredCourses.isLoading,
        )
        .first
        .timeout(const Duration(seconds: 30), onTimeout: () => courses.state);
    courses
      ..add(GetTeacherCourses(getActive: true, reset: true))
      ..add(GetTeacherCourses(getActive: false, reset: true));
    await done;
  }

  @override
  Widget build(BuildContext context) {
    final isStudent = _prefsRepository.isStudent;
    final desktopTeacher = !isStudent && AppLayout.hasSidebar(context);
    final desktopStudent = isStudent && AppLayout.hasSidebar(context);
    final sections = TeacherSection.visible();
    final studentSections = StudentSection.visible();
    final pages = (isStudent
        ? [
            for (final tab in studentTabs())
              switch (tab) {
                StudentTab.home => HomeContent(openSearch: openSearch),
                StudentTab.courses => CoursesScreen(
                  currentSelectedCategory: currentSelectedCategory,
                ),
                StudentTab.bundles => const BundlesScreen(),
                StudentTab.subscriptions => SubscriptionsScreen(),
                StudentTab.downloads => DownloadsScreen(),
              },
          ]
        : [
            TeacherHomePage(
              goToCourses: () {
                setState(() {
                  _navIndex = 1;
                });
              },
            ),
            TeacherCoursesPage(),
            TeacherProfile(),
          ]);
    // The paid-content setting can change while the app is open (the server is
    // asked again after start), which removes or adds a tab.
    final pageCount = desktopTeacher
        ? sections.length
        : desktopStudent
        ? studentSections.length
        : pages.length;
    if (_navIndex >= pageCount) _navIndex = pageCount - 1;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, __) async {
        if (didPop) return;
        if (_navIndex == 0) {
          if (openSearch.value) {
            openSearch.value = false;
            return;
          }
          final shouldClose = await showClosingConfirm(context);
          if (shouldClose == true) {
            _closeApp();
          }
        } else {
          setState(() {
            _navIndex = 0;
          });
        }
      },
      child: BlocListener<HomeBloc, HomeState>(
        listenWhen: (p, c) => p.newPageInHome != c.newPageInHome,
        listener: (context, state) {
          if (state.newPageInHome != null) {
            setState(() {
              _navIndex = state.newPageInHome!;
            });
          }
        },
        child: Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          appBar: isStudent || desktopTeacher
              ? null
              : TitleAppBar(
                  title: '',
                  displayName: true,
                  onBellTap: () {
                    context.push(
                      GRouter.config.applicationRoutes.notifications,
                    );
                  },
                ),
          // Desktop: the tabs move to a side rail and the page fills the rest.
          bottomNavigationBar: AppLayout.hasSidebar(context)
              ? null
              : CoursatyBottomNavBar(
                  currentIndex: _navIndex,
                  isStudent: isStudent,
                  onTap: _onNavTap,
                ),
          body: desktopTeacher
              ? TeacherDesktopShell(
                  section: sections[_navIndex],
                  onSelect: (section) =>
                      setState(() => _navIndex = sections.indexOf(section)),
                  child: _teacherSection(sections[_navIndex]),
                )
              : desktopStudent
              ? StudentDesktopShell(
                  section: studentSections[_navIndex],
                  onSelect: (section) =>
                      _onNavTap(studentSections.indexOf(section)),
                  child: _studentSection(studentSections[_navIndex]),
                )
              : pages[_navIndex],
        ),
      ),
    );
  }
}
