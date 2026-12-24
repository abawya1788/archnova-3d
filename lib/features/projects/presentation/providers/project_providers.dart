import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/mock_project_repository.dart';
import '../../domain/entities/project.dart';
import '../../domain/repositories/project_repository.dart';

/// Overridden with a Supabase-backed implementation in Sprint 2.
final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => MockProjectRepository(),
);

/// Async list of projects plus creation support.
class ProjectsController extends AsyncNotifier<List<Project>> {
  @override
  Future<List<Project>> build() {
    return ref.read(projectRepositoryProvider).fetchProjects();
  }

  Future<Project?> createProject({
    required String name,
    required String location,
    required double plotWidthMeters,
    required double plotLengthMeters,
  }) async {
    try {
      final Project project =
          await ref.read(projectRepositoryProvider).createProject(
                name: name,
                location: location,
                plotWidthMeters: plotWidthMeters,
                plotLengthMeters: plotLengthMeters,
              );

      state = AsyncData(<Project>[project, ...state.value ?? const []]);
      return project;
    } on Exception catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      return null;
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(projectRepositoryProvider).fetchProjects(),
    );
  }
}

final projectsControllerProvider =
    AsyncNotifierProvider<ProjectsController, List<Project>>(
  ProjectsController.new,
);

/// Aggregated numbers shown on the dashboard.
final projectStatsProvider = Provider<ProjectStats>((ref) {
  final List<Project> projects =
      ref.watch(projectsControllerProvider).value ?? const <Project>[];

  return ProjectStats(
    totalProjects: projects.length,
    activeProjects:
        projects.where((p) => p.status != ProjectStatus.completed).length,
    totalAreaSquareMeters: projects.fold(
      0,
      (double sum, Project project) => sum + project.areaSquareMeters,
    ),
    totalRooms: projects.fold(0, (int sum, Project project) => sum + project.rooms),
  );
});

/// Immutable stats DTO used by the dashboard header cards.
class ProjectStats {
  const ProjectStats({
    required this.totalProjects,
    required this.activeProjects,
    required this.totalAreaSquareMeters,
    required this.totalRooms,
  });

  final int totalProjects;
  final int activeProjects;
  final double totalAreaSquareMeters;
  final int totalRooms;
}
