import 'package:coursaty_student_and_teacher/core/error/failures.dart';
import 'package:coursaty_student_and_teacher/core/use_case/use_case.dart';
import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../data/models/bundle_models.dart';
import '../repositories/bundles_repository.dart';

class GetBundlesParams {
  const GetBundlesParams({
    required this.page,
    required this.limit,
    this.collegeId,
    this.academicYearId,
    this.seasonId,
  });

  final int page;
  final int limit;
  final String? collegeId;
  final String? academicYearId;
  final String? seasonId;
}

@injectable
class GetBundlesUsecase extends UseCase<BundlesPage, GetBundlesParams> {
  GetBundlesUsecase(this._repository);
  final BundlesRepository _repository;

  @override
  Future<Either<Failure, BundlesPage>> call(GetBundlesParams params) =>
      _repository.getBundles(
        page: params.page,
        limit: params.limit,
        collegeId: params.collegeId,
        academicYearId: params.academicYearId,
        seasonId: params.seasonId,
      );
}
