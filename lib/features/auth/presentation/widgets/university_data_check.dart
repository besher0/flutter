import '../../../../core/enums/request_status.dart';

/// One list of the sign-up's university step (universities, colleges,
/// departments or years): how its request went, the ids it offers and the
/// one chosen.
class AcademicChoice {
  const AcademicChoice({
    required this.status,
    required this.ids,
    required this.chosen,
  });

  final Status status;
  final Iterable<String?> ids;
  final String chosen;

  bool get isChosen => chosen.isNotEmpty && ids.contains(chosen);
}

/// What the sign-up's university step still lacks, as a message for the
/// user; null when it is complete.
///
/// ⚠️ The step's own validators are not enough: a list that is still loading
/// (or failed to load) shows no field at all, so the form validated and
/// students reached the review page with no university, college or year.
/// A choice also only counts if it is in the list shown now (changing the
/// university must not leave the old college or year behind).
String? missingUniversityData({
  required bool isForTeacher,
  required AcademicChoice university,
  required AcademicChoice college,
  required AcademicChoice department,
  required AcademicChoice year,
}) {
  String? pending(Status status, String what) {
    if (status.isSuccess) return null;
    if (status.isFailed) return 'تعذر تحميل $what، أعد المحاولة ثم اختر';
    if (status.isLoading) return 'انتظر تحميل $what';
    return null; // not asked for yet: the choice before it is missing
  }

  final universityIssue =
      pending(university.status, 'الجامعات') ??
      (university.isChosen ? null : 'اختر الجامعة');
  if (universityIssue != null) return universityIssue;

  final collegeIssue =
      pending(college.status, 'الكليات') ??
      (college.isChosen ? null : 'اختر الكلية');
  if (collegeIssue != null) return collegeIssue;

  // A college may have no departments; when it has, one must be chosen.
  final departmentIssue =
      pending(department.status, 'الأقسام') ??
      (!department.status.isSuccess
          ? 'اختر الكلية'
          : department.ids.isEmpty || department.isChosen
          ? null
          : 'اختر القسم');
  if (departmentIssue != null) return departmentIssue;

  if (isForTeacher) return null;
  return pending(year.status, 'السنوات') ??
      (year.isChosen ? null : 'اختر السنة');
}
