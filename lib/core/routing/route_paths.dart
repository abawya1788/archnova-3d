/// All navigable locations in one place so links cannot drift.
class RoutePaths {
  const RoutePaths._();

  static const String splash = '/splash';
  static const String login = '/login';

  static const String projects = '/projects';
  static const String newProject = '/projects/new';

  /// Pattern for a single project; [projectDetail] builds the concrete path.
  static const String projectDetailPattern = '/projects/:id';
  static String projectDetail(String id) => '/projects/$id';

  /// Room designer for one project (child of the detail route).
  static const String projectDesignSegment = 'design';
  static String projectDesign(String id) => '/projects/$id/design';

  /// Sprint 6 AI layout assistant for one project.
  static const String projectAssistantSegment = 'assistant';
  static String projectAssistant(String id) => '/projects/$id/assistant';

  static const String subscription = '/subscription';
  static const String admin = '/admin';
}
