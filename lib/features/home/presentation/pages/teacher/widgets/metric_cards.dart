import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../../core/common/constant/design/app_assets.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/platform/app_layout.dart';
import '../../../../../auth/presentation/bloc/auth_bloc.dart';

class RevenueHeroCard extends StatelessWidget {
  const RevenueHeroCard({
    super.key,
    required this.monthName,
    required this.total,
  });

  final String monthName;
  final String total;

  @override
  Widget build(BuildContext context) {
    final wide = AppLayout.hasSidebar(context);
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) => p.updateProfileStatus != c.updateProfileStatus,
      builder: (context, state) {
        return Container(
          height: wide ? 118 : 86,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [AppColors.primary, AppColors.primaryDarker],
            ),
            borderRadius: BorderRadius.circular(wide ? 18 : 12),
            boxShadow: wide
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              // A soft circle for depth.
              PositionedDirectional(
                end: -30,
                top: -40,
                child: Container(
                  width: wide ? 170 : 120,
                  height: wide ? 170 : 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إجمالي إيرادات شهر $monthName',
                            style: GoogleFonts.cairo(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: wide ? 15 : 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '$total ل.س',
                            style: GoogleFonts.cairo(
                              color: Colors.white,
                              fontSize: wide ? 30 : 20,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: wide ? 56 : 40,
                      height: wide ? 56 : 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(wide ? 16 : 12),
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          AppAssets.iconCoins,
                          width: wide ? 28 : 22,
                          height: wide ? 28 : 22,
                          colorFilter: const ColorFilter.mode(
                            AppColors.secondaryActive,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class SmallMetricCard extends StatelessWidget {
  const SmallMetricCard({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.amber = false,
  });

  final String value;
  final String label;

  /// The card's own icon; the layers icon when none is given.
  final IconData? icon;
  final bool amber;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wide = AppLayout.hasSidebar(context);
    final color = amber ? AppColors.secondary : scheme.primary;
    return Container(
      height: wide ? 96 : 86,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(wide ? 16 : 12),
        border: Border.all(color: color.withValues(alpha: 0.18)),
        boxShadow: wide
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      padding: EdgeInsets.all(wide ? 14 : 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value,
                  style: GoogleFonts.cairo(
                    color: color,
                    fontSize: wide ? 24 : 20,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: wide ? 13.5 : 14,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Align(
            alignment: AlignmentDirectional.topEnd,
            child: Container(
              width: wide ? 44 : 36,
              height: wide ? 44 : 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: icon != null
                    ? Icon(icon, color: color, size: wide ? 24 : 20)
                    : SvgPicture.asset(
                        AppAssets.iconLayers,
                        width: 20,
                        height: 20,
                        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
