import '../../../../core/platform/app_layout.dart';

/// Sizes of the student home's pieces by the kind of screen. The phone's
/// are the design's; a tablet or a desktop window is seen from further away
/// and has the room, so teacher photos, cards and titles grow there (at the
/// phone's sizes they looked lost on a laptop screen).
abstract final class HomeSizes {
  /// Side margin of the page.
  static double get pagePadding =>
      AppLayout.pick(phone: 10, tablet: 16, desktop: 20);

  /// Space under a row of cards, before the next section.
  static double get sectionGap =>
      AppLayout.pick(phone: 24, tablet: 28, desktop: 32);

  static double get sectionTitle =>
      AppLayout.pick(phone: 18, tablet: 20, desktop: 22);

  static double get sectionMore =>
      AppLayout.pick(phone: 14, tablet: 15, desktop: 15);

  // Teachers row ------------------------------------------------------------

  /// The round photo.
  static double get teacherAvatar =>
      AppLayout.pick(phone: 69, tablet: 92, desktop: 108);

  /// One teacher: the photo and room for the name beside it.
  static double get teacherItemWidth =>
      teacherAvatar + AppLayout.pick(phone: 3, tablet: 20, desktop: 24);

  static double get teacherName =>
      AppLayout.pick(phone: 14, tablet: 15, desktop: 15.5);

  static double get teacherSpacing =>
      AppLayout.pick(phone: 12, tablet: 16, desktop: 20);

  /// The row: the photo, the gap and two lines of the name.
  static double get teacherRowHeight =>
      teacherAvatar + AppLayout.pick(phone: 61, tablet: 64, desktop: 66);

  // Subject and program cards -----------------------------------------------

  static double get sectionCardWidth =>
      AppLayout.pick(phone: 220, tablet: 250, desktop: 280);

  static double get sectionCardHeight =>
      AppLayout.pick(phone: 200, tablet: 220, desktop: 240);

  static double get sectionCardSpacing =>
      AppLayout.pick(phone: 20, tablet: 18, desktop: 20);
}
