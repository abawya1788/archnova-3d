import 'package:material_ui/material_ui.dart';

/// Aggregated platform metrics for the admin dashboard.
///
/// Values are mocked in Sprint 1 and will come from a Supabase view later.
@immutable
class AdminOverview {
  const AdminOverview({
    required this.totalUsers,
    required this.totalProjects,
    required this.paidSubscribers,
    required this.monthlyRevenue,
    required this.usersLast7Days,
    required this.projectsLast7Days,
    required this.weeklyActivity,
    required this.recentUsers,
    required this.planBreakdown,
  });

  final int totalUsers;
  final int totalProjects;
  final int paidSubscribers;
  final double monthlyRevenue;
  final int usersLast7Days;
  final int projectsLast7Days;
  final List<DailyActivity> weeklyActivity;
  final List<AdminUserSummary> recentUsers;
  final Map<String, int> planBreakdown;

  double get conversionRate =>
      totalUsers == 0 ? 0 : (paidSubscribers / totalUsers) * 100;
}

/// One bar of the weekly activity chart.
@immutable
class DailyActivity {
  const DailyActivity({
    required this.label,
    required this.projects,
    required this.signUps,
  });

  final String label;
  final int projects;
  final int signUps;
}

/// Row shown in the "newest accounts" table.
@immutable
class AdminUserSummary {
  const AdminUserSummary({
    required this.name,
    required this.email,
    required this.plan,
    required this.joinedAt,
  });

  final String name;
  final String email;
  final String plan;
  final DateTime joinedAt;
}
