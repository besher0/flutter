import 'dart:io';

import 'package:coursaty_student_and_teacher/core/error/failures.dart';
import 'package:dartz/dartz.dart';

import '../../data/models/bundle_models.dart';

abstract class BundlesRepository {
  Future<Either<Failure, BundlesPage>> getBundles({
    required int page,
    required int limit,
    String? collegeId,
    String? academicYearId,
    String? seasonId,
  });

  Future<Either<Failure, BundleDetailsModel>> getBundleDetails(String id);

  Future<Either<Failure, MyBundlesModel>> getMyBundles();

  Future<Either<Failure, BundleRequestSummary>> submitReceipt({
    required String bundleId,
    required File file,
    String? note,
    void Function(int sent, int total)? onSendProgress,
  });
}
