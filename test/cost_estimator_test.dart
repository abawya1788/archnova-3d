import 'package:archnova_3d/features/assistant/domain/cost_estimator.dart';
import 'package:archnova_3d/features/assistant/domain/entities/design_brief.dart';
import 'package:archnova_3d/features/assistant/domain/layout_generator.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const LandPlot plot = LandPlot(
    shapeType: PlotShapeType.rectangle,
    areaSqm: 300,
    perimeterMeters: 70,
    widthMeters: 20,
    lengthMeters: 15,
  );

  FloorPlan buildPlan() => LayoutGenerator.generate(
    land: plot,
    brief: DesignBrief.parse(
      '3 bedrooms, 2 bathrooms, kitchen',
      landAreaSqm: plot.areaSqm,
    ),
  ).plan;

  group('CostEstimator', () {
    test('returns an empty estimate for an empty plan', () {
      expect(CostEstimator.estimate(plan: FloorPlan.empty).total, 0);
      expect(CostEstimator.estimate(plan: FloorPlan.empty).lines, isEmpty);
    });

    test('prices the whole plan, openings included', () {
      final FloorPlan plan = buildPlan();
      final CostEstimate estimate = CostEstimator.estimate(
        plan: plan,
        tier: MaterialTier.standard,
      );

      expect(estimate.builtAreaSqm, closeTo(plan.builtArea, 0.001));
      expect(estimate.doors, greaterThan(0));
      expect(estimate.windows, greaterThan(0));
      expect(estimate.subtotal, greaterThan(0));
      // 8% contingency on top of the line items.
      expect(estimate.total, closeTo(estimate.subtotal * 1.08, 0.001));
      expect(estimate.low, lessThan(estimate.total));
      expect(estimate.high, greaterThan(estimate.total));
    });

    test('premium costs more than standard, which costs more than economy', () {
      final FloorPlan plan = buildPlan();
      final double economy = CostEstimator.estimate(
        plan: plan,
        tier: MaterialTier.economy,
      ).total;
      final double standard = CostEstimator.estimate(
        plan: plan,
        tier: MaterialTier.standard,
      ).total;
      final double premium = CostEstimator.estimate(
        plan: plan,
        tier: MaterialTier.premium,
      ).total;

      expect(economy, lessThan(standard));
      expect(standard, lessThan(premium));
    });

    test('per-room costs add up to the line items minus the outdoor works', () {
      final FloorPlan plan = buildPlan();
      final CostEstimate estimate = CostEstimator.estimate(
        plan: plan,
        tier: MaterialTier.premium,
      );

      final double roomsTotal = estimate.rooms.fold(
        0,
        (double sum, RoomCost cost) => sum + cost.cost,
      );
      final double outdoor = estimate.lines
          .where((CostLine line) => line.label == 'Outdoor works')
          .fold(0, (double sum, CostLine line) => sum + line.total);

      expect(roomsTotal + outdoor, closeTo(estimate.subtotal, 0.5));
      expect(estimate.rooms.length, plan.count);
    });

    test('a bigger house costs more than a smaller one', () {
      final FloorPlan small = LayoutGenerator.generate(
        land: plot,
        brief: DesignBrief.parse('1 bedroom, kitchen', landAreaSqm: 300),
      ).plan;
      final FloorPlan large = LayoutGenerator.generate(
        land: plot,
        brief: DesignBrief.parse(
          '4 bedrooms, 3 bathrooms, kitchen, living room',
          landAreaSqm: 300,
        ),
      ).plan;

      expect(
        CostEstimator.estimate(plan: large).total,
        greaterThan(CostEstimator.estimate(plan: small).total),
      );
    });
  });
}
