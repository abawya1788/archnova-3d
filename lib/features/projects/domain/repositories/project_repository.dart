import '../entities/project.dart';

/// Contract for project persistence.
abstract interface class ProjectRepository {
  Future<List<Project>> fetchProjects();

  Future<Project> createProject({
    required String name,
    required String location,
    required double plotWidthMeters,
    required double plotLengthMeters,
  });
}
