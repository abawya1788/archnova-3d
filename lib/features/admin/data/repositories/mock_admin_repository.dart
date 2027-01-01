import '../../../../core/config/app_config.dart';
import '../../domain/entities/admin_overview.dart';
import '../../domain/repositories/admin_repository.dart';

/// Static admin metrics used by builds without Supabase credentials.
class MockAdminRepository implements AdminRepository {
  @override
  Future<AdminOverview> fetchOverview() async {
    await Future<void>.delayed(AppConfig.mockLatency);
    final DateTime now = DateTime.now();

    return AdminOverview(
      totalUsers: 2487,
      totalProjects: 6142,
      paidSubscribers: 812,
      monthlyRevenue: 24680,
      usersLast7Days: 174,
      projectsLast7Days: 389,
      planBreakdown: const <String, int>{
        'Explorer': 1675,
        'Architect': 641,
        'Studio': 171,
      },
      weeklyActivity: const <DailyActivity>[
        DailyActivity(label: 'Mon', projects: 42, signUps: 18),
        DailyActivity(label: 'Tue', projects: 58, signUps: 24),
        DailyActivity(label: 'Wed', projects: 51, signUps: 21),
        DailyActivity(label: 'Thu', projects: 67, signUps: 31),
        DailyActivity(label: 'Fri', projects: 74, signUps: 28),
        DailyActivity(label: 'Sat', projects: 49, signUps: 26),
        DailyActivity(label: 'Sun', projects: 48, signUps: 26),
      ],
      recentUsers: <AdminUserSummary>[
        AdminUserSummary(
          name: 'Ava Stone',
          email: 'ava.stone@studiohaus.co',
          plan: 'Architect',
          joinedAt: now.subtract(const Duration(minutes: 42)),
        ),
        AdminUserSummary(
          name: 'Noah Kim',
          email: 'noah.kim@gmail.com',
          plan: 'Explorer',
          joinedAt: now.subtract(const Duration(hours: 5)),
        ),
        AdminUserSummary(
          name: 'Marta Ferreira',
          email: 'marta@atelier-lx.pt',
          plan: 'Studio',
          joinedAt: now.subtract(const Duration(days: 1, hours: 2)),
        ),
        AdminUserSummary(
          name: 'Daniel Okafor',
          email: 'd.okafor@outlook.com',
          plan: 'Architect',
          joinedAt: now.subtract(const Duration(days: 1, hours: 9)),
        ),
        AdminUserSummary(
          name: 'Sofia Rossi',
          email: 'sofia.rossi@casanuova.it',
          plan: 'Explorer',
          joinedAt: now.subtract(const Duration(days: 2)),
        ),
      ],
    );
  }
}
