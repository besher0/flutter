import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/chip_widget.dart';
import '../../../../app/widgets/interaction/app_pressable.dart';
import '../../../../app/widgets/skeleton/skeleton.dart';
import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/models/bundle_models.dart';
import 'bundle_format.dart';

/// A bundle in a list (home row, bundles page): the cover with the discount
/// and the number of courses on it, the name, a short description, the
/// teachers and the years / semesters, then the price (the price before the
/// discount struck through) and until when it is offered.
///
/// [height] must be bounded: the cover takes what the text leaves.
class BundleCard extends StatelessWidget {
  const BundleCard({
    super.key,
    required this.bundle,
    required this.onTap,
    this.width,
    this.height,
  });

  final BundleCardModel bundle;
  final VoidCallback? onTap;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppPressable(
      onTap: onTap,
      makeScaleEffectLight: true,
      borderRadius: BorderRadius.circular(16),
      semanticLabel: 'باقة ${bundle.name}',
      child: Container(
        width: width,
        height: height ?? BundleSizes.cardHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outline, width: 0.85),
          boxShadow: const [AppColors.cardShadow],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: BundleCover(
                imageUrl: bundle.imageUrl,
                discountPercentage: bundle.hasDiscount
                    ? bundle.discountPercentage
                    : 0,
                coursesCount: bundle.coursesCount,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    bundle.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                      height: 1.4,
                    ),
                  ),
                  // Two lines kept even when shorter, so cards in a row line
                  // up.
                  SizedBox(
                    height: 12.5 * 1.5 * 2,
                    child: Text(
                      bundle.description ??
                          'اشترك بـ${coursesCountLabel(bundle.coursesCount)} معاً بسعر أقل',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: SkeletonChip.height,
                    child: BundleMetaRow(bundle: bundle),
                  ),
                  const SizedBox(height: 10),
                  Divider(
                    height: 1,
                    thickness: 0.8,
                    color: scheme.outline.withValues(alpha: 0.8),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      BundlePriceTag(
                        finalPrice: bundle.finalPrice,
                        originalPrice: bundle.hasDiscount
                            ? bundle.originalPrice
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.bottomEnd,
                          child: BundleExpiryHint(expiresAt: bundle.expiresAt),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A bundle's picture with its badges; a branded drawing when it has none.
class BundleCover extends StatelessWidget {
  const BundleCover({
    super.key,
    required this.imageUrl,
    this.discountPercentage = 0,
    this.coursesCount = 0,
    this.borderRadius,
    this.large = false,
  });

  final String? imageUrl;
  final num discountPercentage;
  final int coursesCount;
  final BorderRadius? borderRadius;

  /// The bundle page's hero (bigger badges).
  final bool large;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final image = url == null || url.isEmpty
        ? const BundleImagePlaceholder()
        : CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => const ImageSkeleton(),
            errorWidget: (_, _, _) => const BundleImagePlaceholder(),
          );
    final cover = Stack(
      fit: StackFit.expand,
      children: [
        image,
        // A soft shade at the bottom so the white badge reads on any picture.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.45, 1],
              colors: [Color(0x00000000), Color(0x73000000)],
            ),
          ),
        ),
        if (discountPercentage > 0)
          PositionedDirectional(
            top: large ? 14 : 10,
            start: large ? 14 : 10,
            child: BundleDiscountBadge(
              percentage: discountPercentage,
              large: large,
            ),
          ),
        if (coursesCount > 0)
          PositionedDirectional(
            bottom: large ? 14 : 10,
            start: large ? 14 : 10,
            child: _GlassPill(
              icon: Icons.layers_rounded,
              text: coursesCountLabel(coursesCount),
              large: large,
            ),
          ),
      ],
    );
    return borderRadius == null
        ? cover
        : ClipRRect(borderRadius: borderRadius!, child: cover);
  }
}

