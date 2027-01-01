import '../../../../core/config/app_config.dart';
import '../../../../core/geometry/plot_geometry.dart';
import '../../../design/domain/entities/floor_plan.dart';
import '../../../design/domain/entities/room.dart';
import '../../domain/entities/land_plot.dart';
import '../../domain/entities/project.dart';
import '../../domain/repositories/project_repository.dart';

/// In-memory [ProjectRepository] seeded with believable demo projects.
///
/// Used when the build has no Supabase credentials (tests, offline UI work), so
/// the app is always demoable without a backend.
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
  Future<Project?> fetchProject(String id) async {
    await Future<void>.delayed(AppConfig.mockLatency);
    for (final Project project in _projects) {
      if (project.id == id) return project;
    }
    return null;
  }

  @override
  Future<Project> createProject({
    required String name,
    required String location,
    required LandPlot land,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);

    final Project project = Project(
      id: 'prj_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      location: location.isEmpty ? 'Unassigned' : location,
      land: land,
      rooms: 0,
      updatedAt: DateTime.now(),
      createdAt: DateTime.now(),
      status: ProjectStatus.planning,
      paletteIndex: _projects.length % 3,
    );

    _projects.add(project);
    return project;
  }

  @override
  Future<Project> saveFloorPlan({
    required String projectId,
    required List<Room> rooms,
  }) async {
    await Future<void>.delayed(AppConfig.mockLatency);

    final int index =
        _projects.indexWhere((Project project) => project.id == projectId);
    if (index < 0) {
      throw StateError('Project $projectId not found in the mock store.');
    }

    final Project updated = _projects[index].copyWith(
      rooms: rooms.length,
      floorPlan: FloorPlan(rooms: List<Room>.unmodifiable(rooms)),
      updatedAt: DateTime.now(),
    );
    _projects[index] = updated;
    return updated;
  }

  static List<Project> _seedProjects() {
    final DateTime now = DateTime.now();
    return <Project>[
      Project(
        id: 'prj_cascade',
        name: 'Cascade Courtyard House',
        location: 'Boulder, CO',
        land: LandPlot.rectangle(widthMeters: 32, lengthMeters: 45),
        rooms: 9,
        updatedAt: now.subtract(const Duration(hours: 3)),
        createdAt: now.subtract(const Duration(days: 21)),
        status: ProjectStatus.inProgress,
        paletteIndex: 0,
      ),
      Project(
        id: 'prj_olive',
        name: 'Olive Grove Villa',
        location: 'Puglia, Italy',
        land: LandPlot.polygon(const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 48, y: 6),
          PlotPoint(x: 56, y: 38),
          PlotPoint(x: 22, y: 62),
          PlotPoint(x: 4, y: 40),
        ]),
        rooms: 12,
        updatedAt: now.subtract(const Duration(days: 1, hours: 5)),
        createdAt: now.subtract(const Duration(days: 44)),
        status: ProjectStatus.inProgress,
        paletteIndex: 1,
      ),
      Project(
        id: 'prj_lakeside',
        name: 'Lakeside Retreat',
        location: 'Queenstown, NZ',
        land: LandPlot.rectangle(widthMeters: 24, lengthMeters: 30),
        rooms: 5,
        updatedAt: now.subtract(const Duration(days: 4)),
        createdAt: now.subtract(const Duration(days: 90)),
        status: ProjectStatus.completed,
        paletteIndex: 2,
      ),
      Project(
        id: 'prj_terrace',
        name: 'Terrace 14',
        location: 'Lisbon, Portugal',
        land: LandPlot.polygon(const <PlotPoint>[
          PlotPoint(x: 0, y: 0),
          PlotPoint(x: 15, y: 0),
          PlotPoint(x: 15, y: 18),
          PlotPoint(x: 7, y: 28),
          PlotPoint(x: 0, y: 18),
        ]),
        rooms: 0,
        updatedAt: now.subtract(const Duration(days: 9)),
        createdAt: now.subtract(const Duration(days: 9)),
        status: ProjectStatus.planning,
        paletteIndex: 1,
      ),
    ];
  }
}
