import '../../../../app/widgets/app_version_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/logout_confirmation_dialog.dart';
import '../../../../app/widgets/app_drawer.dart' show showActivateCode;
import '../../../../app/widgets/you_are_guest_dialog.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/utils/extensions/build_context.dart';
import '../../../auth/presentation/screens/create_guest_screen.dart';
import '../../../../core/common/constant/configuration/feature_flags.dart';
import '../../../../core/common/constant/configuration/paid_content_policy.dart';
import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../../core/routes/router.dart';
import '../../../../core/storage/prefs_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/haptics/app_haptics.dart';
import '../../../app/presentation/bloc/app_bloc.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

/// The teacher's sections that open inside the desktop shell, beside the
/// sidebar. Home and courses keep the phone's tab order (0, 1), so
/// `ChangeCurrentScreenEvent(newPage: 1)` still opens the courses.
enum TeacherSection {
  home('الرئيسية', Icons.space_dashboard_rounded),
  courses('كورساتي', Icons.video_library_rounded),
  notifications('الإشعارات', Icons.notifications_rounded),
  revenue('إيراداتي', Icons.payments_rounded),
  withdrawals('سحوباتي', Icons.account_balance_wallet_rounded),
  affiliations('جامعاتي', Icons.school_rounded);

  const TeacherSection(this.label, this.icon);

  final String label;
  final IconData icon;

  /// The sections shown now (revenue and withdrawals hide with the paid
  /// content).
  static List<TeacherSection> visible({bool? hidePaid}) => [
    for (final section in values)
      if (!((hidePaid ?? PaidContentPolicy.hidePaid) &&
          (section == revenue || section == withdrawals)))
        section,
  ];
}

/// Asks the home screen to show a section (from the sidebar beside another
/// page, or the home's shortcuts). The home screen listens and clears it.
abstract final class TeacherShellNavigation {
  static final ValueNotifier<TeacherSection?> requested = ValueNotifier(null);

  /// Back to the home screen, on [section].
  static void open(BuildContext context, TeacherSection section) {
    requested.value = section;
    _goHome();
  }
}

DateTime _lastOpen = DateTime(0);

/// A sidebar link: opens [location] unless it is already the page shown (the
/// edit button opened «تعديل الملف الشخصي» again on every click) or a link
/// was just clicked (a double click pushed it twice).
void _openPage(BuildContext context, String location) {
  final now = DateTime.now();
  if (now.difference(_lastOpen) < const Duration(milliseconds: 700)) return;
  if (_topLocation() == location) return;
  _lastOpen = now;
  context.push(location);
}

/// The location of the page on top. ⚠️ `currentConfiguration.uri` is the
/// location of the last `go`; a page opened with `push` is only in its last
/// match.
String _topLocation() {
  final config = GRouter.router.routerDelegate.currentConfiguration;
  if (config.isEmpty) return '';
  final last = config.last;
  return last is ImperativeRouteMatch
      ? last.matches.uri.toString()
      : config.uri.toString();
}

/// Back to the home screen, closing every page above it. `go` removes the
/// go_router pages, but a page pushed with the plain navigator
/// (`context.pushPage`) from the home screen itself stays on top of it
/// (the sidebar then seemed to do nothing): every page is closed first.
void _goHome() {
  final navigator = GRouter.router.routerDelegate.navigatorKey.currentState;
  // Down to the first page: a plain page can also sit under a router page
  // (home → more courses → a course), so stopping at the first router page
  // left it behind.
  navigator?.popUntil((route) => route.isFirst);
  GRouter.router.go(GRouter.config.applicationRoutes.home);
}

/// Desktop (wide window): a page opened from the shell (course, lesson,
/// forms…) keeps the sidebar beside it, so the app always looks the same and
/// every section is one click away. The teacher's or the student's sidebar
/// (guests included). Phones and the sign-in pages get the page unchanged.
class DesktopSidebarFrame extends StatelessWidget {
  const DesktopSidebarFrame({
    super.key,
    required this.child,
    this.collapsible = false,
  });

  final Widget child;

  /// The user may hide the sidebar to a thin strip (and bring it back).
  final bool collapsible;

  /// Hidden or not, kept while the app is open (the reader opens as the
  /// user left it).
  static final collapsed = ValueNotifier<bool>(false);

  static bool appliesTo(BuildContext context) {
    final prefs = GetIt.I<PrefsRepository>();
    return AppLayout.hasSidebar(context) &&
        (prefs.token != null || prefs.isGuest);
  }

