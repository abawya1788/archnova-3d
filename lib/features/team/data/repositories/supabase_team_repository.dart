import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/project_role.dart';
import '../../domain/entities/team_member.dart';
import '../../domain/repositories/team_repository.dart';
import '../../domain/team_rules.dart';
import '../models/team_member_mapper.dart';

/// [TeamRepository] backed by `project_members`.
///
/// Both layers enforce the same rules: [TeamRules] rejects bad input while the
/// user types, and the database repeats the check in
/// `project_members_guard()`, so a crafted request cannot invite a second owner
/// or a ninth collaborator. The client-side check simply saves a round trip and
/// produces the same wording.
class SupabaseTeamRepository implements TeamRepository {
  SupabaseTeamRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<TeamMember>> members(String projectId) async {
    try {
      final List<Map<String, dynamic>> rows = await _client
          .from('project_members')
          .select(teamMemberColumns)
          .eq('project_id', projectId);

      final List<TeamMember> members = rows
          .map(teamMemberFromRow)
          .toList(growable: false);
      // Owner first, then editors, then viewers — the order the sheet reads.
      return members..sort(
        (TeamMember a, TeamMember b) => a.role.index.compareTo(b.role.index),
      );
    } on PostgrestException catch (error) {
      debugPrint('[ArchNova] members failed: ${error.code} ${error.message}');
      throw TeamFailure(_messageFor(error));
    }
  }

  @override
  Future<TeamMember> invite({
    required String projectId,
    required String email,
    required ProjectRole role,
  }) async {
    final List<TeamMember> current = await members(projectId);
    TeamRules.validateInvite(email: email, role: role, members: current);

    try {
      final Map<String, dynamic> row = await _client
          .from('project_members')
          .insert(<String, dynamic>{
            'project_id': projectId,
            'email': TeamRules.normaliseEmail(email),
            'role': role.dbValue,
            'status': 'invited',
            'invited_by': _client.auth.currentUser?.id,
          })
          .select(teamMemberColumns)
          .single();

      return teamMemberFromRow(row);
    } on PostgrestException catch (error) {
      debugPrint('[ArchNova] invite failed: ${error.code} ${error.message}');
      throw TeamFailure(_messageFor(error));
    }
  }

  @override
  Future<TeamMember> changeRole({
    required String projectId,
    required String memberId,
    required ProjectRole role,
  }) async {
    final List<TeamMember> current = await members(projectId);
    final TeamMember member = current.firstWhere(
      (TeamMember item) => item.id == memberId,
      orElse: () => throw const TeamFailure('That collaborator is gone.'),
    );
    TeamRules.validateRoleChange(member: member, role: role, members: current);

    try {
      final Map<String, dynamic> row = await _client
          .from('project_members')
          .update(<String, dynamic>{'role': role.dbValue})
          .eq('id', memberId)
          .select(teamMemberColumns)
          .single();
      return teamMemberFromRow(row);
    } on PostgrestException catch (error) {
      throw TeamFailure(_messageFor(error));
    }
  }

  @override
  Future<void> remove({
    required String projectId,
    required String memberId,
  }) async {
    final List<TeamMember> current = await members(projectId);
    final int index = current.indexWhere(
      (TeamMember item) => item.id == memberId,
    );
    if (index < 0) return;
    TeamRules.validateRemoval(current[index]);

    try {
      await _client.from('project_members').delete().eq('id', memberId);
    } on PostgrestException catch (error) {
      throw TeamFailure(_messageFor(error));
    }
  }

  String _messageFor(PostgrestException error) {
    return switch (error.code) {
      '23505' => 'That address already has access to this project.',
      '23514' => error.message,
      // A denial from `project_members_*` policies: only the owner manages.
      '42501' => 'Only the project owner can manage the team.',
      _ => 'The team change did not save (${error.code ?? 'error'}).',
    };
  }
}
