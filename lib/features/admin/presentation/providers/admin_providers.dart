import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/mock_admin_repository.dart';
import '../../domain/entities/admin_overview.dart';

final adminRepositoryProvider = Provider<MockAdminRepository>(
  (ref) => MockAdminRepository(),
);

final adminOverviewProvider = FutureProvider<AdminOverview>((ref) {
  return ref.watch(adminRepositoryProvider).fetchOverview();
});
