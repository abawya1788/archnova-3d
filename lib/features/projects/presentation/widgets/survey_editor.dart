import 'package:material_ui/material_ui.dart';

import '../../../../core/geometry/plot_geometry.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../domain/custom_outline.dart';
import '../../domain/survey_outline.dart';

/// Key of the survey editor's root, so tests and browser runs can find it.
const Key surveyEditorKey = ValueKey<String>('survey-editor');

/// Key of the "load the L example" action.
const Key surveyExampleKey = ValueKey<String>('survey-example');

/// Key of the "close the loop" action in the coordinate tab.
const Key surveyCloseLoopKey = ValueKey<String>('survey-close-loop');

/// The reading of the boundary, shown under both tabs.
const Key surveyReadoutKey = ValueKey<String>('survey-readout');

/// Precise survey entry: sides with a bearing and an optional deviation, or a
/// table of corner coordinates.
///
/// Both tabs walk the boundary and must return to the first peg; the closing
/// error in metres is shown live and the parent only lets the user save once it
/// is at or below [SurveyOutline.toleranceMeters] (1 cm).
class SurveyEditor extends StatefulWidget {
  const SurveyEditor({super.key, required this.onChanged});

  final ValueChanged<SurveyResult> onChanged;

  @override
  State<SurveyEditor> createState() => _SurveyEditorState();
}

/// Which table is being filled in.
enum _Tab { sides, coordinates }

class _SurveyEditorState extends State<SurveyEditor> {
  _Tab _tab = _Tab.sides;

  late final List<CompassSide> _directions;
  late final List<TextEditingController> _lengths;
  late final List<TextEditingController> _deviations;

  late final List<TextEditingController> _xs;
  late final List<TextEditingController> _ys;

