import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';

/// Where the subscribe button was, while the student's receipt waits for
/// the admin (a course or a bundle).
class PendingRequestNotice extends StatelessWidget {
  const PendingRequestNotice({super.key});

  static const text = 'طلبك قيد المعالجة، سيتم الموافقة عليه في أقل من 24 ساعة';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            size: 22,
            color: AppColors.secondary,
          ),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface.withValues(alpha: 0.8),
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}
