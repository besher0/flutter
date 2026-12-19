/// What `POST financials/subscriptions/subscribe` answered for a code: a
/// course code gives the course; a bundle code gives the bundle (and its
/// first course in [courseId]).
class ScanCodeResult {
  const ScanCodeResult({this.courseId, this.bundleId, this.bundleName});

  final String? courseId;
  final String? bundleId;
  final String? bundleName;

  bool get isBundle => bundleId != null && bundleId!.isNotEmpty;

  factory ScanCodeResult.fromJson(dynamic data) {
    final json = data is Map ? data : const {};
    String? text(dynamic value) {
      final result = value?.toString().trim();
      return result == null || result.isEmpty ? null : result;
    }

    final bundle = json['bundle'] is Map ? json['bundle'] as Map : null;
    return ScanCodeResult(
      courseId: text(json['courseId']),
      bundleId: text(json['bundleId'] ?? bundle?['id']),
      bundleName: text(json['bundleName'] ?? bundle?['name']),
    );
  }
}
