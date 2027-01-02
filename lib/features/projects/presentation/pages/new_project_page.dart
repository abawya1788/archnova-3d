import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/geometry/plot_geometry.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/gradient_button.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../auth/domain/failures/auth_failure.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../domain/entities/land_plot.dart';
import '../../domain/entities/project.dart';
import '../../domain/failures/project_failure.dart';
import '../providers/project_providers.dart';
import '../../domain/custom_outline.dart';
import '../../domain/survey_outline.dart';
import '../widgets/plot_polygon_editor.dart';
import '../widgets/plot_sides_editor.dart';
import '../widgets/survey_editor.dart';
import '../widgets/plot_shape_preview.dart';
import '../../../../shared/widgets/app_text.dart';

/// How the user wants to describe the boundary.
enum LandInputMode { dimensions, sides, survey, polygon }

/// Creates a project. The land boundary is mandatory: the "create" action stays
/// disabled until a valid plot exists, and the backend rejects land-less rows.
class NewProjectPage extends ConsumerStatefulWidget {
  const NewProjectPage({super.key});

  @override
  ConsumerState<NewProjectPage> createState() => _NewProjectPageState();
}

class _NewProjectPageState extends ConsumerState<NewProjectPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _widthController = TextEditingController(
    text: '20',
  );
  final TextEditingController _lengthController = TextEditingController(
    text: '30',
  );

  LandInputMode _mode = LandInputMode.dimensions;
  LandPlot _polygonLand = LandPlot.polygon(const <PlotPoint>[]);
  OutlineResult _outline = OutlineResult.empty;
  SurveyResult _survey = SurveyResult.empty;
  String? _errorMessage;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _widthController.addListener(_onDimensionsChanged);
    _lengthController.addListener(_onDimensionsChanged);
  }

  void _onDimensionsChanged() => setState(() {});

  @override
  void dispose() {
    _widthController
      ..removeListener(_onDimensionsChanged)
      ..dispose();
    _lengthController
      ..removeListener(_onDimensionsChanged)
      ..dispose();
    _nameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  double get _width =>
      double.tryParse(_widthController.text.trim().replaceAll(',', '.')) ?? 0;

  double get _length =>
      double.tryParse(_lengthController.text.trim().replaceAll(',', '.')) ?? 0;

  /// Boundary currently described by the form, or `null` while it is invalid.
  LandPlot? get _land {
    switch (_mode) {
      case LandInputMode.dimensions:
        if (_width <= 0 || _length <= 0) return null;
        return LandPlot.rectangle(widthMeters: _width, lengthMeters: _length);
      case LandInputMode.sides:
        if (!_outline.isValid) return null;
        return LandPlot.polygon(_outline.points);
      case LandInputMode.survey:
        if (!_survey.isValid) return null;
        return LandPlot.polygon(_survey.points);
      case LandInputMode.polygon:
        return _polygonLand.isValid ? _polygonLand : null;
    }
  }

  bool get _canSubmit => _land != null && !_isSubmitting;

  String _landHint(BuildContext context) {
    switch (_mode) {
      case LandInputMode.dimensions:
        return 'Enter a width and a length greater than zero.';
      case LandInputMode.sides:
        if (_outline.error != null) {
          return _outline.error!.replaceAll(
            '{0}',
            _outline.gapMeters.toStringAsFixed(2),
          );
        }
        return 'The boundary is ready to save.';
      case LandInputMode.survey:
        final String? error = _survey.localisedError(context.tr);
        if (error != null) return error;
        return 'Closed with a 0.00 m gap — the boundary is ready to save.';
      case LandInputMode.polygon:
        final int corners = _polygonLand.points.length;
        return corners < 3
            ? context
                  .tr('Add at least 3 corners — {0} so far.')
                  .replaceAll('{0}', '$corners')
            : 'The boundary is ready to save.';
    }
  }

  Future<void> _createProject() async {
    FocusScope.of(context).unfocus();
    final LandPlot? land = _land;
    if (land == null) {
      setState(() => _errorMessage = 'Define the land boundary first.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final Project project = await ref
          .read(projectsControllerProvider.notifier)
          .createProject(
            name: _nameController.text.trim(),
            location: _locationController.text.trim(),
            land: land,
          );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      messenger.showSnackBar(
        SnackBar(
          content: AppText(
            '“${project.name}” saved · '
            '${Formatters.area(project.land.areaSqm)} of land',
          ),
        ),
      );
      context.go(RoutePaths.projectDetail(project.id));
    } on ProjectFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = failure.message;
      });
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = failure.message;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Could not save the project. Please try again.';
      });
    }
  }

  void _cancel() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.projects);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final LandPlot? land = _land;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _cancel),
        title: const AppText('New project'),
        actions: const <Widget>[SessionActions(), SizedBox(width: 20)],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: PageContainer(
            maxWidth: 940,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppText(
                    'Define your land',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  AppText(
                    'Every ArchNova project starts with a boundary. Save it once '
                    'and the room designer, layout and 3D preview unlock.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.62,
                      ),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _StepCard(
                    step: '01',
                    title: 'Project details',
                    subtitle: 'Name it so you can find it later.',
                    child: Column(
                      children: <Widget>[
                        AppTextField(
                          label: 'Project name',
                          hint: 'Cascade Courtyard House',
                          controller: _nameController,
                          prefixIcon: Icons.drive_file_rename_outline,
                          textInputAction: TextInputAction.next,
                          validator: (String? value) =>
                              Validators.requiredText(value, label: 'Name'),
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          label: 'Location (optional)',
                          hint: 'Boulder, CO',
                          controller: _locationController,
                          prefixIcon: Icons.place_outlined,
                          textInputAction: TextInputAction.done,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StepCard(
                    step: '02',
                    title: 'Land boundary',
                    subtitle:
                        'Required — exact dimensions, a survey with bearings '
                        'and angles, or a boundary traced corner by corner.',
                    badge: land == null
                        ? const StatusPill(
                            label: 'Required',
                            color: AppColors.amber,
                            icon: Icons.priority_high,
                          )
                        : const StatusPill(
                            label: 'Ready',
                            color: AppColors.accent,
                            icon: Icons.check_circle_outline,
                          ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _LandModeSelector(
                          mode: _mode,
                          onChanged: (LandInputMode mode) => setState(() {
                            _mode = mode;
                            _errorMessage = null;
                          }),
                        ),
                        const SizedBox(height: 18),
                        switch (_mode) {
                          LandInputMode.dimensions => _DimensionsEditor(
                            widthController: _widthController,
                            lengthController: _lengthController,
                          ),
                          LandInputMode.sides => PlotSidesEditor(
                            onChanged: (OutlineResult outline) =>
                                setState(() => _outline = outline),
                          ),
                          LandInputMode.survey => SurveyEditor(
                            onChanged: (SurveyResult survey) =>
                                setState(() => _survey = survey),
                          ),
                          LandInputMode.polygon => PlotPolygonEditor(
                            onChanged: (LandPlot plot) =>
                                setState(() => _polygonLand = plot),
                          ),
                        },
                        const SizedBox(height: 16),
                        if (land != null) ...<Widget>[
                          _LandSummary(land: land),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: <Widget>[
                            Icon(
                              land == null
                                  ? Icons.info_outline
                                  : Icons.verified_outlined,
                              size: 15,
                              color: land == null
                                  ? theme.colorScheme.onSurface.withValues(
                                      alpha: 0.5,
                                    )
                                  : AppColors.accent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: AppText(
                                _landHint(context),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StepCard(
                    step: '03',
                    title: 'Rooms, layout & 3D',
                    subtitle: 'Unlocks as soon as the boundary is saved.',
                    badge: land == null
                        ? const StatusPill(
                            label: 'Locked',
                            color: AppColors.amber,
                            icon: Icons.lock_outline,
                          )
                        : const StatusPill(
                            label: 'Unlocked',
                            color: AppColors.accent,
                            icon: Icons.lock_open,
                          ),
                    child: AppText(
                      land == null
                          ? 'Define the land first. Room design stays locked so '
                                'no wall can be placed outside a real boundary.'
                          : 'Land saved with the project. The designer opens '
                                'right away: rooms, walls, doors, windows, outdoor '
                                'areas and a 3D view.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                        height: 1.45,
                      ),
                    ),
                  ),
                  if (_errorMessage != null) ...<Widget>[
                    const SizedBox(height: 16),
                    _ErrorBanner(message: _errorMessage!),
                  ],
                  const SizedBox(height: 26),
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final Widget create = GradientButton(
                            label: 'Save land & create project',
                            icon: Icons.auto_awesome,
                            isLoading: _isSubmitting,
                            onPressed: _canSubmit ? _createProject : null,
                          );
                          final Widget cancel = SizedBox(
                            height: 54,
                            child: OutlinedButton(
                              onPressed: _isSubmitting ? null : _cancel,
                              child: const AppText('Cancel'),
                            ),
                          );

                          if (constraints.maxWidth < 460) {
                            return Column(
                              children: <Widget>[
                                create,
                                const SizedBox(height: 12),
                                cancel,
                              ],
                            );
                          }
                          return Row(
                            children: <Widget>[
                              Expanded(flex: 2, child: create),
                              const SizedBox(width: 12),
                              Expanded(child: cancel),
                            ],
                          );
                        },
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: AppText(
                      AppConfig.useMockData
                          ? 'Mock repository — run with '
                                '--dart-define-from-file=.env to use Supabase'
                          : 'Saved to Supabase with row-level security',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LandModeSelector extends StatelessWidget {
  const _LandModeSelector({required this.mode, required this.onChanged});

  final LandInputMode mode;
  final ValueChanged<LandInputMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        ChoiceChip(
          avatar: const Icon(Icons.straighten, size: 16),
          label: const AppText('Dimensions'),
          selected: mode == LandInputMode.dimensions,
          onSelected: (_) => onChanged(LandInputMode.dimensions),
        ),
        ChoiceChip(
          avatar: const Icon(Icons.straighten_outlined, size: 16),
          label: const AppText('Custom sides'),
          selected: mode == LandInputMode.sides,
          onSelected: (_) => onChanged(LandInputMode.sides),
        ),
        ChoiceChip(
          avatar: const Icon(Icons.architecture, size: 16),
          label: const AppText('Precise survey'),
          selected: mode == LandInputMode.survey,
          onSelected: (_) => onChanged(LandInputMode.survey),
        ),
        ChoiceChip(
          avatar: const Icon(Icons.polyline_outlined, size: 16),
          label: const AppText('Draw polygon'),
          selected: mode == LandInputMode.polygon,
          onSelected: (_) => onChanged(LandInputMode.polygon),
        ),
      ],
    );
  }
}

class _DimensionsEditor extends StatelessWidget {
  const _DimensionsEditor({
    required this.widthController,
    required this.lengthController,
  });

  final TextEditingController widthController;
  final TextEditingController lengthController;

  @override
  Widget build(BuildContext context) {
    final Widget widthField = AppTextField(
      label: 'Width',
      controller: widthController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      prefixIcon: Icons.swap_horiz,
      textInputAction: TextInputAction.next,
      suffix: const _UnitSuffix('m'),
      validator: (String? value) =>
          Validators.positiveNumber(value, label: 'Width'),
    );
    final Widget lengthField = AppTextField(
      label: 'Length',
      controller: lengthController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      prefixIcon: Icons.swap_vert,
      suffix: const _UnitSuffix('m'),
      validator: (String? value) =>
          Validators.positiveNumber(value, label: 'Length'),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 420) {
          return Column(
            children: <Widget>[
              widthField,
              const SizedBox(height: 16),
              lengthField,
            ],
          );
        }
        return Row(
          children: <Widget>[
            Expanded(child: widthField),
            const SizedBox(width: 16),
            Expanded(child: lengthField),
          ],
        );
      },
    );
  }
}

class _LandSummary extends StatelessWidget {
  const _LandSummary({required this.land});

  final LandPlot land;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool narrow = MediaQuery.sizeOf(context).width < 560;

    final Widget metrics = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppText(
          land.shapeLabel,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 6),
        AppText(
          Formatters.area(land.areaSqm),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 4),
        AppText(
          '${land.dimensionsLabel} · perimeter '
          '${Formatters.grouped(land.perimeterMeters, decimals: 0)} m',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.58),
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
      ),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                metrics,
                const SizedBox(height: 14),
                PlotShapePreview(land: land, height: 150),
              ],
            )
          : Row(
              children: <Widget>[
                Expanded(child: metrics),
                const SizedBox(width: 16),
                SizedBox(
                  width: 190,
                  child: PlotShapePreview(land: land, height: 130),
                ),
              ],
            ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: AppText(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.child,
    this.badge,
  });

  final String step;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppCard(
      hasShadow: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: AppText(
                  step,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppText(title, style: theme.textTheme.titleMedium),
              ),
              ?badge,
            ],
          ),
          const SizedBox(height: 6),
          AppText(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _UnitSuffix extends StatelessWidget {
  const _UnitSuffix(this.unit);

  final String unit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Center(
        widthFactor: 1,
        child: AppText(
          unit,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}
