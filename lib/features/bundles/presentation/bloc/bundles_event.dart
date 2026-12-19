part of 'bundles_bloc.dart';

sealed class BundlesEvent {}

/// The bundles page, from its first page, with the chosen filters.
class LoadBundles extends BundlesEvent {}

/// The next page of the bundles page (infinite scroll).
class LoadMoreBundles extends BundlesEvent {}

/// Year pill: null is «كل السنوات».
class SelectBundleYear extends BundlesEvent {
  SelectBundleYear(this.yearId);
  final String? yearId;
}

/// Semester pill: null is «كل الفصول».
class SelectBundleSeason extends BundlesEvent {
  SelectBundleSeason(this.seasonId);
  final String? seasonId;
}

/// The home page's row (first bundles of the student's college).
class LoadHomeBundles extends BundlesEvent {}

/// One bundle. [silent]: keep what is on screen while it reloads.
class LoadBundleDetails extends BundlesEvent {
  LoadBundleDetails(this.bundleId, {this.silent = false, this.done});
  final String bundleId;
  final bool silent;

  /// Completed when the answer (or the failure) is in (pull-to-refresh).
  final Completer<void>? done;
}

/// The student's bundles (subscriptions page).
class LoadMyBundles extends BundlesEvent {}

/// Something was bought (receipt sent, code activated, request reviewed):
/// reloads the student's bundles, the bundle itself and the lists.
class BundlePurchaseChanged extends BundlesEvent {
  BundlePurchaseChanged({this.bundleId});
  final String? bundleId;
}

class ClearBundlesState extends BundlesEvent {}