  @override
  void initState() {
    super.initState();
    _directions = <CompassSide>[
      CompassSide.north,
      CompassSide.east,
      CompassSide.south,
      CompassSide.west,
    ];
    _lengths = <TextEditingController>[
      TextEditingController(text: '20'),
      TextEditingController(text: '30'),
      TextEditingController(text: '20'),
      TextEditingController(text: '30'),
    ];
    _deviations = <TextEditingController>[
      for (int i = 0; i < 4; i++) TextEditingController(),
    ];
    for (final TextEditingController controller in <TextEditingController>[
      ..._lengths,
      ..._deviations,
    ]) {
      controller.addListener(_emit);
    }

    // A 20 × 30 m traverse with the closing row already repeated.
    const List<List<String>> start = <List<String>>[
      <String>['0', '0'],
      <String>['20', '0'],
      <String>['20', '30'],
      <String>['0', '30'],
      <String>['0', '0'],
    ];
    _xs = <TextEditingController>[
      for (final List<String> row in start) TextEditingController(text: row[0]),
    ];
    _ys = <TextEditingController>[
      for (final List<String> row in start) TextEditingController(text: row[1]),
    ];
    for (final TextEditingController controller in <TextEditingController>[
      ..._xs,
      ..._ys,
    ]) {
      controller.addListener(_emit);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
  }

  @override
  void dispose() {
    for (final TextEditingController controller in <TextEditingController>[
      ..._lengths,
      ..._deviations,
      ..._xs,
      ..._ys,
    ]) {
      controller
        ..removeListener(_emit)
        ..dispose();
    }
    super.dispose();
  }

  static double? _number(String raw) {
    final String cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  List<SurveySide> get _sides => <SurveySide>[
    for (int i = 0; i < _lengths.length; i++)
      SurveySide(
        direction: _directions[i],
        lengthMeters: _number(_lengths[i].text) ?? 0,
        deviationDegrees: _number(_deviations[i].text) ?? 0,
      ),
  ];

  List<PlotPoint> get _corners => <PlotPoint>[
    for (int i = 0; i < _xs.length; i++)
      PlotPoint(
        x: _number(_xs[i].text) ?? double.nan,
        y: _number(_ys[i].text) ?? double.nan,
      ),
  ];

  SurveyResult get _result => _tab == _Tab.sides
      ? SurveyOutline.build(_sides)
      : SurveyOutline.fromCoordinates(_corners);

  void _emit() {
    if (!mounted) return;
    widget.onChanged(_result);
    setState(() {});
  }

  void _setTab(_Tab tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
    _emit();
  }

  void _loadExample() {
    setState(() {
      if (_tab == _Tab.sides) {
        final List<SurveySide> example = SurveyOutline.lShapeExample();
        for (final TextEditingController controller in <TextEditingController>[
          ..._lengths,
          ..._deviations,
        ]) {
          controller
            ..removeListener(_emit)
            ..dispose();
        }
        _directions
          ..clear()
          ..addAll(example.map((SurveySide side) => side.direction));
        _lengths
          ..clear()
          ..addAll(
            example.map(
              (SurveySide side) =>
                  TextEditingController(text: _trim(side.lengthMeters)),
            ),
          );
        _deviations
          ..clear()
          ..addAll(
            example.map(
              (SurveySide side) => TextEditingController(
                text: side.deviationDegrees == 0
                    ? ''
                    : _trim(side.deviationDegrees),
              ),
            ),
          );
        for (final TextEditingController controller in <TextEditingController>[
          ..._lengths,
          ..._deviations,
        ]) {
          controller.addListener(_emit);
        }
      } else {
        final List<PlotPoint> corners = SurveyOutline.lShapeCorners();
        for (final TextEditingController controller in <TextEditingController>[
          ..._xs,
          ..._ys,
        ]) {
          controller
            ..removeListener(_emit)
            ..dispose();
        }
        _xs
          ..clear()
          ..addAll(
            corners.map(
              (PlotPoint point) => TextEditingController(text: _trim(point.x)),
            ),
          );
        _ys
          ..clear()
          ..addAll(
            corners.map(
              (PlotPoint point) => TextEditingController(text: _trim(point.y)),
            ),
          );
        for (final TextEditingController controller in <TextEditingController>[
          ..._xs,
          ..._ys,
        ]) {
          controller.addListener(_emit);
        }
      }
    });
    _emit();
  }

  void _closeLoop() {
    if (_xs.isEmpty) return;
    final PlotPoint first = _corners.first;
    final PlotPoint last = _corners.last;
    if (first.distanceTo(last) <= SurveyOutline.toleranceMeters) return;
    setState(() {
      final TextEditingController x = TextEditingController(
        text: _xs.first.text,
      )..addListener(_emit);
      final TextEditingController y = TextEditingController(
        text: _ys.first.text,
      )..addListener(_emit);
      _xs.add(x);
      _ys.add(y);
    });
    _emit();
  }

  void _addSide() {
    if (_lengths.length >= SurveyOutline.maxSides) return;
    setState(() {
      _directions.add(CompassSide.north);
      _lengths.add(TextEditingController(text: '10')..addListener(_emit));
      _deviations.add(TextEditingController()..addListener(_emit));
    });
    _emit();
  }

  void _removeSide(int index) {
    if (_lengths.length <= 3) return;
    setState(() {
      _directions.removeAt(index);
      _lengths.removeAt(index)
        ..removeListener(_emit)
        ..dispose();
      _deviations.removeAt(index)
        ..removeListener(_emit)
        ..dispose();
    });
    _emit();
  }

  void _addCorner() {
    if (_xs.length >= SurveyOutline.maxSides + 1) return;
    setState(() {
      _xs.add(TextEditingController(text: '0')..addListener(_emit));
      _ys.add(TextEditingController(text: '0')..addListener(_emit));
    });
    _emit();
  }

  void _removeCorner(int index) {
    if (_xs.length <= 4) return;
    setState(() {
      _xs.removeAt(index)
        ..removeListener(_emit)
        ..dispose();
      _ys.removeAt(index)
        ..removeListener(_emit)
        ..dispose();
    });
    _emit();
  }

  static String _trim(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SurveyResult result = _result;
    final bool narrow = MediaQuery.sizeOf(context).width < 560;

    return Column(
      key: surveyEditorKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppText(
          'Survey the boundary the way the deed writes it. Walk the sides in '
          'order, add a deviation angle when a side leans off the compass, and '
          'watch the closing gap: it has to reach 0.00 m (1 cm tolerance) '
          'before the boundary can be saved.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
            height: 1.45,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SegmentedButton<_Tab>(
              segments: const <ButtonSegment<_Tab>>[
                ButtonSegment<_Tab>(
                  value: _Tab.sides,
                  icon: Icon(Icons.explore_outlined, size: 16),
                  label: AppText('Sides & bearings'),
                ),
                ButtonSegment<_Tab>(
                  value: _Tab.coordinates,
                  icon: Icon(Icons.grid_on, size: 16),
                  label: AppText('Coordinates'),
                ),
              ],
              selected: <_Tab>{_tab},
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              onSelectionChanged: (Set<_Tab> selection) =>
                  _setTab(selection.first),
            ),
            TextButton.icon(
              key: surveyExampleKey,
              onPressed: _loadExample,
              icon: const Icon(Icons.auto_awesome_motion, size: 16),
              label: const AppText('Load the L-shaped example'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_tab == _Tab.sides) ...<Widget>[
          for (int i = 0; i < _lengths.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SideRow(
                index: i,
                direction: _directions[i],
                length: _lengths[i],
                deviation: _deviations[i],
                narrow: narrow,
                canRemove: _lengths.length > 3,
                onDirectionChanged: (CompassSide direction) {
                  setState(() => _directions[i] = direction);
                  _emit();
                },
                onRemove: () => _removeSide(i),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _lengths.length >= SurveyOutline.maxSides
                ? null
                : _addSide,
            icon: const Icon(Icons.add, size: 16),
            label: const AppText('Add side'),
          ),
        ] else ...<Widget>[
          AppText(
            'List every corner as X (east) and Y (north), starting at the first '
            'peg, then repeat the first corner on the last row to close the '
            'loop.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < _xs.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CornerRow(
                index: i,
                isFirst: i == 0,
                isLast: i == _xs.length - 1,
                x: _xs[i],
                y: _ys[i],
                narrow: narrow,
                canRemove: _xs.length > 4,
                onRemove: () => _removeCorner(i),
              ),
            ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _xs.length >= SurveyOutline.maxSides + 1
                    ? null
                    : _addCorner,
                icon: const Icon(Icons.add, size: 16),
                label: const AppText('Add corner'),
              ),
              OutlinedButton.icon(
                key: surveyCloseLoopKey,
                onPressed: _closeLoop,
                icon: const Icon(Icons.loop, size: 16),
                label: const AppText('Close the loop'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        _Readout(result: result, narrow: narrow),
      ],
    );
  }
}

/// Live measurements: area, perimeter, corners, closure error and angles.
class _Readout extends StatelessWidget {
  const _Readout({required this.result, required this.narrow});

  final SurveyResult result;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool closed = result.isClosed && result.points.length >= 3;
    final Color accent = closed ? AppColors.accent : AppColors.amber;

    return Container(
      key: surveyReadoutKey,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 22,
            runSpacing: 12,
            children: <Widget>[
              _Metric(
                label: 'Area',
                value: result.areaSqm > 0
                    ? Formatters.area(result.areaSqm)
                    : '—',
                highlight: true,
              ),
              _Metric(
                label: 'Perimeter',
                value: result.perimeterMeters > 0
                    ? '${Formatters.grouped(result.perimeterMeters, decimals: 2)} m'
                    : '—',
              ),
              _Metric(
                // An open traverse has no saved shape yet, but the corners the
                // user has typed are still a real count.
                label: 'Corners',
                value:
                    '${result.points.isNotEmpty ? result.points.length : result.surveyedCorners.length}',
              ),
              _Metric(
                label: 'Closing gap',
                value: '${result.gapMeters.toStringAsFixed(2)} m',
                color: accent,
              ),
              _Metric(
                label: 'Closure',
                value: closed ? 'Closed' : 'Open',
                color: accent,
              ),
            ],
          ),
          if (result.angles.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            AppText(
              'Corner angles',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (int i = 0; i < result.angles.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.12,
                        ),
                      ),
                    ),
                    child: AppText(
                      '${i + 1} · ${result.angleLabels[i]}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            AppText(
              'Angles add up to '
              '${result.anglesTotal.toStringAsFixed(1)}° · '
              '(n−2)×180° = ${result.expectedAnglesTotal.toStringAsFixed(1)}°',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
          if (result.error != null) ...<Widget>[
            const SizedBox(height: 12),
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
                    result.localisedError(context.tr) ?? result.error!,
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
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.highlight = false,
    this.color,
  });

  final String label;
  final String value;
  final bool highlight;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppText(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 2),
        AppText(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: color ?? (highlight ? AppColors.primary : null),
          ),
        ),
      ],
    );
  }
}

class _SideRow extends StatelessWidget {
  const _SideRow({
    required this.index,
    required this.direction,
    required this.length,
    required this.deviation,
    required this.narrow,
    required this.canRemove,
    required this.onDirectionChanged,
    required this.onRemove,
  });

  final int index;
  final CompassSide direction;
  final TextEditingController length;
  final TextEditingController deviation;
  final bool narrow;
  final bool canRemove;
  final ValueChanged<CompassSide> onDirectionChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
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

    return Row(
      children: <Widget>[
        _IndexBadge(index: index),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              directions,
              SizedBox(
                width: narrow ? 116 : 136,
                child: TextField(
                  controller: length,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: context.tr('Length'),
                    suffixText: context.tr('m'),
                  ),
                ),
              ),
              SizedBox(
                width: narrow ? 116 : 136,
                child: TextField(
                  controller: deviation,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: context.tr('Deviation'),
                    hintText: '0',
                    suffixText: '°',
                  ),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: canRemove ? onRemove : null,
          tooltip: context.tr('Remove side'),
          icon: const Icon(Icons.remove_circle_outline, size: 20),
        ),
      ],
    );
  }
}

