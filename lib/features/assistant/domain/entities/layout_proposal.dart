import 'package:material_ui/material_ui.dart' show immutable;

import '../../../design/domain/entities/floor_plan.dart';
import '../cost_estimator.dart';
import 'design_brief.dart';

/// A generated layout plus its budget, ready to be previewed and applied.
@immutable
class LayoutProposal {
  const LayoutProposal({
    required this.plan,
    required this.brief,
    required this.cost,
    required this.source,
    this.notes = const <String>[],
  });

  final FloorPlan plan;
  final DesignBrief brief;
  final CostEstimate cost;

  /// Which engine produced the rooms, shown as a pill in the UI.
  final String source;

  /// Everything the user should know: dropped rooms, scaled areas, fallbacks.
  final List<String> notes;

  bool get isEmpty => plan.isEmpty;

  int get roomCount => plan.count;

  double get builtAreaSqm => plan.builtArea;

  LayoutProposal copyWith({
    FloorPlan? plan,
    CostEstimate? cost,
    String? source,
    List<String>? notes,
  }) =>
      LayoutProposal(
        plan: plan ?? this.plan,
        brief: brief,
        cost: cost ?? this.cost,
        source: source ?? this.source,
        notes: notes ?? this.notes,
      );
}
