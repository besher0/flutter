import 'package:flutter/material.dart';

import '../../core/platform/app_layout.dart';

/// A row of cards: a horizontal list on the phone (as before), and on a wide
/// desktop window a grid that wraps onto new lines, so every card is visible
/// without sideways scrolling.
class AdaptiveCardRow extends StatelessWidget {
  const AdaptiveCardRow({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    this.spacing = 12,
    this.padding = const EdgeInsets.symmetric(vertical: 15),
    this.minCardWidth = 300,
    this.cardHeightForWidth,
  });

  /// Desktop grid: a card's height from its width (e.g. to keep a cover's
  /// ratio when the cards stretch to fill a row). Without it every card is
  /// [height] less the vertical padding, as in the phone's list.
  final double Function(double cardWidth)? cardHeightForWidth;

  /// Desktop grid: the narrowest a card may get before a column is dropped.
  final double minCardWidth;

  /// Columns of at least [minWidth] that fit in [width] (one at least).
  static int desktopColumns(double width, double minWidth, double spacing) {
    if (!width.isFinite || width <= minWidth) return 1;
    return ((width + spacing) / (minWidth + spacing)).floor().clamp(1, 6);
  }

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Height of the phone's list (cards fill it less the vertical padding).
  final double height;
  final double spacing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (AppLayout.isWide(context)) {
      // As many columns as fit cards of at least [minCardWidth]; the cards
      // then share the row's width, so no row ends in an empty gap.
      return Padding(
        padding: padding,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = desktopColumns(width, minCardWidth, spacing);
            final cardWidth = (width - spacing * (columns - 1)) / columns;
            // Full width: a short row starts at the edge instead of being
            // centred by the parent column.
            return SizedBox(
              width: width,
              child: Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  // The same card height as inside the phone's list.
                  for (var i = 0; i < itemCount; i++)
                    SizedBox(
                      width: cardWidth,
                      height:
                          cardHeightForWidth?.call(cardWidth) ??
                          height - padding.vertical,
                      child: itemBuilder(context, i),
                    ),
                ],
              ),
            );
          },
        ),
      );
    }
    return SizedBox(
      height: height,
      child: HorizontalMouseDrag(
        child: ListView.separated(
          padding: padding,
          shrinkWrap: true,
          scrollDirection: Axis.horizontal,
          itemCount: itemCount,
          separatorBuilder: (_, _) => SizedBox(width: spacing),
          itemBuilder: itemBuilder,
        ),
      ),
    );
  }
}

/// Course cards one under another: the phone's vertical list (unchanged);
/// on a wide desktop window a wrapping grid ([AdaptiveCardRow]), since one
/// card stretched across the window was ~1000 px wide and as tall.
class AdaptiveCardList extends StatelessWidget {
  const AdaptiveCardList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.shrinkWrap = false,
    this.cardHeight = 270,
    this.padding,
    this.spacing,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final bool shrinkWrap;

  /// Desktop: a grid cell's height (the card and its own spacing).
  final double cardHeight;

  /// Around the cards. When given, the phone's list sits inside the page's
  /// own scrolling (it does not scroll itself).
  final EdgeInsets? padding;

  /// Between the cards (the phone's list: under each one).
  final double? spacing;

  @override
  Widget build(BuildContext context) {
    final padding = this.padding;
    if (AppLayout.isWide(context)) {
      return AdaptiveCardRow(
        height: cardHeight + (padding?.vertical ?? 30),
        padding: padding ?? const EdgeInsets.symmetric(vertical: 15),
        spacing: spacing ?? 12,
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      );
    }
    if (padding == null && spacing == null) {
      return ListView.builder(
        shrinkWrap: shrinkWrap,
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      );
    }
    return ListView.separated(
      padding: padding,
      shrinkWrap: shrinkWrap,
      physics: padding == null ? null : const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => SizedBox(height: spacing ?? 0),
      itemBuilder: itemBuilder,
    );
  }
}

/// A scrolling page of course cards: the phone's `ListView.separated`
/// (unchanged); on a wide desktop window a scrolling grid of cards at least
/// [minCardWidth] wide and [cardHeight] tall. It scrolls itself, so a
/// "load more" listener around it keeps working.
class AdaptiveCardGrid extends StatelessWidget {
  const AdaptiveCardGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.separatorBuilder,
    this.padding,
    this.cardHeight = 240,
    this.minCardWidth = 300,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final IndexedWidgetBuilder separatorBuilder;
  final EdgeInsetsGeometry? padding;
  final double cardHeight;
  final double minCardWidth;

  @override
  Widget build(BuildContext context) {
    if (!AppLayout.isWide(context)) {
      return ListView.separated(
        padding: padding,
        itemCount: itemCount,
        itemBuilder: itemBuilder,
        separatorBuilder: separatorBuilder,
      );
    }
    const spacing = 15.0;
    final resolved = (padding ?? EdgeInsets.zero).resolve(
      Directionality.of(context),
    );
    return LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
        padding: resolved,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: AdaptiveCardRow.desktopColumns(
            constraints.maxWidth - resolved.horizontal,
            minCardWidth,
            spacing,
          ),
          mainAxisExtent: cardHeight,
          mainAxisSpacing: spacing,
          crossAxisSpacing: spacing,
        ),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      ),
    );
  }
}

/// Cards in as many columns as fit, each at least [minItemWidth] wide: one
/// column on a phone, two on a tablet, three or more on a desktop window
/// (one card stretched across a wide window looked broken). Items keep their
/// own height; a row is as tall as its tallest card.
///
/// [scrollable]: the list scrolls itself and always can, so pull-to-refresh
/// works with a single card; otherwise it sits inside the page's scrolling.
class ResponsiveCardWrap extends StatelessWidget {
  const ResponsiveCardWrap({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = EdgeInsets.zero,
    this.spacing = 16,
    this.runSpacing,
    this.minItemWidth = 340,
    this.scrollable = true,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsetsGeometry padding;
  final double spacing;

  /// Between rows; [spacing] when null.
  final double? runSpacing;
  final double minItemWidth;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final insets = padding.resolve(Directionality.of(context));
        final width = constraints.maxWidth - insets.horizontal;
        final columns = AdaptiveCardRow.desktopColumns(
          width,
          minItemWidth,
          spacing,
        );
        final itemWidth = (width - spacing * (columns - 1)) / columns;
        final wrap = SizedBox(
          width: width,
          child: Wrap(
            spacing: spacing,
            runSpacing: runSpacing ?? spacing,
            children: [
              for (var i = 0; i < itemCount; i++)
                SizedBox(width: itemWidth, child: itemBuilder(context, i)),
            ],
          ),
        );
        if (!scrollable) return Padding(padding: insets, child: wrap);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: insets,
          child: wrap,
        );
      },
    );
  }
}

/// A lesson's files (or videos) one under another on a phone, as before;
/// on a wide desktop window two or three side by side (cards of at least
/// [minItemWidth]), so a window-wide row is not a long thin strip.
class AdaptiveContentList extends StatelessWidget {
  const AdaptiveContentList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = const EdgeInsets.all(16),
    this.spacing = 10,
    this.minItemWidth = 380,
    this.physics,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final double minItemWidth;

  /// The phone list's physics (unchanged).
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    if (!AppLayout.isWide(context)) {
      return ListView.separated(
        physics: physics,
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, _) => SizedBox(height: spacing),
        itemBuilder: itemBuilder,
      );
    }
    return ResponsiveCardWrap(
      padding: padding,
      spacing: 14,
      minItemWidth: minItemWidth,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
    );
  }
}
