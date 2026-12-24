import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/gradient_button.dart';
import '../../../../shared/widgets/page_container.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../shell/presentation/widgets/session_actions.dart';
import '../../domain/entities/project.dart';
import '../providers/project_providers.dart';

/// Step 1 of the product vision: define the land boundary and see the area.
///
/// Map drawing and the 2D/3D editor arrive in the next sprints; this screen
/// already writes to the mock project repository.
class NewProjectPage extends ConsumerStatefulWidget {
  const NewProjectPage({super.key});

  @override
  ConsumerState<NewProjectPage> createState() => _NewProjectPageState();
}

class _NewProjectPageState extends ConsumerState<NewProjectPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _widthController =
      TextEditingController(text: '20');
  final TextEditingController _lengthController =
      TextEditingController(text: '30');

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

  Future<void> _createProject() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _isSubmitting = true);

    final Project? project =
        await ref.read(projectsControllerProvider.notifier).createProject(
              name: _nameController.text.trim(),
              location: _locationController.text.trim(),
              plotWidthMeters: _width,
              plotLengthMeters: _length,
            );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (project == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not create the project.')),
      );
      return;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '“${project.name}” created · '
          '${Formatters.area(project.areaSquareMeters)} of land',
        ),
      ),
    );

    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.projects);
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

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _cancel),
        title: const Text('New project'),
        actions: const [
          SessionActions(),
          SizedBox(width: 20),
        ],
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
                children: [
                  Text('Define your land', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Text(
                    'Start with the plot boundary. ArchNova calculates the area '
                    'and keeps every later room inside it.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _StepCard(
                    step: '01',
                    title: 'Project details',
                    subtitle: 'Name it so you can find it later.',
                    child: Column(
                      children: [
                        AppTextField(
                          label: 'Project name',
                          hint: 'Cascade Courtyard House',
                          controller: _nameController,
                          prefixIcon: Icons.drive_file_rename_outline,
                          textInputAction: TextInputAction.next,
                          validator: (value) =>
                              Validators.requiredText(value, label: 'Name'),
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          label: 'Location (optional)',
                          hint: 'Boulder, CO',
                          controller: _locationController,
                          prefixIcon: Icons.place_outlined,
                          textInputAction: TextInputAction.next,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StepCard(
                    step: '02',
                    title: 'Plot boundaries',
                    subtitle: 'Rectangular plots at first — polygon drawing and '
                        'map import come next.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool stacked = constraints.maxWidth < 420;
                            final Widget widthField = AppTextField(
                              label: 'Width',
                              controller: _widthController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              prefixIcon: Icons.swap_horiz,
                              textInputAction: TextInputAction.next,
                              suffix: const _UnitSuffix('m'),
                              validator: (value) => Validators.positiveNumber(
                                value,
                                label: 'Width',
                              ),
                            );
                            final Widget lengthField = AppTextField(
                              label: 'Length',
                              controller: _lengthController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              prefixIcon: Icons.swap_vert,
                              suffix: const _UnitSuffix('m'),
                              validator: (value) => Validators.positiveNumber(
                                value,
                                label: 'Length',
                              ),
                            );

                            if (stacked) {
                              return Column(
                                children: [
                                  widthField,
                                  const SizedBox(height: 16),
                                  lengthField,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: widthField),
                                const SizedBox(width: 16),
                                Expanded(child: lengthField),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                        _AreaPreview(width: _width, length: _length),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _StepCard(
                    step: '03',
                    title: 'Draw on map',
                    subtitle: 'Trace your boundary over satellite imagery.',
                    badge: const StatusPill(
                      label: 'Sprint 2',
                      color: AppColors.amber,
                      icon: Icons.lock_clock,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.map_outlined,
                          size: 20,
                          color:
                              theme.colorScheme.onSurface.withValues(alpha: 0.45),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Map drawing, snap-to-boundary and polygon area '
                            'calculation are queued for the next sprint.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final Widget create = GradientButton(
                        label: 'Create project',
                        icon: Icons.auto_awesome,
                        isLoading: _isSubmitting,
                        onPressed: _isSubmitting ? null : _createProject,
                      );
                      final Widget cancel = SizedBox(
                        height: 54,
                        child: OutlinedButton(
                          onPressed: _isSubmitting ? null : _cancel,
                          child: const Text('Cancel'),
                        ),
                      );

                      if (constraints.maxWidth < 460) {
                        return Column(
                          children: [
                            create,
                            const SizedBox(height: 12),
                            cancel,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(flex: 2, child: create),
                          const SizedBox(width: 12),
                          Expanded(child: cancel),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      'Saved to the in-memory mock repository',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.4),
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
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  step,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              ?badge,
            ],
          ),
          const SizedBox(height: 6),
          Text(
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
        child: Text(
          unit,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.45),
              ),
        ),
      ),
    );
  }
}

class _AreaPreview extends StatelessWidget {
  const _AreaPreview({required this.width, required this.length});

  final double width;
  final double length;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool hasDimensions = width > 0 && length > 0;
    final double area = width * length;
    final double perimeter = 2 * (width + length);
    final bool stacked = MediaQuery.sizeOf(context).width < 460;

    final Widget summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Land area',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hasDimensions ? Formatters.area(area) : '—',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hasDimensions
              ? '${Formatters.grouped(area, decimals: area % 1 == 0 ? 0 : 1)} m² · '
                  'fence ${Formatters.grouped(perimeter, decimals: 0)} m'
              : 'Enter width and length to calculate',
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
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                summary,
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _PlotDiagram(width: width, length: length),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: summary),
                const SizedBox(width: 16),
                _PlotDiagram(width: width, length: length),
              ],
            ),
    );
  }
}

class _PlotDiagram extends StatelessWidget {
  const _PlotDiagram({required this.width, required this.length});

  final double width;
  final double length;

  @override
  Widget build(BuildContext context) {
    if (width <= 0 || length <= 0) {
      return const SizedBox.shrink();
    }

    const double maxWidth = 150;
    const double maxHeight = 104;
    final double ratio = width / length;

    double diagramWidth = maxWidth;
    double diagramHeight = maxWidth / ratio;
    if (diagramHeight > maxHeight) {
      diagramHeight = maxHeight;
      diagramWidth = maxHeight * ratio;
    }

    return Container(
      width: diagramWidth,
      height: diagramHeight,
      decoration: BoxDecoration(
        gradient: AppColors.ctaGradient,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(
        child: Text(
          '${width.toStringAsFixed(0)} × ${length.toStringAsFixed(0)}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}
