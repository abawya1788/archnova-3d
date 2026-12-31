import '../entities/land_plot.dart';
import '../entities/project.dart';

/// Contract for project persistence.
///
/// Implemented by `SupabaseProjectRepository` (real backend) and
/// `MockProjectRepository` (offline builds and tests).
abstract interface class ProjectRepository {
  Future<List<Project>> fetchProjects();

  Future<Project?> fetchProject(String id);

  /// Creates a project together with its mandatory [land] boundary in a single
  /// transaction. There is deliberately no way to create land-less projects.
  Future<Project> createProject({
    required String name,
    required String location,
    required LandPlot land,
  });
}
