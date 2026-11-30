import '../../../../core/api/client_config.dart';
import '../../../../core/api/methods/post.dart';
import '../../../../core/common/constant/configuration/url_routes.dart';
import '../../../../services/device_info_service.dart';
import '../model/lecture_details_model.dart';

/// Where and how to read one lecture file.
class FileAccess {
  const FileAccess({required this.url, this.headers = const {}});

  /// The gateway URL (protected files) or the stored link (before the
  /// protection is switched on).
  final String url;

  /// The session header for the gateway; empty for a plain link.
  final Map<String, String> headers;

  factory FileAccess.fromJson(Map<String, dynamic> json) {
    final header = json['accessHeader'] as String?;
    final token = json['accessToken'] as String?;
    return FileAccess(
      url: json['url'] as String? ?? '',
      headers: header != null && token != null ? {header: token} : const {},
    );
  }
}

/// Lecture files are read like videos: the server hands out a short-lived
/// session per file (`POST lectures/files/:id/access-session`) and the gateway
/// only answers with its token in a header, so a copied link opens nothing.
abstract final class FileAccessService {
  static Future<FileAccess> open(FileElement file) async {
    final id = file.id;
    if (id == null) {
      final url = file.fileUrl;
      if (url == null) throw StateError('file without id or link');
      return FileAccess(url: url);
    }
    final request = PostClient<FileAccess>(
      requestPrams: RequestConfig(
        endpoint: EndPoints.fileAccessSession(fileId: id),
        data: {'deviceId': DeviceInfoService.getDeviceId()},
        response: ResponseValue(
          fromJson: (json) => FileAccess.fromJson(json as Map<String, dynamic>),
        ),
      ),
    );
    try {
      final access = await request();
      if (access.url.isEmpty) throw StateError('no file access');
      return access;
    } catch (error) {
      // A server without access sessions yet (before its update): the link it
      // still sends works. Protected files come without a link, so there is
      // no way around a refused session.
      final url = file.fileUrl;
      if (file.accessMode != 'session' && url != null && url.isNotEmpty) {
        return FileAccess(url: url);
      }
      rethrow;
    }
  }
}
