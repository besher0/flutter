import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/use_case/use_case.dart';
import '../repository/auth_repository.dart';

@injectable
class ChangePasswordUsecase extends UseCase<bool, ChangePasswordParams> {
  final AuthRepository repository;

  ChangePasswordUsecase(this.repository);

  @override
  Future<Either<Failure, bool>> call(ChangePasswordParams param) {
    return repository.changePassword(param);
  }
}

/// A signed-in user changes the password with the new one only (the server
/// no longer asks for the current one).
class ChangePasswordParams {
  final String newPassword;

  ChangePasswordParams({required this.newPassword});

  Map<String, dynamic> get data => {
    "newPassword": newPassword,
    "confirmNewPassword": newPassword,
  };
}
