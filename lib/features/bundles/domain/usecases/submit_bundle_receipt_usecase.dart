import 'dart:io';

import 'package:coursaty_student_and_teacher/core/error/failures.dart';
import 'package:coursaty_student_and_teacher/core/use_case/use_case.dart';
import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../data/models/bundle_models.dart';
import '../repositories/bundles_repository.dart';

class SubmitBundleReceiptParams {
  const SubmitBundleReceiptParams({
    required this.bundleId,
    required this.file,
    this.note,
    this.onSendProgress,
  });

  final String bundleId;
  final File file;
  final String? note;
  final void Function(int sent, int total)? onSendProgress;
}

@injectable
class SubmitBundleReceiptUsecase
    extends UseCase<BundleRequestSummary, SubmitBundleReceiptParams> {
  SubmitBundleReceiptUsecase(this._repository);
  final BundlesRepository _repository;

  @override
  Future<Either<Failure, BundleRequestSummary>> call(
    SubmitBundleReceiptParams params,
  ) => _repository.submitReceipt(
    bundleId: params.bundleId,
    file: params.file,
    note: params.note,
    onSendProgress: params.onSendProgress,
  );
}
