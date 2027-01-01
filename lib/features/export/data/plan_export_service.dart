import 'dart:convert';
import 'dart:typed_data';

import 'package:printing/printing.dart';

import '../../design/domain/entities/floor_plan.dart';
import '../../projects/domain/entities/land_plot.dart';
import '../domain/plan_dxf_writer.dart';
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

  /// The same plan as an AutoCAD R12 DXF, for CAD and quantity take-off.
  Future<void> exportDxf({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
  });
}

/// Filesystem-safe download name: letters and digits of any script survive, so
/// an Arabic project keeps its name in the file.
String planFileName(String projectName, {required String extension}) {
  final String cleaned = projectName
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final String base = cleaned.isEmpty ? 'archnova-plan' : 'archnova-$cleaned';
  return '$base.$extension';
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
      filename: planFileName(projectName, extension: 'pdf'),
    );
  }

  @override
  Future<void> exportDxf({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
  }) async {
    final String drawing = PlanDxfWriter.build(
      projectName: projectName,
      land: land,
      plan: plan,
    );

    // `printing` is the only plugin the app already ships that can put bytes on
    // the platform's save/share path: on the web it triggers a blob download
    // under the given filename, on mobile a share sheet. The blob's declared
    // MIME type is PDF-ish, but the extension is what a CAD app looks at.
    await Printing.sharePdf(
      bytes: Uint8List.fromList(utf8.encode(drawing)),
      filename: planFileName(projectName, extension: 'dxf'),
    );
  }
}
