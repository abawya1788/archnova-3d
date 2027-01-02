import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../design/domain/entities/floor_plan.dart';
import '../../domain/entities/land_plot.dart';
import '../../domain/entities/project.dart';
import '../../domain/failures/project_failure.dart';
import '../../domain/repositories/project_repository.dart';
import '../models/project_mapper.dart';

/// Production [ProjectRepository] backed by PostgREST + Row Level Security.
///
/// Reads always filter by `owner_id` in addition to the RLS policy, so a
/// misconfigured policy can never leak another account's data to the UI.
class SupabaseProjectRepository implements ProjectRepository {
  SupabaseProjectRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Project>> fetchProjects() async {
    final String ownerId = _requireUserId();
    try {
      final List<Map<String, dynamic>> rows = await _client
          .from('projects')
          .select(projectSelectColumns)
          .eq('owner_id', ownerId)
          .order('updated_at', ascending: false);

      return rows.map(projectFromRow).toList(growable: false);
    } on PostgrestException catch (error) {
      debugPrint(
        '[ArchNova] fetchProjects failed: ${error.code} ${error.message}',
      );
      throw ProjectFailure.fromCode(error.code, error.message);
    }
  }

  @override
  Future<Project?> fetchProject(String id) async {
    final String ownerId = _requireUserId();
    try {
      final Map<String, dynamic>? row = await _client
          .from('projects')
          .select(projectSelectColumns)
          .eq('owner_id', ownerId)
          .eq('id', id)
          .maybeSingle();

      return row == null ? null : projectFromRow(row);
    } on PostgrestException catch (error) {
      throw ProjectFailure.fromCode(error.code, error.message);
    }
  }

  @override
  Future<Project> createProject({
    required String name,
    required String location,
    required LandPlot land,
  }) async {
    _requireUserId();
    if (!land.isValid) {
      throw const ProjectFailure(
        'Define the land boundary before creating the project.',
      );
    }

    try {
      final dynamic response = await _client.rpc(
        'create_project_with_plot',
        params: createProjectRpcParams(
          name: name,
          location: location,
          land: land,
        ),
      );

      final String? projectId = response is Map
          ? response['id'] as String?
          : null;
      if (projectId == null) {
        throw const ProjectFailure(
          'The backend did not return the new project.',
        );
      }

      final Project? project = await fetchProject(projectId);
      if (project == null) {
        throw const ProjectFailure('The new project could not be reloaded.');
      }
      return project;
    } on PostgrestException catch (error) {
      debugPrint(
        '[ArchNova] createProject failed: ${error.code} ${error.message}',
      );
      throw ProjectFailure.fromCode(error.code, error.message);
    }
  }

  @override
  Future<Project> saveFloorPlan({
    required String projectId,
    required FloorPlan plan,
  }) async {
    _requireUserId();

    try {
      // Rooms and site zones share one JSON array; zone entries carry a
      // `type` tag so the RPC can keep the room counter honest.
      await _client.rpc(
        'save_floor_plan',
        params: <String, dynamic>{
          'p_project_id': projectId,
          'p_rooms': plan.toJson(),
        },
      );

      final Project? project = await fetchProject(projectId);
      if (project == null) {
        throw const ProjectFailure('The saved plan could not be reloaded.');
      }
      return project;
    } on PostgrestException catch (error) {
      debugPrint(
        '[ArchNova] saveFloorPlan failed: ${error.code} ${error.message}',
      );
      throw ProjectFailure.fromCode(error.code, error.message);
    }
  }

  String _requireUserId() {
    final String? id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const ProjectFailure(
        'Your session expired. Please sign in again.',
        code: '28000',
      );
    }
    return id;
  }
}
