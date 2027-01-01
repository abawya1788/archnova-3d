import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/admin_overview.dart';
import '../../domain/failures/admin_failure.dart';
import '../../domain/repositories/admin_repository.dart';
import '../mappers/admin_overview_mapper.dart';

/// Reads the `admin_overview()` aggregate.
///
/// The role check lives in the database, so a non-admin who reaches this screen
/// gets an empty dashboard with an explanation instead of other users' numbers.
class SupabaseAdminRepository implements AdminRepository {
  SupabaseAdminRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AdminOverview> fetchOverview() async {
    try {
      final Object? data = await _client.rpc<Object?>('admin_overview');
      if (data is! Map) {
        throw const AdminFailure(
          'The admin_overview function returned an unexpected payload.',
          code: 'bad_payload',
        );
      }
      return AdminOverviewMapper.fromRpc(Map<String, dynamic>.from(data));
    } on PostgrestException catch (error) {
      throw AdminFailure(_messageFor(error), code: error.code);
    }
  }

  String _messageFor(PostgrestException error) {
    return switch (error.code) {
      // Raised by admin_overview() for signed-in non-admins.
      '42501' => 'Your account does not have the admin role.',
      // Function not deployed yet (Sprint 5 migration missing).
      'PGRST202' || '42883' =>
        'The admin_overview function is missing. Apply the Sprint 5 migration.',
      _ => 'Could not load platform metrics (${error.code ?? 'error'}).',
    };
  }
}
