import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/utils/responsive.dart';

/// Grid whose cards stretch to the tallest item in each row.
///
/// [ResponsiveGrid] keeps natural heights; this variant is for pricing tables
/// and other places where ragged cards look broken.
class EqualHeightGrid extends StatelessWidget {
  const EqualHeightGrid({
    super.key,
    required this.children,
    this.mobileColumns = 1,
    this.tabletColumns = 2,
    this.desktopColumns = 3,
    this.spacing = 16,
  });

  final List<Widget> children;
  final int mobileColumns;
  final int tabletColumns;
  final int desktopColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final int columns = switch (context.screenSize) {
      ScreenSize.mobile => mobileColumns,
      ScreenSize.tablet => tabletColumns,
      ScreenSize.desktop => desktopColumns,
    };

    final List<List<Widget>> rows = [
      for (int i = 0; i < children.length; i += columns)
        children.sublist(i, math.min(i + columns, children.length)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int row = 0; row < rows.length; row++) ...[
          if (row > 0) SizedBox(height: spacing),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int column = 0; column < columns; column++) ...[
                  if (column > 0) SizedBox(width: spacing),
                  Expanded(
                    child: column < rows[row].length
                        ? rows[row][column]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
