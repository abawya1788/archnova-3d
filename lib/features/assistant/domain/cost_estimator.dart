import 'package:material_ui/material_ui.dart' show immutable;

import '../../design/domain/entities/floor_plan.dart';
import '../../design/domain/entities/room.dart';
import '../../design/domain/entities/site_zone.dart';

/// Build quality, which is really a set of unit rates.
///
/// Rates are indicative USD per m² of gross floor area and per opening; they
/// exist to give the user an order of magnitude, not a tender price.
enum MaterialTier {
  economy,
  standard,
  premium;

  String get label => switch (this) {
        MaterialTier.economy => 'Economy',
        MaterialTier.standard => 'Standard',
        MaterialTier.premium => 'Premium',
      };

  String get description => switch (this) {
        MaterialTier.economy =>
          'Blockwork, basic finishes, standard aluminium windows.',
        MaterialTier.standard =>
          'Reinforced concrete frame, porcelain floors, double glazing.',
        MaterialTier.premium =>
          'Long spans, stone and hardwood, thermally broken glazing.',
      };

  double get structureRatePerSqm => switch (this) {
        MaterialTier.economy => 180,
        MaterialTier.standard => 260,
        MaterialTier.premium => 380,
      };

  double get finishesRatePerSqm => switch (this) {
        MaterialTier.economy => 120,
        MaterialTier.standard => 200,
        MaterialTier.premium => 340,
      };

  double get doorPrice => switch (this) {
        MaterialTier.economy => 250,
        MaterialTier.standard => 400,
        MaterialTier.premium => 700,
      };

  double get windowPrice => switch (this) {
        MaterialTier.economy => 180,
        MaterialTier.standard => 300,
        MaterialTier.premium => 520,
      };

  double get landscapingRatePerSqm => switch (this) {
        MaterialTier.economy => 25,
        MaterialTier.standard => 45,
        MaterialTier.premium => 80,
      };
}

/// One row of the estimate.
@immutable
class CostLine {
  const CostLine({
    required this.label,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
  });

  final String label;
  final double quantity;
  final String unit;
  final double unitPrice;

  double get total => quantity * unitPrice;
}

/// Cost attributed to a single room, used for the per-room breakdown.
@immutable
class RoomCost {
  const RoomCost({
    required this.roomId,
    required this.name,
    required this.areaSqm,
    required this.openings,
    required this.cost,
  });

  final String roomId;
  final String name;
  final double areaSqm;
  final int openings;
  final double cost;
}

/// Indicative construction cost for one plan.
@immutable
class CostEstimate {
  const CostEstimate({
    required this.tier,
    required this.builtAreaSqm,
    required this.doors,
    required this.windows,
    required this.lines,
    required this.rooms,
    this.contingencyRate = 0.08,
  });

  final MaterialTier tier;
  final double builtAreaSqm;
  final int doors;
  final int windows;
  final List<CostLine> lines;
  final List<RoomCost> rooms;
  final double contingencyRate;

  double get subtotal =>
      lines.fold(0, (double sum, CostLine line) => sum + line.total);

  double get contingency => subtotal * contingencyRate;

  double get total => subtotal + contingency;

  /// Indicative band shown in the UI; unit rates are not precise to the dollar.
  double get low => total * 0.9;

  double get high => total * 1.12;

  double get costPerSqm => builtAreaSqm <= 0 ? 0 : total / builtAreaSqm;

  static const CostEstimate empty = CostEstimate(
    tier: MaterialTier.standard,
    builtAreaSqm: 0,
    doors: 0,
    windows: 0,
    lines: <CostLine>[],
    rooms: <RoomCost>[],
  );
}

/// Turns a plan into an indicative budget.
///
/// Pure arithmetic over the plan so the number is reproducible: the same rooms
/// and the same [MaterialTier] always produce the same total, on device and in
/// tests.
class CostEstimator {
  const CostEstimator._();

  static CostEstimate estimate({
    required FloorPlan plan,
    MaterialTier tier = MaterialTier.standard,
  }) {
    if (plan.isEmpty) return CostEstimate.empty;

    final double builtArea = plan.builtArea;
    int doors = 0;
    int windows = 0;
    for (final Room room in plan.rooms) {
      for (final RoomOpening opening in room.openings) {
        if (opening.kind == OpeningKind.door) {
          doors++;
        } else {
          windows++;
        }
      }
    }

    final double zoneArea = plan.zones.fold(
      0,
      (double sum, SiteZone zone) => sum + zone.width * zone.height,
    );

    final List<CostLine> lines = <CostLine>[
      CostLine(
        label: 'Structure and envelope',
        quantity: builtArea,
        unit: 'm²',
        unitPrice: tier.structureRatePerSqm,
      ),
      CostLine(
        label: 'Finishes and services',
        quantity: builtArea,
        unit: 'm²',
        unitPrice: tier.finishesRatePerSqm,
      ),
      if (doors > 0)
        CostLine(
          label: 'Doors',
          quantity: doors.toDouble(),
          unit: 'unit',
          unitPrice: tier.doorPrice,
        ),
      if (windows > 0)
        CostLine(
          label: 'Windows',
          quantity: windows.toDouble(),
          unit: 'unit',
          unitPrice: tier.windowPrice,
        ),
      if (zoneArea > 0)
        CostLine(
          label: 'Outdoor works',
          quantity: zoneArea,
          unit: 'm²',
          unitPrice: tier.landscapingRatePerSqm,
        ),
    ];

    final List<RoomCost> roomCosts = plan.rooms.map((Room room) {
      final int openings = room.openings.length;
      final int roomDoors =
          room.openings.where((RoomOpening o) => o.kind == OpeningKind.door).length;
      final int roomWindows = openings - roomDoors;
      final double cost = room.area *
              (tier.structureRatePerSqm + tier.finishesRatePerSqm) +
          roomDoors * tier.doorPrice +
          roomWindows * tier.windowPrice;
      return RoomCost(
        roomId: room.id,
        name: room.name,
        areaSqm: room.area,
        openings: openings,
        cost: cost,
      );
    }).toList(growable: false);

    return CostEstimate(
      tier: tier,
      builtAreaSqm: builtArea,
      doors: doors,
      windows: windows,
      lines: lines,
      rooms: roomCosts,
    );
  }
}
