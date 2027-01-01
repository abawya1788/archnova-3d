import 'package:archnova_3d/features/assistant/domain/entities/design_brief.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DesignBrief.parse', () {
    test('reads an Arabic request', () {
      final DesignBrief brief = DesignBrief.parse(
        'فيلا 3 غرف نوم، مطبخ، صالة، على أرض 300 متر',
        landAreaSqm: 300,
      );

      expect(brief.bedrooms, 3);
      expect(brief.kitchens, 1);
      expect(brief.livingRooms, 1);
      // Two bedrooms share a bathroom, one more for the guests.
      expect(brief.bathrooms, 2);
      expect(brief.requestedLandAreaSqm, 300);
      expect(brief.isInferred, isFalse);
      expect(brief.rawPrompt, contains('فيلا'));
    });

    test('reads an English request', () {
      final DesignBrief brief = DesignBrief.parse(
        '3 bedroom family home with a kitchen, living room and garage',
        landAreaSqm: 400,
      );

      expect(brief.bedrooms, 3);
      expect(brief.kitchens, 1);
      expect(brief.livingRooms, 1);
      expect(brief.garages, 1);
      expect(brief.offices, 0);
    });

    test('folds Arabic-Indic digits', () {
      final DesignBrief brief = DesignBrief.parse(
        'بيت فيه ٣ غرف نوم ومكتب',
        landAreaSqm: 250,
      );

      expect(brief.bedrooms, 3);
      expect(brief.offices, 1);
    });

    test('uses an explicit bathroom count when given', () {
      final DesignBrief brief = DesignBrief.parse(
        '4 bedrooms, 3 bathrooms, kitchen',
        landAreaSqm: 500,
      );

      expect(brief.bedrooms, 4);
      expect(brief.bathrooms, 3);
    });

    test('infers the programme from the plot when no rooms are named', () {
      final DesignBrief brief = DesignBrief.parse(
        'I want a nice modern villa please',
        landAreaSqm: 220,
      );

      expect(brief.isInferred, isTrue);
      expect(brief.bedrooms, 2);
      expect(brief.kitchens, 1);
      expect(brief.notes, isNotEmpty);
    });

    test('warns when the prompt area disagrees with the saved land', () {
      final DesignBrief brief = DesignBrief.parse(
        '2 bedrooms on 300 m2',
        landAreaSqm: 150,
      );

      expect(
        brief.notes.any((String note) => note.contains('saved boundary wins')),
        isTrue,
      );
    });

    test('keeps a storey count in the notes instead of generating it', () {
      final DesignBrief brief = DesignBrief.parse(
        '2 floors, 4 bedrooms',
        landAreaSqm: 400,
      );

      expect(brief.storeys, 2);
      expect(
        brief.notes.any((String note) => note.contains('ground floor')),
        isTrue,
      );
    });

    test('builds a requirement list in drawing order', () {
      final DesignBrief brief = DesignBrief.parse(
        '3 bedrooms, 2 bathrooms, kitchen, living room, garage',
        landAreaSqm: 400,
      );

      expect(
        brief.requirements.map((RoomRequirement r) => r.kind),
        <RoomKind>[
          RoomKind.living,
          RoomKind.kitchen,
          RoomKind.garage,
          RoomKind.bedroom,
          RoomKind.bathroom,
        ],
      );
      expect(
        brief.requirements.fold(0, (int sum, RoomRequirement r) => sum + r.count),
        brief.roomCount,
      );
      // The garage is the first thing to go when the plot is tight.
      expect(brief.requirements[2].essential, isFalse);
    });
  });
}
