import 'package:coursaty_student_and_teacher/core/error/failures.dart';
import 'package:coursaty_student_and_teacher/core/use_case/use_case.dart';
import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../data/models/bundle_models.dart';
import '../repositories/bundles_repository.dart';

@injectable
class GetMyBundlesUsecase extends UseCase<MyBundlesModel, NoParams> {
  GetMyBundlesUsecase(this._repository);
  final BundlesRepository _repository;

  @override
  Future<Either<Failure, MyBundlesModel>> call(NoParams params) =>
      _repository.getMyBundles();
}
