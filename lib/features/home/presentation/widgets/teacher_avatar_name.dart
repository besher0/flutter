import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/platform/app_layout.dart';
import '../../../../core/theme/app_colors.dart';
import 'home_sizes.dart';
import '../../../../app/widgets/skeleton/skeleton.dart';

/// Compact teacher item for horizontal list: circular avatar + name.
/// Matches Figma Frame 2147225141 (e.g. 91:5551).
class TeacherAvatarName extends StatelessWidget {
  const TeacherAvatarName({
    super.key,
    required this.name,
    required this.imageUrl,
    this.onTap,
  });

  final String name;
  final String imageUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final size = HomeSizes.teacherAvatar;
    final scheme = Theme.of(context).colorScheme;
    final large = AppLayout.isLargeScreen;
    final photo = ClipOval(
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) =>
            ImageSkeleton(width: size, height: size, shape: BoxShape.circle),
        errorWidget: (_, _, _) => Container(
          width: size,
          height: size,
          color: AppColors.primaryLightTrack,
          child: Icon(
            Icons.person,
            color: AppColors.greyNormal,
            size: size * 0.46,
          ),
        ),
      ),
    );
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: HomeSizes.teacherItemWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Big screens: a thin ring around the photo, so the larger
              // circle reads as a profile and not a cut-out picture.
              if (large)
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.28),
                      width: 2,
                    ),
                  ),
                  child: photo,
                )
              else
                photo,
              SizedBox(height: large ? 10 : 8),
              Text(
                name,
                style: GoogleFonts.cairo(
                  fontSize: HomeSizes.teacherName,
                  fontWeight: large ? FontWeight.w600 : FontWeight.w400,
                  color: scheme.primary,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
