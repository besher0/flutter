import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:coursaty_student_and_teacher/core/enums/request_status.dart';
import 'package:coursaty_student_and_teacher/core/models/pagination_model.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/core/use_case/use_case.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

import '../../data/models/bundle_models.dart';
import '../../domain/usecases/get_bundle_details_usecase.dart';
import '../../domain/usecases/get_bundles_usecase.dart';
import '../../domain/usecases/get_my_bundles_usecase.dart';

part 'bundles_event.dart';
part 'bundles_state.dart';

/// Bundles (باقات): the bundles page, the home row, bundle pages and the
/// student's bundles. Global like the other feature blocs.
@LazySingleton()
class BundlesBloc extends Bloc<BundlesEvent, BundlesState> {
  BundlesBloc(this._getBundles, this._getDetails, this._getMyBundles)
    : super(const BundlesState()) {
    on<LoadBundles>(_onLoadBundles);
    on<LoadMoreBundles>(_onLoadMore, transformer: droppable());
    on<SelectBundleYear>(_onSelectYear);
    on<SelectBundleSeason>(_onSelectSeason);
    on<LoadHomeBundles>(_onLoadHome, transformer: droppable());
    on<LoadBundleDetails>(_onLoadDetails);
    on<LoadMyBundles>(_onLoadMyBundles, transformer: restartable());
    on<BundlePurchaseChanged>(_onPurchaseChanged);
    on<ClearBundlesState>((_, emit) {
      _generation++;
      emit(const BundlesState());
    });
  }

  final GetBundlesUsecase _getBundles;
  final GetBundleDetailsUsecase _getDetails;
  final GetMyBundlesUsecase _getMyBundles;

  static const int pageSize = 20;
  static const int homeCount = 5;

  /// Bumped by every new first page: a late answer for older filters (or a
  /// late next page) is dropped.
  int _generation = 0;

  /// A guest's college (a signed-in student's comes from the server).
  String? get _collegeId {
    final prefs = GetIt.I<PrefsRepository>();
    return prefs.isGuest ? prefs.collegeId : null;
  }

  GetBundlesParams _params(int page, {int limit = pageSize}) =>
      GetBundlesParams(
        page: page,
        limit: limit,
        collegeId: _collegeId,
        academicYearId: state.yearId,
        seasonId: state.seasonId,
      );

  Future<void> _loadFirstPage(Emitter<BundlesState> emit) async {
    final generation = ++_generation;
    emit(
      state.copyWith(
        bundles: state.bundles.copyWith(
          paginationStatus: PaginationStatus.loading,
        ),
      ),
    );
    final result = await _getBundles(_params(1));
    if (generation != _generation || isClosed) return;
    result.fold(
      (failure) => emit(
        state.copyWith(
          bundles: state.bundles.copyWith(
            paginationStatus: PaginationStatus.failure,
          ),
          errorMessage: failure.message,
        ),
      ),
      (page) => emit(
        state.copyWith(
          bundles: PaginationModel(
            items: page.items,
            page: 2,
            paginationStatus: PaginationStatus.success,
            hasReachedMax: !page.hasMore,
          ),
          filters: page.filters,
        ),
      ),
    );
  }

  Future<void> _onLoadBundles(LoadBundles event, Emitter<BundlesState> emit) =>
      _loadFirstPage(emit);

  Future<void> _onSelectYear(
    SelectBundleYear event,
    Emitter<BundlesState> emit,
  ) async {
    if (event.yearId == state.yearId) return;
    // A new list: start from its top with the first page's skeleton.
    emit(
      state.copyWith(
        yearId: event.yearId,
        bundles: const PaginationModel.init(),
      ),
    );
    await _loadFirstPage(emit);
  }

  Future<void> _onSelectSeason(
    SelectBundleSeason event,
    Emitter<BundlesState> emit,
  ) async {
    if (event.seasonId == state.seasonId) return;
    emit(
      state.copyWith(
        seasonId: event.seasonId,
        bundles: const PaginationModel.init(),
      ),
    );
    await _loadFirstPage(emit);
  }

