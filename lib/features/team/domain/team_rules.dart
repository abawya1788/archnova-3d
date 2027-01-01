import 'entities/project_role.dart';
import 'entities/team_member.dart';

/// Raised when an invitation or a role change breaks a sharing rule.
class TeamFailure implements Exception {
  const TeamFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sharing rules that must hold no matter which repository is plugged in.
///
/// They live in the domain so the invite sheet can validate while the user
/// types and the repository can reject the same input when a backend is behind
/// it. Both produce the same messages.
class TeamRules {
  const TeamRules._();

  /// Mirrors the workspace limit planned for the paid tiers.
  static const int maxCollaborators = 8;

  static String normaliseEmail(String raw) => raw.trim().toLowerCase();

  /// Deliberately pragmatic: something@something.tld, no spaces.
  static bool isValidEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(email.trim());

  /// Throws [TeamFailure] when [email] cannot be invited as [role].
  static void validateInvite({
    required String email,
    required ProjectRole role,
    required List<TeamMember> members,
  }) {
    final String normalised = normaliseEmail(email);
    if (normalised.isEmpty) {
      throw const TeamFailure('Enter the email address to invite.');
    }
    if (!isValidEmail(normalised)) {
      throw const TeamFailure('That does not look like an email address.');
    }
    if (role == ProjectRole.owner) {
      throw const TeamFailure(
        'A project has one owner. Invite as editor or viewer and transfer '
        'ownership separately.',
      );
    }
    if (members.any((TeamMember member) => member.email == normalised)) {
      throw TeamFailure('$normalised already has access to this project.');
    }
    if (members.length >= maxCollaborators) {
      throw TeamFailure(
        'This workspace is full ($maxCollaborators people). Remove a '
        'collaborator first.',
      );
    }
  }

  /// Throws [TeamFailure] when [member] may not be demoted or removed.
  ///
  /// The owner is never removable from the team sheet: deleting the project is
  /// the action that ends their access.
  static void validateRemoval(TeamMember member) {
    if (member.isOwner) {
      throw const TeamFailure(
        'The owner cannot be removed from a project they own.',
      );
    }
  }

  /// Throws [TeamFailure] when a role change would leave the project without an
  /// owner.
  static void validateRoleChange({
    required TeamMember member,
    required ProjectRole role,
    required List<TeamMember> members,
  }) {
    if (!member.isOwner || role == ProjectRole.owner) return;
    final int owners = members
        .where((TeamMember other) => other.role == ProjectRole.owner)
        .length;
    if (owners <= 1) {
      throw const TeamFailure(
        'This project needs an owner. Invite a second owner before changing '
        'this role.',
      );
    }
  }

  /// Role of [email] in [members], or owner when the address is not listed:
  /// an unlisted account can only see the project because it created it.
  static ProjectRole roleOf(List<TeamMember> members, String? email) {
    if (email == null) return ProjectRole.owner;
    final String normalised = normaliseEmail(email);
    for (final TeamMember member in members) {
      if (member.email == normalised) return member.role;
    }
    return ProjectRole.owner;
  }
}
