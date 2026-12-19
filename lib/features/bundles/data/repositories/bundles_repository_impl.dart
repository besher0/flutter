import 'dart:io';

import 'package:coursaty_student_and_teacher/core/api/api.dart';
import 'package:coursaty_student_and_teacher/core/error/failures.dart';
import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../domain/repositories/bundles_repository.dart';
import '../models/bundle_models.dart';
import '../sources/bundles_remote_datasource.dart';

@LazySingleton(as: BundlesRepository)
class BundlesRepositoryImpl extends BundlesRepository
    with HandlingExceptionRequest {
  BundlesRepositoryImpl(this._datasource);

  final BundlesRemoteDatasource _datasource;

  @override
  Future<Either<Failure, BundlesPage>> getBundles({
    required int page,
    required int limit,
    String? collegeId,
    String? academicYearId,
    String? seasonId,
  }) => handlingExceptionRequest(
    tryCall: () => _datasource.getBundles(
      page: page,
      limit: limit,
      collegeId: collegeId,
      academicYearId: academicYearId,
      seasonId: seasonId,
    ),
  );

  @override
  Future<Either<Failure, BundleDetailsModel>> getBundleDetails(String id) =>
      handlingExceptionRequest(tryCall: () => _datasource.getBundleDetails(id));

  @override
  Future<Either<Failure, MyBundlesModel>> getMyBundles() =>
      handlingExceptionRequest(tryCall: _datasource.getMyBundles);

  @override
  Future<Either<Failure, BundleRequestSummary>> submitReceipt({
    required String bundleId,
    required File file,
    String? note,
    void Function(int sent, int total)? onSendProgress,
  }) => handlingExceptionRequest(
    tryCall: () => _datasource.submitReceipt(
      bundleId: bundleId,
      file: file,
      note: note,
      onSendProgress: onSendProgress,
    ),
  );
}
