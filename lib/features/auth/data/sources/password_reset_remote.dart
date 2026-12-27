import 'package:dartz/dartz.dart';

import '../../../../core/api/client_config.dart';
import '../../../../core/api/detect_server.dart';
import '../../../../core/api/handling_exception.dart';
import '../../../../core/api/methods/get.dart';
import '../../../../core/api/methods/post.dart';
import '../../../../core/common/constant/configuration/url_routes.dart';
import '../../../../core/error/failures.dart';

/// Whether the server's Telegram reset bot is on, and the link that opens it.
class TelegramResetInfo {
  const TelegramResetInfo({
    required this.enabled,
    this.botUsername,
    this.botUrl,
  });

  final bool enabled;
  final String? botUsername;
  final String? botUrl;

  bool get usable => enabled && (botUrl?.isNotEmpty ?? false);

  factory TelegramResetInfo.fromJson(dynamic json) {
    final map = json is Map ? json : const {};
    return TelegramResetInfo(
      enabled: map['enabled'] == true,
      botUsername: map['botUsername']?.toString(),
      botUrl: map['botUrl']?.toString(),
    );
  }
}

/// Forgotten password: the bot sends a 6-digit code to the owner of the
/// account's number, `verify` trades it for a reset token, `complete` sets
/// the new password (and signs out every other session). No sign-in needed.
class PasswordResetRemote with HandlingExceptionRequest {
  Future<Either<Failure, TelegramResetInfo>> telegramInfo() {
    return handlingExceptionRequest(
      tryCall: () => GetClient<TelegramResetInfo>(
        serverName: ServerName.master,
        requestPrams: RequestConfig(
          endpoint: EndPoints.passwordResetTelegramEP,
          response: ResponseValue(fromJson: TelegramResetInfo.fromJson),
        ),
      )(),
    );
  }

  /// Returns the reset token.
  Future<Either<Failure, String>> verifyCode({
    required String phone,
    required String code,
  }) {
    return handlingExceptionRequest(
      tryCall: () => PostClient<String>(
        serverName: ServerName.master,
        requestPrams: RequestConfig(
          endpoint: EndPoints.passwordResetVerifyEP,
          data: {'phone': phone, 'code': code},
          response: ResponseValue(
            fromJson: (json) => (json as Map)['resetToken'].toString(),
          ),
        ),
      )(),
    );
  }

  Future<Either<Failure, String>> complete({
    required String resetToken,
    required String newPassword,
  }) {
    return handlingExceptionRequest(
      tryCall: () => PostClient<String>(
        serverName: ServerName.master,
        requestPrams: RequestConfig(
          endpoint: EndPoints.passwordResetCompleteEP,
          data: {
            'resetToken': resetToken,
            'newPassword': newPassword,
            'confirmNewPassword': newPassword,
          },
          response: ResponseValue(
            fromJson: (json) =>
                (json is Map ? json['message'] : null)?.toString() ??
                'تم تغيير كلمة المرور.',
          ),
        ),
      )(),
    );
  }
}
