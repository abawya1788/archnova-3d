import 'package:flutter/gestures.dart'
    show PointerScrollEvent, PointerSignalEvent;
import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../domain/entities/building_scene.dart';
import '../../domain/entities/floor_plan.dart';
import '../controllers/floor_plan_controller.dart';
import 'floor_plan_painter.dart';
import 'scene_3d_painter.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../../../core/localization/app_localizations.dart';

/// Dollhouse preview of the saved plan: orbit by dragging, zoom with the wheel
/// or the on-screen buttons.
class Scene3DView extends StatefulWidget {
  const Scene3DView({super.key, required this.controller});

  final FloorPlanController controller;

  @override
  State<Scene3DView> createState() => _Scene3DViewState();
}

class _Scene3DViewState extends State<Scene3DView> {
  static const double _initialYaw = -0.62;
  static const double _initialPitch = 0.62;

  double _yaw = _initialYaw;
  double _pitch = _initialPitch;
  double _zoom = 1;

  /// Extruding a plan is the expensive half of the 3D view, and orbiting only
  /// changes the camera. The geometry is therefore rebuilt only when the plan
  /// itself changes (FloorPlan compares by value).
  FloorPlan? _scenePlan;
  BuildingScene? _scene;

  BuildingScene _sceneFor(FloorPlan plan) {
    if (_scene != null && _scenePlan == plan) return _scene!;
    _scenePlan = plan;
    _scene = BuildingScene.fromPlan(plan, colorOf: roomKindColor);
    return _scene!;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final FloorPlan plan = widget.controller.plan;
        final BuildingScene scene = _sceneFor(plan);
        final List<Point3> ground = <Point3>[
          for (final PlotPoint corner in widget.controller.land.corners)
            Point3(corner.x, corner.y, 0),
        ];

        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: Listener(
                onPointerSignal: (PointerSignalEvent event) {
                  if (event is! PointerScrollEvent) return;
                  setState(() {
                    _zoom = (_zoom - event.scrollDelta.dy * 0.0012).clamp(
                      0.45,
                      2.6,
                    );
                  });
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (DragUpdateDetails details) {
                    setState(() {
                      _yaw -= details.delta.dx * 0.008;
                      _pitch = (_pitch + details.delta.dy * 0.006).clamp(
                        0.12,
                        1.35,
                      );
                    });
                  },
                  child: CustomPaint(
                    painter: Scene3DPainter(
                      scene: scene,
                      groundCorners: ground,
                      yaw: _yaw,
                      pitch: _pitch,
                      zoom: _zoom,
                      background: theme.colorScheme.surface,
                      outline: theme.colorScheme.onSurface,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            if (plan.isEmpty)
              Center(child: _EmptyHint(color: theme.colorScheme.onSurface)),
            Positioned(
              left: 12,
              bottom: 12,
              child: _ViewChip(
                icon: Icons.view_in_ar_outlined,
                label:
                    '${BuildingSceneDefaults.wallHeightM.toStringAsFixed(1)} m walls · '
                    '${plan.count} rooms',
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: Row(
                children: <Widget>[
                  _RoundButton(
                    icon: Icons.zoom_out,
                    tooltip: context.tr('Zoom out'),
                    onTap: () =>
                        setState(() => _zoom = (_zoom - 0.2).clamp(0.45, 2.6)),
                  ),
                  const SizedBox(width: 8),
                  _RoundButton(
                    icon: Icons.zoom_in,
                    tooltip: context.tr('Zoom in'),
                    onTap: () =>
                        setState(() => _zoom = (_zoom + 0.2).clamp(0.45, 2.6)),
                  ),
                  const SizedBox(width: 8),
                  _RoundButton(
                    icon: Icons.threesixty,
                    tooltip: context.tr('Reset view'),
                    onTap: () => setState(() {
                      _yaw = _initialYaw;
                      _pitch = _initialPitch;
                      _zoom = 1;
                    }),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.view_in_ar_outlined,
          size: 42,
          color: color.withValues(alpha: 0.4),
        ),
        const SizedBox(height: 10),
        AppText(
          'Draw a room in 2D and it appears here in 3D.',
          style: TextStyle(color: color.withValues(alpha: 0.7)),
        ),
      ],
    );
  }
}

class _ViewChip extends StatelessWidget {
  const _ViewChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.4),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: theme.colorScheme.primary),
            const SizedBox(width: 7),
            AppText(label, style: theme.textTheme.labelMedium),
            const SizedBox(width: 10),
            AppText(
              'drag to orbit · scroll to zoom',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: theme.colorScheme.surface.withValues(alpha: 0.9),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, size: 18, color: theme.colorScheme.onSurface),
          ),
        ),
      ),
    );
  }
}
