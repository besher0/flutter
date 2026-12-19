import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/platform/app_layout.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/haptics/app_haptics.dart';
import '../../data/models/bundle_models.dart';

/// The bundles page's filters, like the subjects page: a row of year pills
/// (teal) with «كل السنوات» first, then semester pills (amber) with
/// «كل الفصول» first. Built from the server's `filters`.
class BundleFilterPills extends StatelessWidget {
  const BundleFilterPills({
    super.key,
    required this.filters,
    required this.yearId,
    required this.seasonId,
    required this.onYear,
    required this.onSeason,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final BundleFilters filters;
  final String? yearId;
  final String? seasonId;
  final ValueChanged<String?> onYear;
  final ValueChanged<String?> onSeason;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final years = filters.years;
    final seasons = filters.seasons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (years.isNotEmpty)
          _PillRow(
            height: 46,
            padding: padding,
            children: [
              _Pill(
                label: 'كل السنوات',
                selected: yearId == null,
                onTap: () => onYear(null),
              ),
              for (final year in years)
                _Pill(
                  label: year.name,
                  selected: year.id == yearId,
                  onTap: () => onYear(year.id),
                ),
            ],
          ),
        if (years.isNotEmpty && seasons.isNotEmpty) const SizedBox(height: 6),
        if (seasons.isNotEmpty)
          _PillRow(
            height: 40,
            padding: padding,
            children: [
              _Pill(
                label: 'كل الفصول',
                selected: seasonId == null,
                onTap: () => onSeason(null),
                accent: true,
              ),
              for (final season in seasons)
                _Pill(
                  label: season.name,
                  selected: season.id == seasonId,
                  onTap: () => onSeason(season.id),
                  accent: true,
                ),
            ],
          ),
      ],
    );
  }
}

class _PillRow extends StatelessWidget {
  const _PillRow({
    required this.height,
    required this.padding,
    required this.children,
  });

  final double height;
  final EdgeInsets padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      // Desktop: the mouse drags the row too.
      child: HorizontalMouseDrag(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: padding,
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          // Centred: the pill keeps its own height (room for its shadow).
          itemBuilder: (_, i) => Center(child: children[i]),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Semester pills: amber, smaller.
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = accent ? AppColors.secondary : scheme.primary;
    final idleFill = accent
        ? scheme.surface
        : (dark
              ? scheme.onSurface.withValues(alpha: 0.08)
              : AppColors.chipBackground);
    final idleBorder = dark
        ? AppColors.darkBorder
        : AppColors.primaryLightTrack;
    final idleText = accent
        ? AppColors.secondary
        : (dark ? scheme.onSurface.withValues(alpha: 0.85) : scheme.primary);
    final radius = BorderRadius.circular(accent ? 12 : 14);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: () {
            if (!selected) AppHaptics.selection();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            padding: EdgeInsets.symmetric(
              horizontal: accent ? 14 : 18,
              vertical: accent ? 6 : 8,
            ),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? color : idleFill,
              borderRadius: radius,
              border: Border.all(color: selected ? color : idleBorder),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.28),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: accent ? 12 : 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? Colors.white : idleText,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