  Future<void> _onLoadMore(
    LoadMoreBundles event,
    Emitter<BundlesState> emit,
  ) async {
    final current = state.bundles;
    if (current.hasReachedMax || current.isLoading || current.items.isEmpty) {
      return;
    }
    final generation = _generation;
    emit(
      state.copyWith(
        bundles: current.copyWith(paginationStatus: PaginationStatus.loading),
      ),
    );
    final result = await _getBundles(_params(current.page));
    if (generation != _generation || isClosed) return;
    result.fold(
      (failure) => emit(
        state.copyWith(
          bundles: state.bundles.copyWith(
            paginationStatus: PaginationStatus.failure,
          ),
          errorMessage: failure.message,
        ),
      ),
      (page) {
        // The server may shift items between pages: no duplicates.
        final known = state.bundles.items.map((item) => item.id).toSet();
        emit(
          state.copyWith(
            bundles: PaginationModel(
              items: [
                ...state.bundles.items,
                ...page.items.where((item) => !known.contains(item.id)),
              ],
              page: current.page + 1,
              paginationStatus: PaginationStatus.success,
              hasReachedMax: !page.hasMore,
            ),
            filters: page.filters,
          ),
        );
      },
    );
  }

  Future<void> _onLoadHome(
    LoadHomeBundles event,
    Emitter<BundlesState> emit,
  ) async {
    emit(state.copyWith(homeStatus: Status.loading));
    final result = await _getBundles(
      GetBundlesParams(page: 1, limit: homeCount, collegeId: _collegeId),
    );
    result.fold(
      (failure) => emit(
        state.copyWith(
          homeStatus: Status.failure,
          errorMessage: failure.message,
        ),
      ),
      (page) => emit(
        state.copyWith(
          homeStatus: Status.loaded,
          homeBundles: page.items.take(homeCount).toList(),
        ),
      ),
    );
  }

  Future<void> _onLoadDetails(
    LoadBundleDetails event,
    Emitter<BundlesState> emit,
  ) async {
    final id = event.bundleId;
    final hasData = state.details.containsKey(id);
    emit(
      state.copyWith(
        detailsStatus: {
          ...state.detailsStatus,
          // A silent reload keeps the page (and its «loaded» look).
          id: event.silent && hasData ? Status.loaded : Status.loading,
        },
      ),
    );
    final result = await _getDetails(id);
    if (!(event.done?.isCompleted ?? true)) event.done!.complete();
    if (isClosed) return;
    result.fold(
      (failure) => emit(
        state.copyWith(
          detailsStatus: {
            ...state.detailsStatus,
            // A failed silent reload keeps the page shown.
            id: event.silent && hasData ? Status.loaded : Status.failure,
          },
          errorMessage: failure.message,
        ),
      ),
      (details) => emit(
        state.copyWith(
          details: {...state.details, id: details},
          detailsStatus: {...state.detailsStatus, id: Status.loaded},
        ),
      ),
    );
  }

  Future<void> _onLoadMyBundles(
    LoadMyBundles event,
    Emitter<BundlesState> emit,
  ) async {
    final prefs = GetIt.I<PrefsRepository>();
    // Guests and teachers have no bundles of their own.
    if (prefs.isGuest || prefs.token == null || !prefs.isStudent) return;
    emit(state.copyWith(myBundlesStatus: Status.loading));
    final result = await _getMyBundles(NoParams());
    result.fold(
      (failure) => emit(
        state.copyWith(
          myBundlesStatus: Status.failure,
          errorMessage: failure.message,
        ),
      ),
      (bundles) => emit(
        state.copyWith(myBundlesStatus: Status.loaded, myBundles: bundles),
      ),
    );
  }

  void _onPurchaseChanged(
    BundlePurchaseChanged event,
    Emitter<BundlesState> emit,
  ) {
    add(LoadMyBundles());
    final id = event.bundleId;
    if (id != null && id.isNotEmpty) {
      add(LoadBundleDetails(id, silent: true));
    }
  }
}
