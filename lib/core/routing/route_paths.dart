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

  static const String subscription = '/subscription';
  static const String admin = '/admin';
}
