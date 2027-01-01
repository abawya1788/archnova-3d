/// What a collaborator is allowed to do inside one project.
///
/// Roles are per project, not per account: the same person can own one land and
/// be a viewer on somebody else's. Order matters — [owner] is the widest role
/// and [viewer] the narrowest, so comparisons like `role.index <= ...` are
/// meaningful.
enum ProjectRole {
  owner,
  editor,
  viewer;

  static ProjectRole fromDb(String? value) => switch (value) {
    'owner' => ProjectRole.owner,
    'editor' => ProjectRole.editor,
    _ => ProjectRole.viewer,
  };

  String get dbValue => name;

  String get label => switch (this) {
    ProjectRole.owner => 'Owner',
    ProjectRole.editor => 'Editor',
    ProjectRole.viewer => 'Viewer',
  };

  /// One line the invite sheet can show next to the role.
  String get description => switch (this) {
    ProjectRole.owner => 'Full control, including the team and deletion',
    ProjectRole.editor => 'Can draw, import and save the plan',
    ProjectRole.viewer => 'Can view and export, cannot change the plan',
  };

  /// Drawing, importing and saving the floor plan.
  bool get canEdit => this != ProjectRole.viewer;

  /// Inviting, re-roling and removing collaborators.
  bool get canManageTeam => this == ProjectRole.owner;
}
