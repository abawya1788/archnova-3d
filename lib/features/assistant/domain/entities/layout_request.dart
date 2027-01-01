import 'package:material_ui/material_ui.dart' show immutable;

import '../../../projects/domain/entities/land_plot.dart';
import '../cost_estimator.dart';
import 'design_brief.dart';

/// Everything one generation needs: the saved boundary, what the user asked
/// for, and the material tier used for the budget.
@immutable
class LayoutRequest {
  const LayoutRequest({
    required this.land,
    required this.brief,
    this.tier = MaterialTier.standard,
    this.projectName = '',
  });

  final LandPlot land;
  final DesignBrief brief;
  final MaterialTier tier;
  final String projectName;
}
