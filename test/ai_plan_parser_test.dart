import 'package:archnova_3d/features/assistant/domain/failures/assistant_failure.dart';
import 'package:archnova_3d/features/assistant/domain/plan_payload_parser.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlanPayloadParser', () {
    test('reads rooms, openings, zones and notes', () {
      final ParsedLayout parsed = PlanPayloadParser.parse(<String, dynamic>{
        'rooms': <dynamic>[
          <String, dynamic>{
            'name': 'Living',
            'kind': 'living',
            'x': 0.5,
            'y': 0.5,
            'width': 5,
            'height': 4,
            'openings': <dynamic>[
              <String, dynamic>{
                'kind': 'door',
                'side': 'south',
                'offset': 1.5,
                'width': 0.9,
              },
              <String, dynamic>{
                'kind': 'window',
                'side': 'north',
                'offset': 1.5,
                'width': 1.8,
              },
            ],
          },
          <String, dynamic>{
            'kind': 'bedroom',
            'x': '5.5',
            'y': 0.5,
            'width': '4.5',
            'height': 4,
          },
        ],
        'zones': <dynamic>[
          <String, dynamic>{
            'kind': 'garden',
            'x': 0.5,
            'y': 5,
            'width': 4,
            'height': 3,
          },
        ],
        'notes': <dynamic>['Kitchen kept next to the entrance.'],
      });

      expect(parsed.plan.count, 2);
      expect(parsed.plan.zoneCount, 1);
      expect(parsed.notes, <String>['Kitchen kept next to the entrance.']);

      final Room living = parsed.plan.rooms.first;
      expect(living.name, 'Living');
      expect(living.kind, RoomKind.living);
      expect(living.openings.length, 2);
      expect(living.hasDoor, isTrue);

      // Strings are accepted for numbers, and the missing name falls back to
      // the kind label.
      expect(parsed.plan.rooms[1].width, 4.5);
      expect(parsed.plan.rooms[1].name, 'Bedroom');
    });

    test('maps model synonyms onto the stored room kinds', () {
      final ParsedLayout parsed = PlanPayloadParser.parse(<String, dynamic>{
        'rooms': <dynamic>[
          <String, dynamic>{'kind': 'lounge', 'width': 4, 'height': 4},
          <String, dynamic>{'kind': 'WC', 'width': 2, 'height': 2},
          <String, dynamic>{'kind': 'master bedroom', 'width': 4, 'height': 4},
        ],
      });

      expect(parsed.plan.rooms[0].kind, RoomKind.living);
      expect(parsed.plan.rooms[1].kind, RoomKind.bathroom);
      expect(parsed.plan.rooms[2].kind, RoomKind.bedroom);
    });

    test('skips malformed rooms instead of failing the whole answer', () {
      final ParsedLayout parsed = PlanPayloadParser.parse(<String, dynamic>{
        'rooms': <dynamic>[
          <String, dynamic>{'kind': 'kitchen', 'width': 0, 'height': 3},
          'not-a-room',
          <String, dynamic>{'kind': 'bedroom', 'width': 4, 'height': 3.5},
        ],
      });

      expect(parsed.plan.count, 1);
      expect(parsed.plan.rooms.single.kind, RoomKind.bedroom);
    });

    test('throws a typed failure when nothing usable comes back', () {
      expect(
        () => PlanPayloadParser.parse(<String, dynamic>{'rooms': <dynamic>[]}),
        throwsA(
          isA<AssistantFailure>().having(
            (AssistantFailure f) => f.code,
            'code',
            'bad_response',
          ),
        ),
      );
      expect(
        () => PlanPayloadParser.parse('plain text'),
        throwsA(isA<AssistantFailure>()),
      );
    });
  });
}