  @override
  Widget build(BuildContext context) {
    if (!appliesTo(context)) return child;
    final student = GetIt.I<PrefsRepository>().isStudent;
    // The reader's sidebar starts with a labelled «إخفاء القائمة» button.
    final Widget? hide = collapsible
        ? _HideSidebarButton(onHide: () => collapsed.value = true)
        : null;
    final Widget sidebar = student
        ? _StudentSidebar(
            section: null,
            top: hide,
            onSelect: (section) =>
                StudentShellNavigation.open(context, section),
          )
        : _Sidebar(
            section: null,
            top: hide,
            onSelect: (section) =>
                TeacherShellNavigation.open(context, section),
          );
    // Material: the sidebar sits outside the page's Scaffold.
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          if (!collapsible)
            sidebar
          else
            ValueListenableBuilder<bool>(
              valueListenable: collapsed,
              builder: (context, hidden, _) => AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional.centerStart,
                child: hidden
                    ? _CollapsedSidebar(onOpen: () => collapsed.value = false)
                    : sidebar,
              ),
            ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Desktop (wide window), teacher: the sidebar on the right and the chosen
/// section beside it. The sidebar holds the logo, the account, the sections
/// (notifications and the profile's pages included) and the account actions
/// that the phone keeps on the «ملفي» tab.
class TeacherDesktopShell extends StatelessWidget {
  const TeacherDesktopShell({
    super.key,
    required this.section,
    required this.onSelect,
    required this.child,
  });

  final TeacherSection section;
  final ValueChanged<TeacherSection> onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        _Sidebar(section: section, onSelect: onSelect),
        Expanded(
          child: ColoredBox(
            // The pages draw on the surface colour; their header matches.
            color: scheme.surface,
            // Sections with their own app bar show it without a back arrow:
            // they are a place in the shell here, not a pushed page.
            child: EmbeddedInDesktopShell(
              child: KeyedSubtree(key: ValueKey(section), child: child),
            ),
          ),
        ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.section, required this.onSelect, this.top});

  /// The section shown; null beside another page.
  final TeacherSection? section;
  final ValueChanged<TeacherSection> onSelect;

  /// Shown above the brand (the reader's hide button).
  final Widget? top;

  static const double width = 276;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sections = TeacherSection.visible();
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
        border: BorderDirectional(
          end: BorderSide(color: scheme.primary.withValues(alpha: 0.10)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.25 : 0.05),
            blurRadius: 20,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?top,
          const _Brand(subtitle: 'لوحة الأستاذ'),
          const _AccountCard(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              children: [
                const _SectionLabel('القائمة'),
                for (final item in sections.take(3))
                  _NavTile(
                    icon: item.icon,
                    label: item.label,
                    selected: item == section,
                    onTap: () => _select(item),
                  ),
                const _SectionLabel('حسابي'),
                for (final item in sections.skip(3))
                  _NavTile(
                    icon: item.icon,
                    label: item.label,
                    selected: item == section,
                    onTap: () => _select(item),
                  ),
                _NavTile(
                  icon: Icons.lock_reset_rounded,
                  label: 'تغيير كلمة المرور',
                  onTap: () => _openPage(
                    context,
                    GRouter.config.applicationRoutes.changePassword,
                  ),
                ),
                if (SubscriptionFeatureFlags.showPointsOfSale)
                  _NavTile(
                    icon: Icons.storefront_rounded,
                    label: 'نقاط البيع',
                    onTap: () => _openPage(
                      context,
                      GRouter.config.applicationRoutes.pointsOfSale,
                    ),
                  ),
                _NavTile(
                  icon: Icons.support_agent_rounded,
                  label: 'تواصل معنا',
                  onTap: () => _openPage(
                    context,
                    GRouter.config.applicationRoutes.contactUs,
                  ),
                ),
              ],
            ),
          ),
          const _Footer(),
        ],
      ),
    );
  }

  void _select(TeacherSection item) {
    if (item != section) AppHaptics.selection();
    onSelect(item);
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.12)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Image.asset(
              AppAssets.logo,
              cacheHeight: 160,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'كورساتي',
                  style: GoogleFonts.cairo(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                    height: 1.2,
                  ),
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.cairo(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context) {
    final prefs = GetIt.I<PrefsRepository>();
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) =>
          p.updateProfileStatus != c.updateProfileStatus ||
          p.profileStatus != c.profileStatus,
      builder: (context, state) {
        final name = (prefs.name ?? '').trim();
        final phone = prefs.phone ?? '';
        final image = state.profileModel?.teacher?.image;
        return Container(
          margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [AppColors.primary, AppColors.primaryDarker],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.30),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              _Avatar(name: name, imageUrl: image),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'الأستاذ' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                    if (phone.isNotEmpty)
                      Text(
                        phone,
                        textDirection: TextDirection.ltr,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تعديل الملف الشخصي',
                onPressed: () => _openPage(
                  context,
                  "${GRouter.config.applicationRoutes.editProfile}/true",
                ),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                ),
                icon: const Icon(
                  Icons.edit_rounded,
                  size: 18,
                  color: AppColors.secondaryActive,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.imageUrl, this.icon});

  final String name;
  final String? imageUrl;

  /// Shown instead of the name's first letter (a guest has no name).
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '؟' : name.characters.first;
    final fallback = Center(
      child: icon != null
          ? Icon(icon, color: AppColors.primary, size: 26)
          : Text(
              initial,
              style: GoogleFonts.cairo(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
    );
    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        color: AppColors.secondaryActive,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: ColoredBox(
          color: Colors.white,
          child: imageUrl == null || imageUrl!.isEmpty
              ? fallback
              : CachedNetworkImage(
                  imageUrl: imageUrl!,
                  fit: BoxFit.cover,
                  memCacheWidth: 144,
                  errorWidget: (_, _, _) => fallback,
                  placeholder: (_, _) => fallback,
                ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
      child: Text(
        text,
        style: GoogleFonts.cairo(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: AppColors.greyDark,
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  /// A tile's own colour (logout); the theme's otherwise.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? scheme.primary;
    final foreground = selected
        ? tint
        : color ?? scheme.onSurface.withValues(alpha: 0.78);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          hoverColor: tint.withValues(alpha: 0.06),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: selected
                  ? tint.withValues(alpha: 0.11)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected ? tint : tint.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: selected ? Colors.white : tint,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 14.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({this.guest = false});

  /// A guest has no account to leave: «تسجيل الدخول» instead.
  final bool guest;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.primary.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        children: [
          BlocBuilder<AppBloc, AppState>(
            buildWhen: (p, c) => p.isThemeLight != c.isThemeLight,
            builder: (context, state) {
              final dark = !state.isThemeLight;
              return _NavTile(
                icon: dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                label: dark ? 'الوضع الليلي' : 'الوضع النهاري',
                onTap: () =>
                    BlocProvider.of<AppBloc>(context).add(ChangeThemeEvent()),
              );
            },
          ),
          if (guest)
            _NavTile(
              icon: Icons.login_rounded,
              label: 'تسجيل الدخول',
              onTap: () => context.go(GRouter.config.applicationRoutes.login),
            )
          else
            _NavTile(
              icon: Icons.logout_rounded,
              label: 'تسجيل الخروج',
              color: AppColors.red,
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => const LogoutConfirmationDialog(),
              ),
            ),
          const SizedBox(height: 4),
          const AppVersionText(textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

// ======================================================= student (desktop)

/// The student's sections inside the desktop shell. The first ones are the
/// phone's tabs in the same order (`studentTabs`), so an index the home bloc
/// asks for (`newPageInHome`) means the same section on both.
enum StudentSection {
  home('الرئيسية', Icons.home_rounded),
  courses('الكورسات', Icons.auto_stories_rounded),
  bundles('الباقات', Icons.inventory_2_rounded),
  subscriptions('اشتراكاتي', Icons.workspace_premium_rounded),
  downloads('التنزيلات', Icons.download_for_offline_rounded),
  notifications('الإشعارات', Icons.notifications_rounded);

  const StudentSection(this.label, this.icon);

  final String label;
  final IconData icon;

  /// The sections shown now: «الباقات» and «اشتراكاتي» hide with the paid
  /// content, and a guest has no notifications.
  static List<StudentSection> visible({bool? hidePaid, bool? guest}) => [
    home,
    courses,
    if (!(hidePaid ?? PaidContentPolicy.hidePaid)) bundles,
    if (!(hidePaid ?? PaidContentPolicy.hidePaid)) subscriptions,
    downloads,
    if (!(guest ?? GetIt.I<PrefsRepository>().isGuest)) notifications,
  ];
}

/// Asks the home screen to show a student section (from the sidebar beside
/// another page). The home screen listens and clears it.
abstract final class StudentShellNavigation {
  static final ValueNotifier<StudentSection?> requested = ValueNotifier(null);

  /// Back to the home screen, on [section].
  static void open(BuildContext context, StudentSection section) {
    requested.value = section;
    _goHome();
  }
}

/// Desktop (wide window), student or guest: the sidebar and the chosen
/// section beside it, like the teacher's shell. The sidebar holds what the
/// phone keeps in the drawer (account, code activation, university and
/// year, contact, theme, sign out).
class StudentDesktopShell extends StatelessWidget {
  const StudentDesktopShell({
    super.key,
    required this.section,
    required this.onSelect,
    required this.child,
  });

  final StudentSection section;
  final ValueChanged<StudentSection> onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        _StudentSidebar(section: section, onSelect: onSelect),
        Expanded(
          child: ColoredBox(
            color: scheme.surface,
            child: EmbeddedInDesktopShell(
              child: KeyedSubtree(key: ValueKey(section), child: child),
            ),
          ),
        ),
      ],
    );
  }
}

class _StudentSidebar extends StatelessWidget {
  const _StudentSidebar({
    required this.section,
    required this.onSelect,
    this.top,
  });

  /// The section shown; null beside another page.
  final StudentSection? section;
  final ValueChanged<StudentSection> onSelect;

  /// Shown above the brand (the reader's hide button).
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final guest = GetIt.I<PrefsRepository>().isGuest;
    final sections = StudentSection.visible();
    final routes = GRouter.config.applicationRoutes;
    // A new university or year reloads everything (the drawer's job on the
    // phone).
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (p, c) => p.updateStudent != c.updateStudent,
      listener: (context, state) {
        if (state.updateStudent.isFailed) showMessage(state.errorMessage);
        if (state.updateStudent.isSuccess) {
          clearAllBlocs();
          context.go(GRouter.config.kRootRoute);
        }
      },
      child: Container(
        width: _Sidebar.width,
        decoration: BoxDecoration(
          color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
          border: BorderDirectional(
            end: BorderSide(color: scheme.primary.withValues(alpha: 0.10)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.25 : 0.05),
              blurRadius: 20,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?top,
            const _Brand(subtitle: 'منصة الطالب'),
            const _StudentAccountCard(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                children: [
                  const _SectionLabel('القائمة'),
                  for (final item in sections)
                    _NavTile(
                      icon: item.icon,
                      label: item.label,
                      selected: item == section,
                      onTap: () {
                        if (item != section) AppHaptics.selection();
                        onSelect(item);
                      },
                    ),
                  const _SectionLabel('حسابي'),
                  // Code activation is a purchase: hidden with the paid
                  // content.
                  if (!PaidContentPolicy.hidePaid)
                    _NavTile(
                      icon: Icons.qr_code_scanner_rounded,
                      label: 'تفعيل كود',
                      onTap: () {
                        if (context.read<AppBloc>().state.scanCode.isLoading) {
                          return;
                        }
                        if (guest) {
                          showGuestContentDialog(context);
                          return;
                        }
                        showActivateCode(context);
                      },
                    ),
                  _NavTile(
                    icon: Icons.account_balance_rounded,
                    label: 'تغيير الجامعة',
                    onTap: () => guest
                        ? context.pushPage(CreateGuestScreen(forEdit: true))
                        : _openPage(
                            context,
                            '${routes.changeUniversity}/false',
                          ),
                  ),
                  _NavTile(
                    icon: Icons.event_note_rounded,
                    label: 'تغيير السنة',
                    onTap: () => guest
                        ? context.pushPage(
                            CreateGuestScreen(forEdit: true, forYearOnly: true),
                          )
                        : _openPage(context, '${routes.changeUniversity}/true'),
                  ),
                  if (!guest)
                    _NavTile(
                      icon: Icons.lock_reset_rounded,
                      label: 'تغيير كلمة المرور',
                      onTap: () => _openPage(context, routes.changePassword),
                    ),
                  if (SubscriptionFeatureFlags.showPointsOfSale)
                    _NavTile(
                      icon: Icons.storefront_rounded,
                      label: 'نقاط البيع',
                      onTap: () => _openPage(context, routes.pointsOfSale),
                    ),
                  _NavTile(
                    icon: Icons.support_agent_rounded,
                    label: 'تواصل معنا',
                    onTap: () => _openPage(context, routes.contactUs),
                  ),
                  _NavTile(
                    icon: Icons.info_outline_rounded,
                    label: 'عن التطبيق',
                    onTap: () => _openPage(context, routes.aboutApp),
                  ),
                ],
              ),
            ),
            _Footer(guest: guest),
          ],
        ),
      ),
    );
  }
}

/// The student's card: name, phone (or «زائر»), college and year.
class _StudentAccountCard extends StatelessWidget {
  const _StudentAccountCard();

  @override
  Widget build(BuildContext context) {
    final prefs = GetIt.I<PrefsRepository>();
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) =>
          p.updateProfileStatus != c.updateProfileStatus ||
          p.profileStatus != c.profileStatus,
      builder: (context, state) {
        final guest = prefs.isGuest;
        final name = (prefs.name ?? '').trim();
        final phone = guest ? '' : prefs.phone ?? '';
        final student = state.profileModel?.student;
        final study = [
          student?.college?.name ?? student?.university?.name,
          student?.collegeYear?.academicYear?.yearName,
        ].whereType<String>().where((t) => t.trim().isNotEmpty).join(' · ');
        final routes = GRouter.config.applicationRoutes;
        return Container(
          margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [AppColors.primary, AppColors.primaryDarker],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.30),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              _Avatar(
                name: name,
                imageUrl: null,
                icon: guest ? Icons.person_outline_rounded : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guest ? 'زائر' : (name.isEmpty ? 'الطالب' : name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                    if (guest)
                      Text(
                        'تتصفّح من دون حساب',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      )
                    else if (phone.isNotEmpty)
                      Text(
                        phone,
                        textDirection: TextDirection.ltr,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                    if (study.isNotEmpty)
                      Text(
                        study,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryActive,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: guest ? 'إنشاء حساب' : 'تعديل الملف الشخصي',
                onPressed: () => guest
                    ? context.go('${routes.signup}/false')
                    : _openPage(context, '${routes.editProfile}/false'),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                ),
                icon: Icon(
                  guest ? Icons.person_add_alt_1_rounded : Icons.edit_rounded,
                  size: 18,
                  color: AppColors.secondaryActive,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A section inside [TeacherDesktopShell] that has no app bar of its own
/// (home, courses): a page title, with an optional subtitle and actions.
class DesktopPageHeader extends StatelessWidget {
  const DesktopPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.cairo(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                    height: 1.3,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      color: AppColors.greyDark,
                    ),
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// A section header's refresh button (desktop: pulling to refresh is awkward
/// with a mouse or touchpad). Spins until [onRefresh] completes.
class DesktopRefreshButton extends StatefulWidget {
  const DesktopRefreshButton({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  State<DesktopRefreshButton> createState() => _DesktopRefreshButtonState();
}

class _DesktopRefreshButtonState extends State<DesktopRefreshButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'تحديث',
      child: OutlinedButton.icon(
        onPressed: _busy ? null : _run,
        icon: _busy
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.primary,
                ),
              )
            : const Icon(Icons.refresh_rounded, size: 18),
        label: Text(
          'تحديث',
          style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.4)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}

/// The arrow that points where the sidebar goes when it hides (towards the
/// window's edge it sits on), or back out of it.
IconData _sidebarArrow(BuildContext context, {required bool hide}) {
  final rtl = Directionality.of(context) == TextDirection.rtl;
  // The sidebar is at the start: the right edge in Arabic.
  return (rtl == hide)
      ? Icons.keyboard_double_arrow_right_rounded
      : Icons.keyboard_double_arrow_left_rounded;
}

/// «إخفاء القائمة», at the top of the reader's sidebar: a labelled button
/// across the sidebar, so it reads at once as the way to close it (a bare
/// icon in the corner did not).
class _HideSidebarButton extends StatelessWidget {
  const _HideSidebarButton({required this.onHide});

  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Tooltip(
        message: 'إخفاء القائمة لتوسيع مساحة القراءة',
        child: Material(
          color: scheme.primary.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: scheme.primary.withValues(alpha: 0.18)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onHide,
            hoverColor: scheme.primary.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    _sidebarArrow(context, hide: true),
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'إخفاء القائمة',
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                        height: 1.3,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.close_fullscreen_rounded,
                    size: 16,
                    color: scheme.primary.withValues(alpha: 0.55),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sidebar hidden: a thin strip beside the page (the whole strip is a
/// button) that says what it brings back: an arrow button, the logo and
/// «إظهار القائمة» written along it.
class _CollapsedSidebar extends StatelessWidget {
  const _CollapsedSidebar({required this.onOpen});

  final VoidCallback onOpen;

  static const double width = 52;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: 'إظهار القائمة',
      child: Material(
        color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
        child: InkWell(
          onTap: onOpen,
          hoverColor: scheme.primary.withValues(alpha: 0.06),
          child: Container(
            width: width,
            decoration: BoxDecoration(
              border: BorderDirectional(
                end: BorderSide(color: scheme.primary.withValues(alpha: 0.10)),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    _sidebarArrow(context, hide: false),
                    size: 22,
                    color: scheme.onPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                RotatedBox(
                  quarterTurns: 3,
                  child: Text(
                    'إظهار القائمة',
                    maxLines: 1,
                    style: GoogleFonts.cairo(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                      height: 1.2,
                    ),
                  ),
                ),
                const Spacer(),
                Image.asset(AppAssets.logo, width: 32, cacheWidth: 96),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
