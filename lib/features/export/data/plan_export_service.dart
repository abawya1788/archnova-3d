import 'dart:typed_data';

import 'package:printing/printing.dart';

import '../../design/domain/entities/floor_plan.dart';
import '../../projects/domain/entities/land_plot.dart';
import '../domain/plan_pdf_builder.dart';

/// Hands a rendered plan to the platform: a download on the web, a share sheet
/// on mobile, a save dialog on desktop.
///
/// Kept behind an interface so the editor can be widget-tested without the
/// printing plugin (which needs real platform channels).
abstract interface class PlanExportService {
  Future<void> exportPdf({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
    String? ownerName,
  });
}

class PrintingPlanExportService implements PlanExportService {
  const PrintingPlanExportService();

  @override
  Future<void> exportPdf({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
    String? ownerName,
  }) async {
    final Uint8List bytes = await PlanPdfBuilder.build(
      projectName: projectName,
      land: land,
      plan: plan,
      ownerName: ownerName,
    );

    await Printing.sharePdf(
      bytes: bytes,
      filename: '${_slug(projectName)}.pdf',
    );
  }

  /// Filesystem-safe name for the download.
  static String _slug(String value) {
    final String cleaned = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return cleaned.isEmpty ? 'archnova-plan' : 'archnova-$cleaned';
  }
}
