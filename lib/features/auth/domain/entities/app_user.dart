import 'package:material_ui/material_ui.dart';

/// Signed-in user as understood by the presentation layer.
///
/// Deliberately framework-free: Sprint 2 maps a Supabase `User` onto this
/// entity inside the data layer.
@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.isAdmin,
    required this.createdAt,
  });

  final String id;
  final String email;
  final String fullName;
  final bool isAdmin;
  final DateTime createdAt;

  /// Initials shown in avatars, e.g. "Ava Stone" -> "AS".
  String get initials {
    final List<String> parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return email.substring(0, 1).toUpperCase();
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get firstName {
    final String trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'Architect';
    return trimmed.split(RegExp(r'\s+')).first;
  }
}