/// A bundle without a picture: Coursaty's teal with a box drawing.
class BundleImagePlaceholder extends StatelessWidget {
  const BundleImagePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: dark
              ? const [Color(0xFF1F6366), Color(0xFF123B3D)]
              : const [Color(0xFF2A8C90), Color(0xFF1F6366)],
        ),
      ),
      child: Stack(
        children: [
          // Soft circles: the brand's halo.
          PositionedDirectional(
            top: -30,
            end: -20,
            child: _Halo(size: 130, alpha: 0.10),
          ),
          PositionedDirectional(
            bottom: -40,
            start: -30,
            child: _Halo(size: 150, alpha: 0.07),
          ),
          Center(
            child: Icon(
              Icons.inventory_2_rounded,
              size: 56,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          PositionedDirectional(
            top: 18,
            start: 22,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 18,
              color: AppColors.secondary.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: alpha),
    ),
  );
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({
    required this.icon,
    required this.text,
    this.large = false,
  });

  final IconData icon;
  final String text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 9,
        vertical: large ? 5 : 3,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: large ? 16 : 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            text,
            style: GoogleFonts.cairo(
              fontSize: large ? 13 : 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// «خصم 20%»: amber, filled, a little glow (the amber sibling of
/// `FreeCourseChip`).
class BundleDiscountBadge extends StatelessWidget {
  const BundleDiscountBadge({
    super.key,
    required this.percentage,
    this.large = false,
  });

  final num percentage;
  final bool large;

  static const _light = Color(0xFFF5B54F);
  static const _deep = Color(0xFFE0861A);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'خصم ${bundlePercent(percentage)}',
      child: Container(
        padding: large
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 5)
            : const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [_light, _deep],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _deep.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_offer_rounded,
              size: large ? 16 : 12.5,
              color: Colors.white,
            ),
            const SizedBox(width: 4),
            Text(
              'خصم ${bundlePercent(percentage)}',
              style: GoogleFonts.cairo(
                fontSize: large ? 14 : 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The final price, with the price before the discount struck through above
/// it when there is one.
class BundlePriceTag extends StatelessWidget {
  const BundlePriceTag({
    super.key,
    required this.finalPrice,
    this.originalPrice,
    this.large = false,
  });

  final num finalPrice;

  /// Shown struck through; null when there is no discount.
  final num? originalPrice;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.45);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (originalPrice != null && originalPrice! > finalPrice)
          Text(
            bundleMoneyWithCurrency(originalPrice!),
            style: GoogleFonts.cairo(
              fontSize: large ? 14 : 11.5,
              fontWeight: FontWeight.w600,
              color: muted,
              height: 1.3,
              decoration: TextDecoration.lineThrough,
              decorationColor: muted,
            ),
          ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: bundleMoney(finalPrice),
                style: GoogleFonts.cairo(
                  fontSize: large ? 26 : 18,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
              TextSpan(
                text: ' ل.س',
                style: GoogleFonts.cairo(
                  fontSize: large ? 14 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          style: const TextStyle(height: 1.3),
        ),
      ],
    );
  }
}

/// «متاحة حتى …» (red when it ends within a week).
class BundleExpiryHint extends StatelessWidget {
  const BundleExpiryHint({
    super.key,
    required this.expiresAt,
    this.large = false,
  });

  final DateTime? expiresAt;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final hint = bundleExpiryHint(expiresAt);
    if (hint == null) return const SizedBox.shrink();
    final color = hint.soon
        ? AppColors.red
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          hint.soon ? Icons.timer_outlined : Icons.event_available_rounded,
          size: large ? 17 : 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            hint.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(
              fontSize: large ? 13.5 : 11,
              fontWeight: hint.soon ? FontWeight.w700 : FontWeight.w600,
              color: color,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

/// The teachers' photos (up to three, overlapping) then the years and
/// semesters as chips; the teachers' names when there are no chips.
class BundleMetaRow extends StatelessWidget {
  const BundleMetaRow({super.key, required this.bundle});

  final BundleCardModel bundle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chips = <Widget>[
      for (final year in bundle.years)
        if (year.name.isNotEmpty)
          ChipWidget(
            text: year.name,
            iconPath: AppAssets.iconLayers,
            iconColor: AppColors.secondary,
          ),
      for (final season in bundle.seasons)
        if (season.name.isNotEmpty)
          ChipWidget(
            text: season.name,
            iconPath: AppAssets.iconDocument,
            iconColor: scheme.primary,
          ),
    ];
    final teachers = bundle.teachers;
    return Row(
      children: [
        if (teachers.isNotEmpty) ...[
          TeacherAvatarsStack(teachers: teachers),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: chips.isEmpty
              ? Text(
                  teachers.map((t) => t.name).join('، '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface.withValues(alpha: 0.75),
                  ),
                )
              // Clipped at the card's edge like the course cards' chips.
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(spacing: 6, children: chips),
                ),
        ),
      ],
    );
  }
}

/// Up to three round photos overlapping, then «+N».
class TeacherAvatarsStack extends StatelessWidget {
  const TeacherAvatarsStack({
    super.key,
    required this.teachers,
    this.size = 28,
  });

  final List<BundlePerson> teachers;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = teachers.take(3).toList();
    final extra = teachers.length - shown.length;
    final count = shown.length + (extra > 0 ? 1 : 0);
    final step = size * 0.68;
    return Tooltip(
      message: teachers.map((t) => t.name).join('، '),
      child: SizedBox(
        width: size + step * (count - 1),
        height: size,
        child: Stack(
          children: [
            for (var i = 0; i < shown.length; i++)
              PositionedDirectional(
                start: step * i,
                child: _Avatar(person: shown[i], size: size),
              ),
            if (extra > 0)
              PositionedDirectional(
                start: step * shown.length,
                child: Container(
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.primary,
                    border: Border.all(color: scheme.surface, width: 2),
                  ),
                  child: Text(
                    '+$extra',
                    style: GoogleFonts.cairo(
                      fontSize: size * 0.36,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.person, required this.size});

  final BundlePerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = person.name.trim().isEmpty
        ? '؟'
        : person.name.trim().characters.first;
    final fallback = Container(
      color: scheme.primary.withValues(alpha: 0.15),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: GoogleFonts.cairo(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
          color: scheme.primary,
          height: 1,
        ),
      ),
    );
    final url = person.image?.trim();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: scheme.surface, width: 2),
      ),
      child: ClipOval(
        child: url == null || url.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) =>
                    const ImageSkeleton(shape: BoxShape.circle),
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
