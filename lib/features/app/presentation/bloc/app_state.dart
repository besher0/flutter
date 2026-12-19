part of 'app_bloc.dart';

class AppState {
  final Status scanCode, getCustomerService;
  final CustomerServiceModel? customerServiceModel;
  final String errorMessage;
  final bool isThemeLight;
  final String? currentScannedCourseId;

  /// The last activated code (course or bundle); a new one on every success.
  final ScanCodeResult? lastScanResult;

  AppState({
    this.getCustomerService = Status.init,
    this.scanCode = Status.init,
    this.customerServiceModel,
    this.errorMessage = '',
    this.isThemeLight = true,
    this.currentScannedCourseId,
    this.lastScanResult,
  });

  AppState copyWith({
    final Status? scanCode,
    getCustomerService,
    final CustomerServiceModel? customerServiceModel,
    final String? errorMessage,
    final String? currentScannedCourseId,
    final ScanCodeResult? lastScanResult,
    final bool? isThemeLight,
  }) {
    return AppState(
      scanCode: scanCode ?? this.scanCode,
      errorMessage: errorMessage ?? this.errorMessage,
      isThemeLight: isThemeLight ?? this.isThemeLight,
      currentScannedCourseId:
          currentScannedCourseId ?? this.currentScannedCourseId,
      lastScanResult: lastScanResult ?? this.lastScanResult,
      getCustomerService: getCustomerService ?? this.getCustomerService,
      customerServiceModel: customerServiceModel ?? this.customerServiceModel,
    );
  }
}
