@Tags(<String>['contract'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:archnova_3d/features/design/domain/entities/floor_plan.dart';
import 'package:archnova_3d/features/design/domain/entities/room.dart';
import 'package:archnova_3d/features/design/domain/entities/site_zone.dart';
import 'package:flutter_test/flutter_test.dart';

/// End-to-end contract test: the JSON the app writes must survive
/// `save_floor_plan` unchanged.
///
/// It needs a PostgreSQL instance with the migrations applied, so it stays
/// skipped unless a connection string is provided:
///
/// ```bash
/// ARCHNOVA_PG_TEST='host=127.0.0.1 port=5432 user=postgres dbname=archnova' \
///   flutter test test/plan_contract_test.dart
/// ```
///
/// Every other test in this repository runs without a database.
void main() {
  final String dsn = Platform.environment['ARCHNOVA_PG_TEST'] ?? '';
  final String psql =
      Platform.environment['ARCHNOVA_PSQL'] ??
      '${Platform.environment['PGROOT'] ?? ''}/bin/psql';
  final String? skip = dsn.isEmpty
      ? 'Set ARCHNOVA_PG_TEST to a migrated PostgreSQL connection string'
      : null;

  const String owner = '22222222-2222-2222-2222-222222222222';

  final FloorPlan plan = FloorPlan(
    rooms: <Room>[
      const Room(
        id: 'rm_living',
        name: 'Living 1',
        kind: RoomKind.living,
        x: 2,
        y: 2,
        width: 6,
        height: 5,
        openings: <RoomOpening>[
          RoomOpening(
            id: 'op_door',
            kind: OpeningKind.door,
            side: WallSide.south,
            offset: 2,
            width: 0.9,
          ),
          RoomOpening(
            id: 'op_window',
            kind: OpeningKind.window,
            side: WallSide.north,
            offset: 1.5,
            width: 1.4,
            sillHeight: 1,
          ),
        ],
      ),
      const Room(
        id: 'rm_bed',
        name: 'Bedroom 1',
        kind: RoomKind.bedroom,
        x: 9.5,
        y: 2,
        width: 5,
        height: 4.25,
      ),
    ],
    zones: const <SiteZone>[
      SiteZone(
        id: 'zn_entrance',
        kind: SiteZoneKind.entrance,
        x: 2,
        y: 12,
        width: 2,
        height: 2,
      ),
      SiteZone(
        id: 'zn_garden',
        kind: SiteZoneKind.garden,
        x: 5,
        y: 12,
        width: 8,
        height: 6,
      ),
      SiteZone(
        id: 'zn_drive',
        kind: SiteZoneKind.driveway,
        x: 2,
        y: 20,
        width: 3,
        height: 6,
      ),
    ],
  );

  String literal(String value) => "'${value.replaceAll("'", "''")}'";

  /// Runs [body] as the signed-in owner, after creating a fresh project.
  String asOwner(String body) =>
      '''
set role authenticated;
set request.jwt.claim.sub = ${literal(owner)};
select public.create_project_with_plot(
  'Contract plot', null, 'rectangle', 20, 30, null
);
$body
reset role;
''';

  Future<ProcessResult> runSql(String sql) async {
    final File script = File(
      '${Directory.systemTemp.path}/archnova_contract_'
      '${DateTime.now().microsecondsSinceEpoch}.sql',
    )..writeAsStringSync(sql);
    try {
      return await Process.run(psql, <String>[
        dsn,
        '-v',
        'ON_ERROR_STOP=1',
        '-At',
        '-f',
        script.path,
      ]);
    } finally {
      script.deleteSync();
    }
  }

  setUpAll(() async {
    if (skip != null) return;
    final ProcessResult setup = await runSql('''
insert into auth.users (id, email, raw_user_meta_data)
values (${literal(owner)}, 'contract@archnova.test',
        '{"full_name":"Contract Tester"}')
on conflict (id) do nothing;

delete from public.projects where owner_id = ${literal(owner)};
''');
    if (setup.exitCode != 0) {
      fail('Database setup failed: ${setup.stderr}');
    }
  });

  test(
    'save_floor_plan stores rooms and zones and returns them intact',
    () async {
      final String payload = jsonEncode(plan.toJson());

      final ProcessResult saved = await runSql(
        asOwner('''
-- `(func()).id` evaluates the call once; `func() is not null` would compare the
-- whole composite and be false whenever any project column is null.
select (public.save_floor_plan(
  (select id from public.projects
    where owner_id = ${literal(owner)} order by created_at desc limit 1),
  ${literal(payload)}::jsonb
)).id is not null as saved;
'''),
      );

      expect(saved.exitCode, 0, reason: '${saved.stderr}');
      expect(
        saved.stdout.toString().split('\n').map((String l) => l.trim()),
        contains('t'),
      );

      final ProcessResult stored = await runSql('''
select coalesce(p.floor_plan, '[]'::jsonb)::text || '|' || p.rooms::text
  from public.projects p
 where p.owner_id = ${literal(owner)}
 order by p.created_at desc
 limit 1;
''');

      expect(stored.exitCode, 0, reason: '${stored.stderr}');
      final List<String> parts = stored.stdout.toString().trim().split('|');
      final FloorPlan roundTripped = FloorPlan.fromJson(jsonDecode(parts[0]));

      // Only room entries may drive the `projects.rooms` counter.
      expect(parts[1].trim(), '${plan.rooms.length}');
      expect(roundTripped.rooms.length, plan.rooms.length);
      expect(roundTripped.zones.length, plan.zones.length);
      expect(
        roundTripped.rooms.map((Room r) => r.name),
        plan.rooms.map((Room r) => r.name),
      );
      expect(
        roundTripped.zones.map((SiteZone z) => z.kind),
        plan.zones.map((SiteZone z) => z.kind),
      );
      expect(
        roundTripped.rooms.first.openings.map((RoomOpening o) => o.kind),
        plan.rooms.first.openings.map((RoomOpening o) => o.kind),
      );
    },
    skip: skip,
  );

  test('an unknown zone kind is rejected with 22023', () async {
    final String payload = jsonEncode(<Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'zn_bad',
        'type': 'zone',
        'kind': 'pool',
        'x': 1,
        'y': 1,
        'width': 3,
        'height': 3,
      },
    ]);

    final ProcessResult result = await runSql(
      asOwner('''
select public.save_floor_plan(
  (select id from public.projects
    where owner_id = ${literal(owner)} order by created_at desc limit 1),
  ${literal(payload)}::jsonb
);
'''),
    );

    expect(result.exitCode, isNot(0));
    expect(result.stderr.toString(), contains('Unknown site zone kind'));
  }, skip: skip);
}
