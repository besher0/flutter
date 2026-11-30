import 'package:coursaty_student_and_teacher/app/widgets/title_app_bar.dart';
import 'package:coursaty_student_and_teacher/core/theme/app_colors.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/teachers/data/model/teacher_withdrawal_model.dart';
import 'package:coursaty_student_and_teacher/features/teachers/presentation/bloc/teachers_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../widgets/teachers_skeletons.dart';
import '../../../../app/widgets/revenue_widgets.dart';
import '../../../../app/widgets/loading_indicator/inline_loader.dart';
import '../../../../app/widgets/try_again_widget.dart';

class TeacherWithdrawalsScreen extends StatefulWidget {
  const TeacherWithdrawalsScreen({super.key});

  @override
  State<TeacherWithdrawalsScreen> createState() =>
      _TeacherWithdrawalsScreenState();
}

class _TeacherWithdrawalsScreenState extends State<TeacherWithdrawalsScreen> {
  @override
  void initState() {
    super.initState();

    BlocProvider.of<TeachersBloc>(
      context,
    ).add(GetWithdrawalsEvent(reset: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TitleAppBar(title: "السحوبات المالية"),
      body: SafeArea(
        child: BlocBuilder<TeachersBloc, TeachersState>(
          buildWhen: (p, c) =>
              p.withdrawalsPagination.paginationStatus !=
              c.withdrawalsPagination.paginationStatus,
          builder: (context, state) {
            final model = state.teacherWithdrawalModel;
            final withdrawals = model?.withdrawals ?? [];

            final page = state.withdrawalsPagination;
            return page.items.isEmpty && (page.isLoading || page.isInitial)
                ? const WithdrawalsSkeleton()
                : page.items.isEmpty && page.isFailure
                ? Center(
                    child: TryAgainWidget(
                      onPress: () => BlocProvider.of<TeachersBloc>(
                        context,
                      ).add(GetWithdrawalsEvent(reset: true)),
                    ),
                  )
                : withdrawals.isEmpty
                ? Center(
                    child: Text(
                      'لا توجد بيانات سحب',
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
                      ).add(GetWithdrawalsEvent(reset: true));
                    },
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (scrollInfo) {
                        final current = context
                            .read<TeachersBloc>()
                            .state
                            .withdrawalsPagination;
                        if (!current.isLoading &&
                            !current.hasReachedMax &&
                            scrollInfo.metrics.pixels >=
                                (0.7 * scrollInfo.metrics.maxScrollExtent)) {
                          BlocProvider.of<TeachersBloc>(
                            context,
                          ).add(GetWithdrawalsEvent(reset: false));
                        }
                        return false;
                      },
                      child: CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.all(16),
                            sliver: SliverToBoxAdapter(
                              child: _WithdrawalSummaryCard(model: model),
                            ),
                          ),

                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverList.separated(
                              itemCount: withdrawals.length,
                              itemBuilder: (context, index) {
                                final withdrawal = withdrawals[index];

                                return _WithdrawalCard(
                                  withdrawal: withdrawal,
                                  index: index,
                                );
                              },
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 14),
                            ),
                          ),

                          SliverToBoxAdapter(
                            child:
                                state.withdrawalsPagination.isLoading &&
                                    state.withdrawalsPagination.items.isNotEmpty
                                ? const ListEndLoader()
                                : SizedBox.shrink(),
                          ),
                          const SliverToBoxAdapter(child: SizedBox(height: 20)),
                        ],
                      ),
                    ),
                  );
          },
        ),
      ),
    );
  }
}

/// The totals, as the revenue page's figure tiles.
class _WithdrawalSummaryCard extends StatelessWidget {
  const _WithdrawalSummaryCard({required this.model});

  final TeacherWithdrawalModel? model;

  @override
  Widget build(BuildContext context) {
    return RevenueStatGrid(
      stats: [
        RevenueStat(
          'إجمالي الأرباح',
          '${(model?.teacherEarnings ?? 0).toStringAsFixed(2)} ل.س',
          Icons.trending_up_rounded,
        ),
        RevenueStat(
          'المبلغ المتبقي',
          '${(model?.remainingAmount ?? 0).toStringAsFixed(2)} ل.س',
          Icons.account_balance_wallet_rounded,
          hint: 'المتاح للسحب',
        ),
        RevenueStat(
          'المبلغ المسحوب',
          '${model?.withdrawnAmount ?? 0} ل.س',
          Icons.call_made_rounded,
        ),
        RevenueStat(
          'عدد السحوبات',
          '${model?.pagination?.total ?? 0}',
          Icons.receipt_long_rounded,
        ),
      ],
    );
  }
}

/// One withdrawal: amount, date and reference, with its status.
class _WithdrawalCard extends StatelessWidget {
  const _WithdrawalCard({required this.withdrawal, required this.index});

  final Withdrawal withdrawal;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final status = _statusColor(withdrawal.status, scheme);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: scheme.surface,
        border: Border.all(color: scheme.primary.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: status.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.payments_rounded, color: status),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${withdrawal.amount ?? 0} ل.س',
                  style: GoogleFonts.cairo(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                    height: 1.3,
                  ),
                ),
                Text(
                  'تاريخ السحب: ${_formatDate(withdrawal.createdAt)}',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: AppColors.greyDark,
                  ),
                ),
                if (withdrawal.id != null)
                  Text(
                    'رقم العملية: ${withdrawal.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 11.5,
                      color: AppColors.greyDark,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: status.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _mapStatus(withdrawal.status),
              style: GoogleFonts.cairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: status,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _statusColor(String? status, ColorScheme scheme) {
  switch (status?.toLowerCase()) {
    case 'pending':
      return AppColors.secondary;
    case 'rejected':
      return AppColors.red;
    case 'approved':
      return const Color(0xFF2E9E5B);
    default:
      return scheme.primary;
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return '-';

  return DateFormat('yyyy/MM/dd').format(date);
}

String _mapStatus(String? status) {
  switch (status?.toLowerCase()) {
    case 'pending':
      return 'قيد الانتظار';

    case 'approved':
      return 'مكتمل';

    case 'rejected':
      return 'مرفوض';

    case 'cancelled':
      return 'ملغي';

    default:
      return status ?? '-';
  }
}
