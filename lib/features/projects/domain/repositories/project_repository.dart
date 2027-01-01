import '../../../design/domain/entities/floor_plan.dart';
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

  /// Stores the floor plan of an existing project: rooms plus site zones.
  ///
  /// The plan must already have passed `BuildingRules`; the RPC re-checks the
  /// payload shape and syncs the derived room count.
  Future<Project> saveFloorPlan({
    required String projectId,
    required FloorPlan plan,
  });
}
