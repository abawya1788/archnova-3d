import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../design/domain/entities/floor_plan.dart';
import '../../../design/presentation/widgets/floor_plan_painter.dart';
import '../../../design/presentation/widgets/plan_view.dart';

/// Read-only rendering of a proposed plan inside its land boundary.
///
/// Reuses the designer's painter so a proposal looks exactly like what the user
/// gets after accepting it — no second drawing model to keep in sync.
class ProposalPreview extends StatelessWidget {
  const ProposalPreview({
    super.key,
    required this.corners,
    required this.plan,
    this.height = 300,
  });

  final List<PlotPoint> corners;
  final FloorPlan plan;
  final double height;

  /// Building bounds grown by a margin, clamped to the plot.
  List<PlotPoint> _focus() {
    if (plan.rooms.isEmpty) return corners;
    final PlotBounds land = PlotBounds.of(corners);
    final (double minX, double minY, double maxX, double maxY) = plan.bounds;
    const double margin = 4;
    final double left = math.max(land.minX, minX - margin);
    final double top = math.max(land.minY, minY - margin);
    final double right = math.min(land.maxX, maxX + margin);
    final double bottom = math.min(land.maxY, maxY + margin);
    return <PlotPoint>[
      PlotPoint(x: left, y: top),
      PlotPoint(x: right, y: top),
      PlotPoint(x: right, y: bottom),
      PlotPoint(x: left, y: bottom),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: height,
        color: scheme.surface,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final Size size = Size(
              constraints.maxWidth.isFinite ? constraints.maxWidth : 400,
              height,
            );
            // Frame the building, not the whole plot: on a large site the
            // proposal would otherwise be a stamp in a field. The land is still
            // drawn underneath, so the boundary shows whenever it is in view.
            final PlanView view = PlanView(
              corners: _focus(),
              size: size,
              padding: 12,
            );
            return CustomPaint(
              size: size,
              painter: FloorPlanPainter(
                translate: context.tr,
                corners: corners,
                plan: plan,
                view: view,
                selectedRoomId: null,
                selectedZoneId: null,
                errorRoomIds: const <String>{},
                draftRect: null,
                surface: scheme.surface,
                outline: scheme.outlineVariant,
                primary: scheme.primary,
                danger: scheme.error,
                labelColor: scheme.onSurface,
                showGrid: false,
              ),
            );
          },
        ),
      ),
    );
  }
}
