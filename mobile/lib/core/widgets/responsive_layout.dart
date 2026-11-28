import 'package:flutter/material.dart';

/// Responsive breakpoints & layout helpers for Phone, Tablet Portrait, and Wide Tablet / Desktop.
class AppBreakpoints {
  AppBreakpoints._();

  static const double tabletMin = 700;
  static const double wideMin = 1024;
  static const double twoColContentMin = 860;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tabletMin;

  static bool isTabletOrWider(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletMin;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wideMin;

  static bool useTwoColumnContent(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= twoColContentMin;

  static EdgeInsets pagePadding(
    BuildContext context, {
    double bottomMobile = 110,
    double bottomWide = 36,
  }) {
    final wide = isTabletOrWider(context);
    return EdgeInsets.fromLTRB(
      wide ? 24 : 16,
      wide ? 22 : 16,
      wide ? 24 : 16,
      wide ? bottomWide : bottomMobile,
    );
  }
}

/// Constrains ultra-wide screens gracefully while staying full-width on phone/tablet.
class AdaptiveContainer extends StatelessWidget {
  const AdaptiveContainer({
    super.key,
    required this.child,
    this.maxWidth = 1360,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Renders a list of items in a clean responsive multi-column layout without
/// awkward fixed aspect ratios (cards wrap naturally with equal column widths).
class ResponsiveCardGrid extends StatelessWidget {
  const ResponsiveCardGrid({
    super.key,
    required this.children,
    required this.columns,
    this.spacing = 14,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: spacing),
            children[i],
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.sublist(
        i,
        (i + columns > children.length) ? children.length : i + columns,
      );
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) SizedBox(width: spacing),
                Expanded(
                  child: c < slice.length ? slice[c] : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
      if (i + columns < children.length) {
        rows.add(SizedBox(height: spacing));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
