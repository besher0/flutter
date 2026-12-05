import 'package:coursaty_student_and_teacher/features/teachers/data/model/teacher_model.dart';
import 'package:coursaty_student_and_teacher/features/teachers/presentation/widgets/teacher_card.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/platform/app_layout.dart';
import '../../../../core/routes/router.dart';

class TeachersGrid extends StatelessWidget {
  const TeachersGrid({super.key, required this.teachers, this.paddingValue});

  final List<Teacher> teachers;
  final double? paddingValue;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: EdgeInsets.symmetric(horizontal: paddingValue ?? 16),
      gridDelegate: teachersGridDelegate(context),
      itemCount: teachers.length,
      itemBuilder: (context, i) {
        final teacher = teachers[i];
        return TeacherCard(
          id: teacher.id ?? '',
          name: teacher.name ?? '',
          imageUrl: teacher.image ?? '',
          coursesCount: (teacher.coursesCount ?? 0).toString(),
          likesCount: (teacher.likesCount ?? 0).toString(),
          onTap: () {
            context.push(
              '${GRouter.config.applicationRoutes.teacherDetails}/${teacher.id}/${teacher.name}',
            );
          },
        );
      },
    );
  }
}

/// The teachers grid's layout (also its loading skeleton). Phones: two
/// columns of the phone card's shape. A wide desktop window: as many columns
/// as fit cards of at least 200 px, each the phone card's height (two
/// stretched columns made every card about 520 × 680 px there).
SliverGridDelegate teachersGridDelegate(BuildContext context) {
  if (AppLayout.isWide(context)) {
    return const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 230,
      mainAxisExtent: 250,
      mainAxisSpacing: 15,
      crossAxisSpacing: 15,
    );
  }
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    mainAxisSpacing: 15,
    crossAxisSpacing: 15,
    childAspectRatio: (173 / 225).r,
  );
}
