import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../data/models/customer_service_model.dart';
import '../../data/models/scan_code_result.dart';

abstract class AppRepository {
  Future<Either<Failure, CustomerServiceModel>> getCustomerService();
  Future<Either<Failure, ScanCodeResult>> scanCode(String code);
}
