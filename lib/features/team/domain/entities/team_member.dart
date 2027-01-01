import 'package:material_ui/material_ui.dart' show immutable;

import 'project_role.dart';

/// Whether an invitee has accepted yet.
enum MemberStatus {
  active,
  invited;

  static MemberStatus fromDb(String? value) =>
      value == 'invited' ? MemberStatus.invited : MemberStatus.active;
}

/// One person with access to a project.
///
/// `email` is the identity: invitations are sent to an address, and the row is
/// matched to the signed-in account by email until the backend has real user
/// ids. `name` is optional, so a fresh invite shows the address.
@immutable
class TeamMember {
  const TeamMember({
    required this.id,
    required this.projectId,
    required this.email,
    required this.role,
    this.name,
    this.status = MemberStatus.active,
    this.invitedAt,
  });

  final String id;
  final String projectId;
  final String email;
  final ProjectRole role;
  final String? name;
  final MemberStatus status;
  final DateTime? invitedAt;

  bool get isOwner => role == ProjectRole.owner;

  bool get isPending => status == MemberStatus.invited;

  /// Name when the person has one, otherwise the address local part.
  String get displayName {
    final String? trimmed = name?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    final String local = email.split('@').first;
    return local
        .split(RegExp(r'[._-]+'))
        .where((String word) => word.isNotEmpty)
        .map((String word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  /// Up to two letters for the avatar circle.
  String get initials {
    final List<String> words = displayName
        .split(' ')
        .where((String word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) return email.isEmpty ? '?' : email[0].toUpperCase();
    if (words.length == 1) return words.first[0].toUpperCase();
    return (words.first[0] + words.last[0]).toUpperCase();
  }

  TeamMember copyWith({
    String? email,
    String? name,
    ProjectRole? role,
    MemberStatus? status,
  }) {
    return TeamMember(
      id: id,
      projectId: projectId,
      email: email ?? this.email,
      role: role ?? this.role,
      name: name ?? this.name,
      status: status ?? this.status,
      invitedAt: invitedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TeamMember &&
      other.id == id &&
      other.projectId == projectId &&
      other.email == email &&
      other.name == name &&
      other.role == role &&
      other.status == status;

  @override
  int get hashCode => Object.hash(id, projectId, email, name, role, status);
}
