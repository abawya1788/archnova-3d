import 'package:archnova_3d/core/geometry/plot_geometry.dart';
import 'package:archnova_3d/features/design/domain/building_rules.dart';
import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/projects/domain/entities/land_plot.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sprint 3 rule set: every check is a pure function over the floor plan and
/// the saved land boundary, so these tests need no widgets or backend.
void main() {
  final LandPlot rectangle = LandPlot.rectangle(
    widthMeters: 20,
    lengthMeters: 30,
  );

  /// A 5 × 4 m room at the given offset with one door on the north wall.
  Room room({
    String id = 'r1',
    String name = 'Living 1',
    double x = 2,
    double y = 2,
    double width = 5,
    double height = 4,
    List<RoomOpening> openings = const <RoomOpening>[],
  }) {
    return Room(
      id: id,
      name: name,
      kind: RoomKind.living,
      x: x,
      y: y,
      width: width,
      height: height,
      openings: openings,
    );
  }

  RoomOpening door({double offset = 2, double width = 0.9}) => RoomOpening(
    id: 'd1',
    kind: OpeningKind.door,
    side: WallSide.north,
    offset: offset,
    width: width,
  );

  List<String> codes(List<RuleViolation> violations) =>
      violations.map((RuleViolation v) => v.code).toList();

  group('building rules', () {
    test('a room inside the boundary with a door has no violations', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(openings: <RoomOpening>[door()]),
          ],
        ),
        land: rectangle,
      );

      expect(violations, isEmpty);
    });

    test('a room crossing the boundary is an error', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(rooms: <Room>[room(x: 18, width: 6)]),
        land: rectangle,
      );

      expect(codes(violations), contains('room_outside_plot'));
      expect(BuildingRules.canSave(violations), isFalse);
    });

    test('rooms smaller than the minimum area are rejected', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(rooms: <Room>[room(width: 1.2, height: 1.2)]),
        land: rectangle,
      );

      expect(codes(violations), contains('room_too_small'));
    });

    test('overlapping rooms are reported on the later room', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(id: 'a', name: 'Living 1'),
            room(id: 'b', name: 'Bedroom 2', x: 4, y: 3),
          ],
        ),
        land: rectangle,
      );

      final RuleViolation overlap = violations.firstWhere(
        (RuleViolation v) => v.code == 'rooms_overlap',
      );
      expect(overlap.severity, RuleSeverity.error);
      expect(overlap.roomId, 'b');
    });

    test('touching rooms do not count as overlapping', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(id: 'a', x: 2, y: 2, width: 5, height: 4),
            room(id: 'b', name: 'Bedroom 2', x: 7, y: 2, width: 5, height: 4),
          ],
        ),
        land: rectangle,
      );

      expect(codes(violations), isNot(contains('rooms_overlap')));
    });

    test('a room without a door only warns', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(rooms: <Room>[room()]),
        land: rectangle,
      );

      expect(codes(violations), contains('room_without_door'));
      expect(BuildingRules.canSave(violations), isTrue);
    });

    test('doors wider than the structural maximum are rejected', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(
              width: 6,
              openings: <RoomOpening>[door(width: 3.5, offset: 1)],
            ),
          ],
        ),
        land: rectangle,
      );

      expect(codes(violations), contains('opening_size_invalid'));
    });

    test('an opening that runs past the wall end is rejected', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(
              width: 3,
              openings: <RoomOpening>[door(offset: 2.5, width: 1.2)],
            ),
          ],
        ),
        land: rectangle,
      );

      expect(codes(violations), contains('opening_out_of_wall'));
    });

    test('two openings on the same wall cannot overlap', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(
              width: 8,
              openings: <RoomOpening>[
                door(offset: 1, width: 1.2),
                door(offset: 1.8, width: 1.2),
              ],
            ),
          ],
        ),
        land: rectangle,
      );

      expect(codes(violations), contains('openings_overlap'));
    });

    test('a room hugging the boundary raises the setback warning', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(x: 0.2, y: 0.2, openings: <RoomOpening>[door()]),
          ],
        ),
        land: rectangle,
      );

      expect(codes(violations), contains('room_near_boundary'));
      expect(codes(violations), isNot(contains('room_outside_plot')));
    });

    test('coverage above 60% warns but still saves', () {
      final List<RuleViolation> violations = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(
              id: 'a',
              name: 'Living 1',
              x: 0,
              y: 0,
              width: 20,
              height: 19,
              openings: <RoomOpening>[door(offset: 8)],
            ),
          ],
        ),
        land: rectangle,
      );

      expect(codes(violations), contains('coverage_exceeded'));
      expect(BuildingRules.canSave(violations), isTrue);
    });

    test('polygon land rejects rooms in the notch', () {
      final LandPlot polygon = LandPlot.polygon(const <PlotPoint>[
        PlotPoint(x: 0, y: 0),
        PlotPoint(x: 20, y: 0),
        PlotPoint(x: 20, y: 20),
        PlotPoint(x: 10, y: 20),
        PlotPoint(x: 10, y: 30),
        PlotPoint(x: 0, y: 30),
      ]);

      final List<RuleViolation> inside = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(
              x: 2,
              y: 22,
              width: 5,
              height: 4,
              openings: <RoomOpening>[door()],
            ),
          ],
        ),
        land: polygon,
      );
      final List<RuleViolation> inNotch = BuildingRules.validate(
        plan: FloorPlan(
          rooms: <Room>[
            room(
              x: 14,
              y: 22,
              width: 4,
              height: 4,
              openings: <RoomOpening>[door()],
            ),
          ],
        ),
        land: polygon,
      );

      expect(codes(inside), isNot(contains('room_outside_plot')));
      expect(codes(inNotch), contains('room_outside_plot'));
    });

    test('an empty plan has nothing to validate', () {
      expect(
        BuildingRules.validate(plan: FloorPlan.empty, land: rectangle),
        isEmpty,
      );
    });
  });

  group('floor plan serialisation', () {
    test('round-trips rooms and openings through JSON', () {
      final FloorPlan plan = FloorPlan(
        rooms: <Room>[
          room(
            openings: <RoomOpening>[
              door(),
              RoomOpening(
                id: 'w1',
                kind: OpeningKind.window,
                side: WallSide.east,
                offset: 1,
                width: 1.4,
                sillHeight: 1,
              ),
            ],
          ),
        ],
      );

      final FloorPlan decoded = FloorPlan.fromJson(plan.toJson());

      expect(decoded.rooms.length, 1);
      expect(decoded.rooms.first.openings.length, 2);
      expect(decoded.rooms.first.openings[1].kind, OpeningKind.window);
      expect(decoded.rooms.first.area, plan.rooms.first.area);
    });

    test('a null or malformed column decodes to an empty plan', () {
      expect(FloorPlan.fromJson(null).isEmpty, isTrue);
      expect(FloorPlan.fromJson(<String, dynamic>{'rooms': 1}).isEmpty, isTrue);
    });
  });
}
