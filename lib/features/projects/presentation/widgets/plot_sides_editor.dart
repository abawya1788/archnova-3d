import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../domain/custom_outline.dart';

/// Editor for a boundary entered side by side, the way a deed describes it:
/// a direction (north/east/south/west) and a length for every side.
///
/// Any number of sides is allowed, so L-shaped and stepped plots work: the
/// sides are walked from the first corner and must come back to it. The parent
/// receives the resulting [OutlineResult] and shows the measured area.
class PlotSidesEditor extends StatefulWidget {
  const PlotSidesEditor({super.key, required this.onChanged});

  final ValueChanged<OutlineResult> onChanged;

  @override
  State<PlotSidesEditor> createState() => _PlotSidesEditorState();
}

class _PlotSidesEditorState extends State<PlotSidesEditor> {
  static const int _maxSides = 8;

  late List<CompassSide> _directions;
  late List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _directions = CustomOutline.rectangleSides()
        .map((OutlineSide side) => side.direction)
        .toList();
    _controllers = CustomOutline.rectangleSides()
        .map(
          (OutlineSide side) =>
              TextEditingController(text: _trailing(side.lengthMeters)),
        )
        .toList();
    for (final TextEditingController controller in _controllers) {
      controller.addListener(_emit);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
  }

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers) {
      controller
        ..removeListener(_emit)
        ..dispose();
    }
    super.dispose();
  }

  static String _trailing(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

  List<OutlineSide> get _sides => <OutlineSide>[
    for (int i = 0; i < _controllers.length; i++)
      OutlineSide(
        direction: _directions[i],
        lengthMeters:
            double.tryParse(_controllers[i].text.trim().replaceAll(',', '.')) ??
            0,
      ),
  ];

  void _emit() {
    if (!mounted) return;
    widget.onChanged(CustomOutline.build(_sides));
    setState(() {});
  }

  void _setDirection(int index, CompassSide direction) {
    setState(() => _directions[index] = direction);
    _emit();
  }

  void _addSide() {
    if (_controllers.length >= _maxSides) return;
    setState(() {
      _directions.add(CompassSide.north);
      final TextEditingController controller = TextEditingController(
        text: '10',
      );
      controller.addListener(_emit);
      _controllers.add(controller);
    });
    _emit();
  }

  void _removeSide(int index) {
    if (_controllers.length <= 3) return;
    setState(() {
      _directions.removeAt(index);
      _controllers.removeAt(index)
        ..removeListener(_emit)
        ..dispose();
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final OutlineResult result = CustomOutline.build(_sides);
    final bool narrow = MediaQuery.sizeOf(context).width < 520;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppText(
          'Enter the length of each side and the direction it runs, starting '
          'from the north-west corner. The outline must come back to where it '
          'started.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        for (int i = 0; i < _controllers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SideRow(
              index: i,
              direction: _directions[i],
              controller: _controllers[i],
              narrow: narrow,
              canRemove: _controllers.length > 3,
              onDirectionChanged: (CompassSide direction) =>
                  _setDirection(i, direction),
              onRemove: () => _removeSide(i),
            ),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            OutlinedButton.icon(
              onPressed: _controllers.length >= _maxSides ? null : _addSide,
              icon: const Icon(Icons.add, size: 16),
              label: const AppText('Add side'),
            ),
            if (result.gapMeters > 0) _GapPill(gapMeters: result.gapMeters),
          ],
        ),
        if (result.error != null) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                Icons.error_outline,
                size: 16,
                color: theme.colorScheme.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppText(
                  _message(result),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Gap text is the template with its captured distance filled in.
  String _message(OutlineResult result) {
    final String error = result.error!;
    if (!error.contains('{0}')) return error;
    return error.replaceAll('{0}', result.gapMeters.toStringAsFixed(2));
  }
}

class _SideRow extends StatelessWidget {
  const _SideRow({
    required this.index,
    required this.direction,
    required this.controller,
    required this.narrow,
    required this.canRemove,
    required this.onDirectionChanged,
    required this.onRemove,
  });

  final int index;
  final CompassSide direction;
  final TextEditingController controller;
  final bool narrow;
  final bool canRemove;
  final ValueChanged<CompassSide> onDirectionChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final Widget number = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: AppText(
        '${index + 1}',
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final Widget directions = SegmentedButton<CompassSide>(
      segments: <ButtonSegment<CompassSide>>[
        for (final CompassSide side in CompassSide.values)
          ButtonSegment<CompassSide>(
            value: side,
            label: AppText(
              AppLocalizations.of(context).language.isArabic
                  ? side.arabicShortLabel
                  : side.shortLabel,
            ),
            tooltip: context.tr(side.label),
          ),
      ],
      selected: <CompassSide>{direction},
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      onSelectionChanged: (Set<CompassSide> selection) =>
          onDirectionChanged(selection.first),
    );

    final Widget length = SizedBox(
      width: narrow ? 118 : 140,
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          isDense: true,
          labelText: context.tr('Length'),
          suffixText: context.tr('m'),
        ),
      ),
    );

    final Widget remove = IconButton(
      onPressed: canRemove ? onRemove : null,
      tooltip: context.tr('Remove side'),
      icon: const Icon(Icons.remove_circle_outline, size: 20),
    );

    return Row(
      children: <Widget>[
        number,
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[directions, length],
          ),
        ),
        remove,
      ],
    );
  }
}

class _GapPill extends StatelessWidget {
  const _GapPill({required this.gapMeters});

  final double gapMeters;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: AppText(
        'Gap ${Formatters.grouped(gapMeters, decimals: 2)} m',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.amber, fontWeight: FontWeight.w600),
      ),
    );
  }
}
