import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import '../../../../core/platform/app_layout.dart';
import '../../../../core/utils/extensions/date_time.dart';

/// Sizes of the bundle cards by the kind of screen (see `HomeSizes`).
abstract final class BundleSizes {
  /// The cover's width / height on a card (the cover follows the card's
  /// width, so a wide grid cell gets a taller picture, not empty space).
  static const double coverAspect = 2;

  /// A card's text under the cover: name, one line of description, the
  /// divider and the price line, with their padding. A card with a given
  /// height gives the cover what this leaves.
  static const double cardTextHeight = 104;

  /// A card in the home row (the grid gives its own width).
  static double get homeCardWidth =>
      AppLayout.pick(phone: 0.8.sw, tablet: 330, desktop: 350);

  /// The home row's cards (all the same height, the row needs one).
  static double get homeCardHeight =>
      homeCardWidth / coverAspect + cardTextHeight;

  /// The grid's narrowest card before a column is dropped.
  static double get gridMinWidth =>
      AppLayout.pick(phone: 300, tablet: 300, desktop: 320);
}

final NumberFormat _money = NumberFormat('#,##0.##', 'en');

/// «120,000».
String bundleMoney(num value) => _money.format(value);

/// «120,000 ل.س».
String bundleMoneyWithCurrency(num value) => '${bundleMoney(value)} ل.س';

/// «20%» (no «.0»).
String bundlePercent(num value) =>
    '${value == value.roundToDouble() ? value.round() : value.toStringAsFixed(1)}%';

/// Count of courses as the product owner wants it on every bundle:
/// «1 كورس», «2 كورس», «3 كورس»… (number first, «كورس» always).
String coursesCountLabel(int count) => '$count كورس';

/// Days left until [date] (0 today, negative when past).
int daysUntil(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final start = DateTime(today.year, today.month, today.day);
  final end = DateTime(date.year, date.month, date.day);
  return end.difference(start).inDays;
}

/// The availability line of a bundle: «متاحة حتى 1/2/2027», or the days left
/// when it ends within a week. [soon] is true for the latter.
({String text, bool soon})? bundleExpiryHint(DateTime? expiresAt) {
  if (expiresAt == null) return null;
  final days = daysUntil(expiresAt);
  if (days < 0) return (text: 'انتهى عرض الباقة', soon: true);
  if (days == 0) return (text: 'ينتهي العرض اليوم', soon: true);
  if (days == 1) return (text: 'ينتهي العرض غداً', soon: true);
  if (days <= 7) {
    return (
      text: days == 2 ? 'ينتهي العرض بعد يومين' : 'ينتهي العرض بعد $days أيام',
      soon: true,
    );
  }
  return (text: 'متاحة حتى ${expiresAt.dmy}', soon: false);
}
