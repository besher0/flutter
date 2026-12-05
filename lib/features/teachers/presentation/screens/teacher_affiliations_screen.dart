import 'package:coursaty_student_and_teacher/app/widgets/title_app_bar.dart';
import 'package:coursaty_student_and_teacher/core/theme/app_colors.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/teachers/domain/use_case/add_or_remove_affiliations_usecase.dart';
import 'package:coursaty_student_and_teacher/features/teachers/presentation/bloc/teachers_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/model/teacher_affilations_model.dart';
import 'add_affiliation_screen.dart';
import '../widgets/teachers_skeletons.dart';

class TeacherAffiliationsScreen extends StatefulWidget {
  const TeacherAffiliationsScreen({super.key});

  @override
  State<TeacherAffiliationsScreen> createState() =>
      _TeacherAffiliationsScreenState();
}

class _TeacherAffiliationsScreenState extends State<TeacherAffiliationsScreen> {
  @override
  void initState() {
    super.initState();

    BlocProvider.of<TeachersBloc>(context).add(GetTeacherAffiliations());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TitleAppBar(title: "الانتماءات الجامعية"),

      // floatingActionButton: FloatingActionButton.extended(
      //   backgroundColor: context.colorScheme.primary,
      //   onPressed: () {
      //     context.pushPage(AddAffiliationScreen());
      //   },
      //   icon: const Icon(Icons.add),
      //   label: Text(
      //     "إضافة انتماء",
      //     style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
      //   ),
      // ),
      body: BlocBuilder<TeachersBloc, TeachersState>(
        buildWhen: (p, c) => p.affiliationsStatus != c.affiliationsStatus,
        builder: (context, state) {
          final affiliations = state.affiliations ?? [];

          // Skeleton only for the first load; a refresh keeps the list.
          return state.affiliationsStatus.isLoading && affiliations.isEmpty
              ? const AffiliationListSkeleton()
              : affiliations.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد انتماءات جامعية',
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: context.colorScheme.primary,
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () async {
                    BlocProvider.of<TeachersBloc>(
                      context,
                    ).add(GetTeacherAffiliations());
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: affiliations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final affiliation = affiliations[index];

                      return _AffiliationCard(
                        affiliation: affiliation,
                        index: index,
                      );
                    },
                  ),
                );
        },
      ),
    );
  }
}

class _AffiliationCard extends StatelessWidget {
  const _AffiliationCard({required this.affiliation, required this.index});

  final TeacherAffiliationsResponseModel affiliation;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final color = (index & 1 == 0) ? scheme.primary : AppColors.secondary;
    final department = affiliation.department?.name;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: scheme.surface,
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.account_balance_rounded, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  affiliation.university?.name ?? 'جامعة غير معروفة',
                  style: GoogleFonts.cairo(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _InfoChip(
                      icon: Icons.apartment_rounded,
                      text: affiliation.college?.name ?? '-',
                    ),
                    if (department != null && department.isNotEmpty)
                      _InfoChip(icon: Icons.category_rounded, text: department),
                    _InfoChip(
                      icon: Icons.event_rounded,
                      text: 'أضيفت في ${_formatDate(affiliation.createdAt)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: scheme.primary),
          const SizedBox(width: 6),
          Text(
            text,
            style: GoogleFonts.cairo(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}

class DeleteAffiliationConfirmationDialog extends StatelessWidget {
  const DeleteAffiliationConfirmationDialog({
    super.key,
    required this.universityId,
    required this.collegeId,
    this.departmentId,
  });

  final String universityId, collegeId;
  final String? departmentId;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: 340,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.close, color: Color(0xFFC61F1F)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),

              const SizedBox(height: 14),

              const Icon(
                Icons.delete_forever_rounded,
                color: Color(0xFFC61F1F),
                size: 40,
              ),

              const SizedBox(height: 14),

              Text(
                'هل أنت متأكد أنك تريد حذف هذا الانتماء؟',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 18),

              Container(
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFC61F1F),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0x40C61F1F),
                      offset: const Offset(0, 3),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      BlocProvider.of<TeachersBloc>(context).add(
                        AddOrDeleteTeacherAffiliations(
                          params: AddOrRemoveAffiliationsParams(
                            universityId: universityId,
                            collegeId: collegeId,
                            departmentId: departmentId,
                            isForDelete: true,
                          ),
                        ),
                      );

                      Navigator.pop(context);
                    },
                    child: Center(
                      child: Text(
                        'حذف الانتماء',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Container(
                height: 50,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.06),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(),
                    child: Center(
                      child: Text(
                        'رجوع',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: AppColors.greyDark,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return '-';

  return DateFormat('yyyy/MM/dd').format(date);
}
