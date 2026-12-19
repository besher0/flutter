import 'dart:io';

import 'package:coursaty_student_and_teacher/core/api/client_config.dart';
import 'package:coursaty_student_and_teacher/core/api/detect_server.dart';
import 'package:coursaty_student_and_teacher/core/api/methods/get.dart';
import 'package:coursaty_student_and_teacher/core/api/methods/post.dart';
import 'package:coursaty_student_and_teacher/core/common/constant/configuration/url_routes.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

import '../models/bundle_models.dart';

@injectable
class BundlesRemoteDatasource {
  /// `GET bundles`. A signed-in student gets their own college; a guest
  /// sends [collegeId]. Null filters are left out (all years / semesters).
  Future<BundlesPage> getBundles({
    required int page,
    required int limit,
    String? collegeId,
    String? academicYearId,
    String? seasonId,
  }) {
    return GetClient<BundlesPage>(
      serverName: ServerName.master,
      requestPrams: RequestConfig(
        endpoint: EndPoints.bundles,
        queryParameters: {
          'page': '$page',
          'limit': '$limit',
          'sort': 'relevant',
          if (collegeId != null && collegeId.isNotEmpty) 'collegeId': collegeId,
          if (academicYearId != null) 'academicYearId': academicYearId,
          if (seasonId != null) 'seasonId': seasonId,
        },
        response: ResponseValue(fromJson: BundlesPage.fromJson),
      ),
    )();
  }

  Future<BundleDetailsModel> getBundleDetails(String id) {
    return GetClient<BundleDetailsModel>(
      serverName: ServerName.master,
      requestPrams: RequestConfig(
        endpoint: EndPoints.bundleDetails(id),
        response: ResponseValue(
          fromJson: (data) => BundleDetailsModel.fromJson(
            Map<String, dynamic>.from(data as Map),
          ),
        ),
      ),
    )();
  }

  Future<MyBundlesModel> getMyBundles() {
    return GetClient<MyBundlesModel>(
      serverName: ServerName.master,
      requestPrams: RequestConfig(
        endpoint: EndPoints.myBundles,
        response: ResponseValue(fromJson: MyBundlesModel.fromJson),
      ),
    )();
  }

  /// A bundle's Sham Cash receipt: `bundleId`, `file` and an optional
  /// `note`, like a course receipt.
  Future<BundleRequestSummary> submitReceipt({
    required String bundleId,
    required File file,
    String? note,
    ProgressCallback? onSendProgress,
  }) async {
    final formData = FormData.fromMap({
      'bundleId': bundleId,
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.uri.pathSegments.last,
      ),
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    return PostClient<BundleRequestSummary>(
      serverName: ServerName.master,
      onSendProgress: onSendProgress,
      requestPrams: RequestConfig(
        endpoint: EndPoints.createBundleRequestWithReceipt,
        data: formData,
        response: ResponseValue(fromJson: BundleRequestSummary.fromJson),
      ),
    )();
  }
}