class _CornerRow extends StatelessWidget {
  const _CornerRow({
    required this.index,
    required this.isFirst,
    required this.isLast,
    required this.x,
    required this.y,
    required this.narrow,
    required this.canRemove,
    required this.onRemove,
  });

  final int index;
  final bool isFirst;
  final bool isLast;
  final TextEditingController x;
  final TextEditingController y;
  final bool narrow;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Row(
      children: <Widget>[
        _IndexBadge(index: index),
        const SizedBox(width: 10),
        SizedBox(
          width: narrow ? 104 : 124,
          child: TextField(
            controller: x,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: InputDecoration(
              isDense: true,
              labelText: context.tr('X (east)'),
              suffixText: context.tr('m'),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: narrow ? 104 : 124,
          child: TextField(
            controller: y,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: InputDecoration(
              isDense: true,
              labelText: context.tr('Y (north)'),
              suffixText: context.tr('m'),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AppText(
            isFirst
                ? 'first peg'
                : isLast
                ? 'closing row'
                : '',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ),
        IconButton(
          onPressed: canRemove ? onRemove : null,
          tooltip: context.tr('Remove corner'),
          icon: const Icon(Icons.remove_circle_outline, size: 20),
        ),
      ],
    );
  }
}

class _IndexBadge extends StatelessWidget {
  const _IndexBadge({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: AppText(
        '${index + 1}',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
      ),
    );
  }
}
