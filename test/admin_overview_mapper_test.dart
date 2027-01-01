import 'package:archnova_3d/features/admin/data/mappers/admin_overview_mapper.dart';
import 'package:archnova_3d/features/admin/domain/entities/admin_overview.dart';
import 'package:flutter_test/flutter_test.dart';

/// Payload shaped exactly like `public.admin_overview()`.
Map<String, dynamic> rpcPayload() => <String, dynamic>{
      'totalUsers': 2,
      'totalProjects': 3,
      'paidSubscribers': 1,
      'monthlyRevenueCents': 1500,
      'usersLast7Days': 2,
      'projectsLast7Days': 1,
      'planBreakdown': <String, dynamic>{'explorer': 1, 'architect': 1},
      'weeklyActivity': <dynamic>[
        <String, dynamic>{
          'label': 'Mon',
          'date': '2026-12-22',
          'projects': 1,
          'signUps': 0,
        },
        <String, dynamic>{
          'label': 'Tue',
          'date': '2026-12-23',
          'projects': 0,
          'signUps': 2,
        },
      ],
      'recentUsers': <dynamic>[
        <String, dynamic>{
          'name': 'Contract Tester',
          'email': 'contract@archnova.test',
          'plan': 'architect',
          'joinedAt': '2026-12-23T10:00:00+00:00',
        },
      ],
    };

void main() {
  test('maps the RPC payload into the dashboard entity', () {
    final AdminOverview overview =
        AdminOverviewMapper.fromRpc(rpcPayload());

    expect(overview.totalUsers, 2);
    expect(overview.totalProjects, 3);
    expect(overview.paidSubscribers, 1);
    // Cents in SQL, dollars in the UI.
    expect(overview.monthlyRevenue, 15.0);
    expect(overview.conversionRate, 50.0);
    expect(overview.weeklyActivity, hasLength(2));
    expect(overview.weeklyActivity.first.label, 'Mon');
    expect(overview.weeklyActivity.last.signUps, 2);
    expect(overview.planBreakdown, <String, int>{'Explorer': 1, 'Architect': 1});
    expect(overview.recentUsers.single.plan, 'Architect');
    expect(overview.recentUsers.single.joinedAt.isUtc, isFalse);
  });

  test('tolerates a payload from an older migration', () {
    final AdminOverview overview =
        AdminOverviewMapper.fromRpc(<String, dynamic>{'totalUsers': 5});

    expect(overview.totalUsers, 5);
    expect(overview.totalProjects, 0);
    expect(overview.monthlyRevenue, 0);
    expect(overview.weeklyActivity, isEmpty);
    expect(overview.recentUsers, isEmpty);
    expect(overview.planBreakdown, isEmpty);
    expect(overview.conversionRate, 0);
  });

  test('plan labels are capitalised, unknown keys fall back', () {
    expect(AdminOverviewMapper.planLabel('studio'), 'Studio');
    expect(AdminOverviewMapper.planLabel('explorer'), 'Explorer');
    expect(AdminOverviewMapper.planLabel(''), 'Explorer');
  });
}
