import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../data/repositories/mock_admin_repository.dart';
import '../../data/repositories/supabase_admin_repository.dart';
import '../../domain/entities/admin_overview.dart';
import '../../domain/repositories/admin_repository.dart';

/// Backend switch: the real aggregate with credentials, demo numbers otherwise.
final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  if (AppConfig.useMockData) return MockAdminRepository();
  return SupabaseAdminRepository(Supabase.instance.client);
});

/// True when the numbers on screen are sample data, so the page can say so.
final adminUsesMockDataProvider = Provider<bool>(
  (ref) => AppConfig.useMockData,
);

final adminOverviewProvider = FutureProvider<AdminOverview>((ref) {
  return ref.watch(adminRepositoryProvider).fetchOverview();
});
