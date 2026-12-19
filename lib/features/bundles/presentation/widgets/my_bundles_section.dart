import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/interaction/app_pressable.dart';
import '../../../../app/widgets/skeleton/skeleton.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/routes/router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/extensions/date_time.dart';
import '../../data/models/bundle_models.dart';
import '../bloc/bundles_bloc.dart';
import '../screens/bundles_screen.dart';
import 'bundle_card.dart';
import 'bundle_format.dart';
import 'bundle_skeletons.dart';

/// The student's bundles for one subscriptions tab (active or expired).
List<MyBundle> myBundlesFor(BundlesState state, {required bool expired}) {
  final mine = state.myBundles;
  if (mine == null) return const [];
  return expired ? mine.expired : mine.active;
}

/// Whether the tab has a «باقاتي» block to show: bundles, or the first load.
bool showsMyBundles(BundlesState state, {required bool expired}) =>
    myBundlesFor(state, expired: expired).isNotEmpty ||
    (state.myBundles == null && state.myBundlesStatus.isLoading);

/// «باقاتي» at the top of «الفعالة» / «المنتهية»: one compact tile per
/// bundle, each opening to its courses.
class MyBundlesBlock extends StatelessWidget {
  const MyBundlesBlock({super.key, required this.state, required this.expired});

  final BundlesState state;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final bundles = myBundlesFor(state, expired: expired);
    final loading = bundles.isEmpty && state.myBundlesStatus.isLoading;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MyListTitle(
            icon: Icons.inventory_2_rounded,
            title: 'باقاتي',
            count: loading ? null : bundles.length,
          ),
          const SizedBox(height: 10),
          if (loading)
            for (var i = 0; i < 2; i++) ...[
              const MyBundleTileSkeleton(),
              const SizedBox(height: 12),
            ]
          else
            for (final bundle in bundles) ...[
              MyBundleTile(bundle: bundle, expired: expired),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

/// A small heading over a part of a subscriptions tab.
class MyListTitle extends StatelessWidget {
  const MyListTitle({
    super.key,
    required this.icon,
    required this.title,
    this.count,
  });

  final IconData icon;
  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 19, color: AppColors.secondary),
        const SizedBox(width: 6),
        Text(
          title,
          style: GoogleFonts.cairo(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: scheme.primary,
            height: 1.4,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A bundle the student owns: picture, name, courses and dates; a tap opens
/// its page, the arrow shows its courses (a tap on one opens it).
class MyBundleTile extends StatefulWidget {
  const MyBundleTile({super.key, required this.bundle, required this.expired});

  final MyBundle bundle;
  final bool expired;

  @override
  State<MyBundleTile> createState() => _MyBundleTileState();
}

class _MyBundleTileState extends State<MyBundleTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bundle = widget.bundle;
    final card = bundle.card;
    final subscription = bundle.subscription;
    final expired = widget.expired;
    final accent = expired ? AppColors.greyNormal : AppColors.success;
    final date = subscription?.expiresAt;
    final dateText = date == null
        ? null
        : expired
        ? 'انتهت في ${date.dmy}'
        : 'فعّالة حتى ${date.dmy}';
    final coursesCount = bundle.courses.isNotEmpty
        ? bundle.courses.length
        : card.coursesCount;
    final url = card.imageUrl?.trim();

    return Container(
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outline, width: 0.85),
        boxShadow: const [AppColors.cardShadow],
      ),
      child: Column(
        children: [
          AppPressable(
            onTap: () => openBundleDetails(context, card.id),
            makeScaleEffectLight: true,
            borderRadius: BorderRadius.circular(14),
            semanticLabel: card.name,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: ColorFiltered(
                        colorFilter: expired
                            ? const ColorFilter.matrix(_greyscale)
                            : const ColorFilter.mode(
                                Colors.transparent,
                                BlendMode.dst,
                              ),
                        child: url == null || url.isEmpty
                            ? const BundleImagePlaceholder()
                            : CachedNetworkImage(
                                imageUrl: url,
                                fit: BoxFit.cover,
                                placeholder: (_, _) => const ImageSkeleton(),
                                errorWidget: (_, _, _) =>
                                    const BundleImagePlaceholder(),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cairo(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                            height: 1.4,
                          ),
                        ),
                        Text(
                          coursesCountLabel(coursesCount),
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface.withValues(alpha: 0.6),
                            height: 1.5,
                          ),
                        ),
                        if (dateText != null)
                          Row(
                            children: [
                              Icon(
                                expired
                                    ? Icons.history_rounded
                                    : Icons.verified_rounded,
                                size: 13,
                                color: accent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  dateText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.cairo(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (bundle.courses.isNotEmpty)
                    IconButton(
                      tooltip: _open ? 'إخفاء الكورسات' : 'عرض الكورسات',
                      onPressed: () => setState(() => _open = !_open),
                      icon: AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Column(
                    children: [
                      Divider(height: 1, color: scheme.outline),
                      for (final course in bundle.courses)
                        _BundleCourseLine(course: course, expired: expired),
                      const SizedBox(height: 6),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

const List<double> _greyscale = [
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
];

class _BundleCourseLine extends StatelessWidget {
  const _BundleCourseLine({required this.course, required this.expired});

  final BundleCourse course;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = course.imageUrl?.trim();
    return InkWell(
      onTap: () {
        if (expired) {
          showMessage('هذا الكورس منتهي لم يعد بإمكانك الوصول لمحتواه');
          return;
        }
        context.push(
          '${GRouter.config.applicationRoutes.courseDetails}/${course.id}',
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 44,
                height: 44,
                child: url == null || url.isEmpty
                    ? const BundleImagePlaceholder()
                    : CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => const ImageSkeleton(),
                        errorWidget: (_, _, _) =>
                            const BundleImagePlaceholder(),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                      height: 1.4,
                    ),
                  ),
                  if (course.teacher != null)
                    Text(
                      course.teacher!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                        height: 1.4,
                      ),
                    ),
                ],
              ),
            ),
            // Points forward (to the left in Arabic).
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: scheme.onSurface.withValues(alpha: 0.4),
            ),
          ],
        ),
      ),
    );
  }
}
