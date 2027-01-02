import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/repositories/mock_project_repository.dart';
import '../../data/repositories/supabase_project_repository.dart';
import '../../domain/entities/land_plot.dart';
import '../../domain/entities/project.dart';
import '../../domain/repositories/project_repository.dart';

/// Backend switch: Supabase when the build carries credentials, mock otherwise.
final projectRepositoryProvider = Provider<ProjectRepository>((ref) {
  if (AppConfig.useMockData) return MockProjectRepository();
  return SupabaseProjectRepository(Supabase.instance.client);
});

/// Async list of projects plus creation support.
///
/// The list is scoped to the signed-in user: switching accounts rebuilds the
/// controller and refetches, so one account never sees another's workspace.
class ProjectsController extends AsyncNotifier<List<Project>> {
  @override
  Future<List<Project>> build() {
    final String? userId = ref.watch(currentUserProvider.select((u) => u?.id));
    if (userId == null) return Future<List<Project>>.value(const <Project>[]);
    return ref.read(projectRepositoryProvider).fetchProjects();
  }

  Future<Project> createProject({
    required String name,
    required String location,
    required LandPlot land,
  }) async {
    final Project project = await ref
        .read(projectRepositoryProvider)
        .createProject(name: name, location: location, land: land);

    state = AsyncData(<Project>[project, ...state.value ?? const <Project>[]]);
    return project;
  }

  /// Applies a project returned by the backend without a full refetch, so the
  /// detail page and dashboard stay in sync right after a save.
  void replaceProject(Project project) {
    final List<Project> current = state.value ?? const <Project>[];
    final int index = current.indexWhere(
      (Project item) => item.id == project.id,
    );
    if (index < 0) {
      state = AsyncData(<Project>[project, ...current]);
      return;
    }
    final List<Project> next = <Project>[...current];
    next[index] = project;
    state = AsyncData(next);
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

/// Single project for the detail route, read from the cached list.
final projectByIdProvider = Provider.autoDispose
    .family<AsyncValue<Project?>, String>((ref, id) {
      final AsyncValue<List<Project>> projects = ref.watch(
        projectsControllerProvider,
      );

      return projects.whenData((List<Project> list) {
        for (final Project project in list) {
          if (project.id == id) return project;
        }
        return null;
      });
    });

/// Aggregated numbers shown on the dashboard.
final projectStatsProvider = Provider<ProjectStats>((ref) {
  final List<Project> projects =
      ref.watch(projectsControllerProvider).value ?? const <Project>[];

  return ProjectStats(
    totalProjects: projects.length,
    activeProjects: projects
        .where((p) => p.status != ProjectStatus.completed)
        .length,
    totalAreaSquareMeters: projects.fold(
      0,
      (double sum, Project project) => sum + project.areaSquareMeters,
    ),
    totalRooms: projects.fold(
      0,
      (int sum, Project project) => sum + project.rooms,
    ),
    projectsWithPlan: projects.where((p) => p.floorPlan.isNotEmpty).length,
  );
});

/// Immutable stats DTO used by the dashboard header cards.
class ProjectStats {
  const ProjectStats({
    required this.totalProjects,
    required this.activeProjects,
    required this.totalAreaSquareMeters,
    required this.totalRooms,
    required this.projectsWithPlan,
  });

  final int totalProjects;
  final int activeProjects;
  final double totalAreaSquareMeters;
  final int totalRooms;

  /// Projects that already have rooms or outdoor areas, i.e. something to show
  /// in the 3D view.
  final int projectsWithPlan;
}
