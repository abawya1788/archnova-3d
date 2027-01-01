import '../../domain/entities/admin_overview.dart';

/// Maps the JSONB returned by `public.admin_overview()` to [AdminOverview].
///
/// The RPC already aggregates, so this is a pure shape conversion. Missing keys
/// fall back to zero/empty rather than throwing: an older migration must not
/// break the whole dashboard.
class AdminOverviewMapper {
  const AdminOverviewMapper._();

  static AdminOverview fromRpc(Map<String, dynamic> json) {
    return AdminOverview(
      totalUsers: _int(json['totalUsers']),
      totalProjects: _int(json['totalProjects']),
      paidSubscribers: _int(json['paidSubscribers']),
      // SQL sends cents so no floating point is involved in the sum.
      monthlyRevenue: _int(json['monthlyRevenueCents']) / 100,
      usersLast7Days: _int(json['usersLast7Days']),
      projectsLast7Days: _int(json['projectsLast7Days']),
      planBreakdown: _planBreakdown(json['planBreakdown']),
      weeklyActivity: _activity(json['weeklyActivity']),
      recentUsers: _recentUsers(json['recentUsers']),
    );
  }

  static int _int(Object? value) => switch (value) {
        num n => n.toInt(),
        String s => int.tryParse(s) ?? 0,
        _ => 0,
      };

  /// `{"explorer": 12, "architect": 4}` → `{"Explorer": 12, "Architect": 4}`.
  static Map<String, int> _planBreakdown(Object? raw) {
    if (raw is! Map) return const <String, int>{};
    return <String, int>{
      for (final MapEntry<Object?, Object?> entry in raw.entries)
        planLabel('${entry.key}'): _int(entry.value),
    };
  }

  static List<DailyActivity> _activity(Object? raw) {
    if (raw is! List) return const <DailyActivity>[];
    return <DailyActivity>[
      for (final Object? entry in raw)
        if (entry is Map)
          DailyActivity(
            label: (entry['label'] as String?) ?? '',
            projects: _int(entry['projects']),
            signUps: _int(entry['signUps']),
          ),
    ];
  }

  static List<AdminUserSummary> _recentUsers(Object? raw) {
    if (raw is! List) return const <AdminUserSummary>[];
    return <AdminUserSummary>[
      for (final Object? entry in raw)
        if (entry is Map)
          AdminUserSummary(
            name: (entry['name'] as String?) ?? 'Unnamed',
            email: (entry['email'] as String?) ?? '',
            plan: planLabel('${entry['plan']}'),
            joinedAt: DateTime.tryParse('${entry['joinedAt']}')?.toLocal() ??
                DateTime.now(),
          ),
    ];
  }

  /// Database plan keys are lowercase (`architect`); the UI shows `Architect`.
  static String planLabel(String key) {
    if (key.isEmpty) return 'Explorer';
    return key[0].toUpperCase() + key.substring(1);
  }
}
