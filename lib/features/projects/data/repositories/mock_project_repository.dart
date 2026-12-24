import '../../../../core/config/app_config.dart';
import '../../domain/entities/project.dart';
import '../../domain/repositories/project_repository.dart';

/// In-memory [ProjectRepository] seeded with believable demo projects.
///
/// The list survives navigation but not an app restart, which is exactly what
/// we want before Supabase is wired in.
class MockProjectRepository implements ProjectRepository {
  MockProjectRepository() : _projects = _seedProjects();

  final List<Project> _projects;

  @override
  Future<List<Project>> fetchProjects() async {
    await Future<void>.delayed(AppConfig.mockLatency);
    return List<Project>.unmodifiable(
      [..._projects]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)),
    );
  }

  @override
  Future<Project> createProject({
    required String name,
    required String location,
    required double plotWidthMeters,
    required double plotLengthMeters,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);

    final Project project = Project(
      id: 'prj_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      location: location.isEmpty ? 'Unassigned' : location,
      plotWidthMeters: plotWidthMeters,
      plotLengthMeters: plotLengthMeters,
      rooms: 0,
      updatedAt: DateTime.now(),
      status: ProjectStatus.planning,
      paletteIndex: _projects.length % 3,
    );

    _projects.add(project);
    return project;
  }

  static List<Project> _seedProjects() {
    final DateTime now = DateTime.now();
    return [
      Project(
        id: 'prj_cascade',
        name: 'Cascade Courtyard House',
        location: 'Boulder, CO',
        plotWidthMeters: 32,
        plotLengthMeters: 45,
        rooms: 9,
        updatedAt: now.subtract(const Duration(hours: 3)),
        status: ProjectStatus.inProgress,
        paletteIndex: 0,
      ),
      Project(
        id: 'prj_olive',
        name: 'Olive Grove Villa',
        location: 'Puglia, Italy',
        plotWidthMeters: 48,
        plotLengthMeters: 62,
        rooms: 12,
        updatedAt: now.subtract(const Duration(days: 1, hours: 5)),
        status: ProjectStatus.inProgress,
        paletteIndex: 1,
      ),
      Project(
        id: 'prj_lakeside',
        name: 'Lakeside Retreat',
        location: 'Queenstown, NZ',
        plotWidthMeters: 24,
        plotLengthMeters: 30,
        rooms: 5,
        updatedAt: now.subtract(const Duration(days: 4)),
        status: ProjectStatus.completed,
        paletteIndex: 2,
      ),
      Project(
        id: 'prj_terrace',
        name: 'Terrace 14',
        location: 'Lisbon, Portugal',
        plotWidthMeters: 15,
        plotLengthMeters: 28,
        rooms: 0,
        updatedAt: now.subtract(const Duration(days: 9)),
        status: ProjectStatus.planning,
        paletteIndex: 1,
      ),
    ];
  }
}
