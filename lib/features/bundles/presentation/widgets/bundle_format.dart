import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import '../../../../core/platform/app_layout.dart';
import '../../../../core/utils/extensions/date_time.dart';

/// Sizes of the bundle cards by the kind of screen (see `HomeSizes`).
abstract final class BundleSizes {
  /// A card in the home row and in the bundles page's grid.
  static double get cardHeight =>
      AppLayout.pick(phone: 322, tablet: 340, desktop: 350);

  /// A card in the home row (the grid gives its own width).
  static double get homeCardWidth =>
      AppLayout.pick(phone: 0.8.sw, tablet: 330, desktop: 350);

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

/// Arabic count of courses: «كورس واحد», «كورسان», «5 كورسات», «12 كورس».
String coursesCountLabel(int count) {
  if (count == 1) return 'كورس واحد';
  if (count == 2) return 'كورسان';
  if (count >= 3 && count <= 10) return '$count كورسات';
  return '$count كورس';
}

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
