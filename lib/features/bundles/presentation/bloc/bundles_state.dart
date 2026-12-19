part of 'bundles_bloc.dart';

const Object _keep = Object();

class BundlesState {
  const BundlesState({
    this.bundles = const PaginationModel.init(),
    this.filters = const BundleFilters(),
    this.yearId,
    this.seasonId,
    this.homeStatus = Status.init,
    this.homeBundles = const [],
    this.details = const {},
    this.detailsStatus = const {},
    this.myBundlesStatus = Status.init,
    this.myBundles,
    this.errorMessage = '',
  });

  /// The bundles page (next page to ask for in `page`).
  final PaginationModel<BundleCardModel> bundles;
  final BundleFilters filters;
  final String? yearId;
  final String? seasonId;

  final Status homeStatus;
  final List<BundleCardModel> homeBundles;

  /// Loaded bundle pages, by bundle id.
  final Map<String, BundleDetailsModel> details;
  final Map<String, Status> detailsStatus;

  final Status myBundlesStatus;
  final MyBundlesModel? myBundles;
  final String errorMessage;

  Status detailsStatusOf(String id) => detailsStatus[id] ?? Status.init;

  BundlesState copyWith({
    PaginationModel<BundleCardModel>? bundles,
    BundleFilters? filters,
    Object? yearId = _keep,
    Object? seasonId = _keep,
    Status? homeStatus,
    List<BundleCardModel>? homeBundles,
    Map<String, BundleDetailsModel>? details,
    Map<String, Status>? detailsStatus,
    Status? myBundlesStatus,
    MyBundlesModel? myBundles,
    String? errorMessage,
  }) => BundlesState(
    bundles: bundles ?? this.bundles,
    filters: filters ?? this.filters,
    yearId: identical(yearId, _keep) ? this.yearId : yearId as String?,
    seasonId: identical(seasonId, _keep) ? this.seasonId : seasonId as String?,
    homeStatus: homeStatus ?? this.homeStatus,
    homeBundles: homeBundles ?? this.homeBundles,
    details: details ?? this.details,
    detailsStatus: detailsStatus ?? this.detailsStatus,
    myBundlesStatus: myBundlesStatus ?? this.myBundlesStatus,
    myBundles: myBundles ?? this.myBundles,
    errorMessage: errorMessage ?? this.errorMessage,
  );
}
