import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../export/data/dxf_import_service.dart';
import '../../../projects/domain/entities/land_plot.dart';
import '../../domain/building_rules.dart';
import '../../domain/entities/floor_plan.dart';
import '../../../export/domain/plan_dxf_reader.dart';
import '../../../../shared/widgets/app_text.dart';
import '../../../../core/localization/app_localizations.dart';

/// Sheet that reads a `.dxf` drawing and turns it into the draft plan.
///
/// Three ways in: pick a file, paste the text, or load the bundled sample. The
/// drawing is analysed before anything is applied, so the user sees the room
/// count and every rule break first.
class DxfImportSheet extends StatefulWidget {
  const DxfImportSheet({
    super.key,
    required this.land,
    required this.onApply,
    this.importer = const DxfImportService(),
  });

  final LandPlot land;
  final ValueChanged<FloorPlan> onApply;
  final DxfImportService importer;

  /// Path of the sample drawing used by the "load the example" button.
  static const String sampleAsset = 'docs/samples/villa-rosa.dxf';

  @override
  State<DxfImportSheet> createState() => _DxfImportSheetState();
}

class _DxfImportSheetState extends State<DxfImportSheet> {
  final TextEditingController _text = TextEditingController();
  DxfImportOutcome? _outcome;
  String? _error;
  String? _sourceName;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        dialogTitle: 'Choose a DXF drawing',
        type: FileType.custom,
        allowedExtensions: <String>['dxf'],
      );
      if (file == null) return;
      final String text = await file.xFile.readAsString();
      _analyse(text, sourceName: file.name);
    } on Object catch (error) {
      if (mounted) setState(() => _error = _describe(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadSample() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final String source = await rootBundle.loadString(
        DxfImportSheet.sampleAsset,
      );
      _analyse(source, sourceName: 'villa-rosa.dxf');
    } on Object catch (error) {
      if (mounted) setState(() => _error = _describe(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _analyse(String source, {required String sourceName}) {
    try {
      final DxfImportOutcome outcome = widget.importer.importInto(
        dxf: source,
        land: widget.land,
      );
      if (mounted) {
        setState(() {
          _outcome = outcome;
          _error = outcome.isEmpty
              ? 'No rooms were found in $sourceName. Check that the drawing '
                    'uses the ROOMS layer.'
              : null;
          _sourceName = sourceName;
        });
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _outcome = null;
          _error = _describe(error);
        });
      }
    }
  }

  static String _describe(Object error) => error is DxfFormatException
      ? error.message
      : 'Could not read that drawing ($error)';

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DxfImportOutcome? outcome = _outcome;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.upload_file_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppText(
                      'Import a DXF drawing',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('Close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              AppText(
                'Rooms, walls, doors, windows and outdoor areas are read back '
                'into the draft. Nothing is saved until you press Save plan.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  FilledButton.icon(
                    key: const ValueKey<String>('dxf-pick-file'),
                    onPressed: _busy ? null : _pickFile,
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: const AppText('Choose .dxf file'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('dxf-load-sample'),
                    onPressed: _busy ? null : _loadSample,
                    icon: const Icon(Icons.auto_stories_outlined, size: 18),
                    label: const AppText('Load the sample plan'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey<String>('dxf-paste'),
                controller: _text,
                minLines: 3,
                maxLines: 6,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  labelText: '…or paste DXF text',
                  hintText: '0\nSECTION\n2\nENTITIES …',
                  border: const OutlineInputBorder(),
                  helperText:
                      'Handy on desktop and web when the file is '
                      'already open in a text editor.',
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _text.text.trim().isEmpty
                      ? null
                      : () => _analyse(
                          _text.text,
                          sourceName: 'the pasted drawing',
                        ),
                  icon: const Icon(Icons.search, size: 18),
                  label: const AppText('Analyse'),
                ),
              ),
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                _Banner(
                  icon: Icons.error_outline,
                  colour: AppColors.danger,
                  title: 'Nothing imported yet',
                  message: _error!,
                ),
              ],
              if (outcome != null) ...<Widget>[
                const SizedBox(height: 16),
                _Summary(outcome: outcome, sourceName: _sourceName),
                if (outcome.violations.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  AppText('Rule checks', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  for (final RuleViolation violation in outcome.violations.take(
                    8,
                  ))
                    _ViolationRow(violation: violation),
                  if (outcome.violations.length > 8)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: AppText(
                        '+${outcome.violations.length - 8} more in the rules '
                        'panel after importing.',
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                ],
                for (final String note in outcome.notes) ...<Widget>[
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.info_outline,
                        size: 14,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.55,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AppText(
                          note,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const AppText('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    key: const ValueKey<String>('dxf-apply'),
                    onPressed: outcome == null || !outcome.canApply
                        ? null
                        : () {
                            widget.onApply(outcome.plan);
                            Navigator.of(context).pop(true);
                          },
                    icon: const Icon(Icons.check, size: 18),
                    label: AppText(
                      outcome == null
                          ? 'Import'
                          : 'Import ${outcome.roomCount} rooms',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.outcome, required this.sourceName});

  final DxfImportOutcome outcome;
  final String? sourceName;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<(String, String)> facts = <(String, String)>[
      ('Rooms', '${outcome.roomCount}'),
      ('Outdoor areas', '${outcome.zoneCount}'),
      ('Doors', '${outcome.doorCount}'),
      ('Windows', '${outcome.windowCount}'),
      ('Built area', Formatters.area(outcome.plan.builtArea)),
    ];

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.rule_folder_outlined,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppText(
                  sourceName == null ? 'Drawing analysed' : sourceName!,
                  style: theme.textTheme.titleSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (outcome.errors.isEmpty)
                AppText(
                  'No blocking errors',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.accent,
                  ),
                )
              else
                AppText(
                  '${outcome.errors.length} blocking',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.danger,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 10,
            children: <Widget>[
              for (final (String label, String value) in facts)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppText(
                      label.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.6,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.5,
                        ),
                      ),
                    ),
                    AppText(
                      value,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ViolationRow extends StatelessWidget {
  const _ViolationRow({required this.violation});

  final RuleViolation violation;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color colour = violation.isError ? AppColors.danger : AppColors.amber;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            violation.isError
                ? Icons.cancel_outlined
                : Icons.warning_amber_rounded,
            size: 14,
            color: colour,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: AppText(
              violation.message,
              style: theme.textTheme.labelSmall?.copyWith(color: colour),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.colour,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color colour;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: colour),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppText(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colour,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                AppText(
                  message,
                  style: theme.textTheme.labelSmall?.copyWith(color: colour),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
