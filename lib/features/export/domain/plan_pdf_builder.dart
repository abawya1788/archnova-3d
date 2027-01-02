import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/geometry/plot_geometry.dart';
import '../../design/domain/building_rules.dart';
import '../../design/domain/entities/floor_plan.dart';
import '../../design/domain/entities/room.dart';
import '../../design/domain/entities/site_zone.dart';
import '../../projects/domain/entities/land_plot.dart';
import 'plan_typography.dart';

/// Renders a saved plan to a printable PDF.
///
/// Vector output, not a screenshot: the land boundary, walls, doors and windows
/// are geometry, so the sheet stays sharp at any zoom and the area table stays
/// selectable text.
///
/// The sheet is deliberately a *drawing*, not a construction set: the scale is
/// fitted to the page and the footer says so.
class PlanPdfBuilder {
  const PlanPdfBuilder._();

  static final PdfPageFormat pageFormat = PdfPageFormat.a4.landscape;

  /// Used when a name has no characters the PDF core font can draw.
  static const String fallbackTitle = 'Floor plan';

  static Future<Uint8List> build({
    required String projectName,
    required LandPlot land,
    required FloorPlan plan,
    String? ownerName,
    DateTime? generatedAt,
    PlanTypography? typography,
  }) async {
    final DateTime stamp = generatedAt ?? DateTime.now();
    // Arabic needs an embedded font plus shaping; loading it is async, so the
    // whole render is async anyway.
    final PlanTypography fonts = typography ?? await PlanTypography.load();
    final pw.Document document = pw.Document(
      title: fonts.resolve(projectName, fallbackTitle).text,
      subject: 'ArchNova 3D floor plan',
      creator: 'ArchNova 3D',
    );

    document.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(26),
        build: (pw.Context context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: <pw.Widget>[
            _header(projectName, land, stamp, ownerName, fonts),
            pw.SizedBox(height: 10),
            pw.Expanded(
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: <pw.Widget>[
                  pw.Expanded(flex: 7, child: _sheet(land, plan, fonts)),
                  pw.SizedBox(width: 12),
                  pw.SizedBox(width: 185, child: _summary(land, plan, fonts)),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            _footer(plan),
          ],
        ),
      ),
    );

    return document.save();
  }

  // --- header / footer ----------------------------------------------------

  static pw.Widget _header(
    String projectName,
    LandPlot land,
    DateTime stamp,
    String? ownerName,
    PlanTypography fonts,
  ) {
    final String date =
        '${stamp.day.toString().padLeft(2, '0')}/'
        '${stamp.month.toString().padLeft(2, '0')}/${stamp.year}';
    final bool hasOwner = ownerName != null && ownerName.trim().isNotEmpty;

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: <pw.Widget>[
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              fonts.text(
                projectName,
                fallback: fallbackTitle,
                size: 16,
                bold: true,
                color: PdfColors.blueGrey900,
                maxLines: 1,
                align: pw.TextAlign.left,
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Ground floor plan · '
                '${(land.widthMeters ?? 0).toStringAsFixed(1)} × '
                '${(land.lengthMeters ?? 0).toStringAsFixed(1)} m · '
                '${area(land.areaSqm)}',
                style: const pw.TextStyle(
                  fontSize: 8.5,
                  color: PdfColors.blueGrey600,
                ),
              ),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: <pw.Widget>[
            pw.Text(
              'ArchNova 3D',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blueGrey800,
              ),
            ),
            if (hasOwner)
              pw.Row(
                children: <pw.Widget>[
                  // The owner name is drawn on its own so an Arabic name keeps
                  // the embedded font instead of falling back to Helvetica.
                  fonts.text(
                    ownerName,
                    fallback: '',
                    size: 8.5,
                    color: PdfColors.blueGrey600,
                    maxLines: 1,
                  ),
                  pw.Text(
                    ' · $date',
                    style: const pw.TextStyle(
                      fontSize: 8.5,
                      color: PdfColors.blueGrey600,
                    ),
                  ),
                ],
              )
            else
              pw.Text(
                date,
                style: const pw.TextStyle(
                  fontSize: 8.5,
                  color: PdfColors.blueGrey600,
                ),
              ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _footer(FloorPlan plan) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.blueGrey200)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(
            'Generated by ArchNova 3D · indicative drawing, not for construction',
            style: const pw.TextStyle(
              fontSize: 7,
              color: PdfColors.blueGrey500,
            ),
          ),
          pw.Text(
            '${plan.count} room${plan.count == 1 ? '' : 's'} · '
            '${area(plan.builtArea)} built',
            style: const pw.TextStyle(
              fontSize: 7,
              color: PdfColors.blueGrey500,
            ),
          ),
        ],
      ),
    );
  }

  // --- the drawing --------------------------------------------------------

  /// The plan scaled to fit the sheet: land, zones, rooms, openings.
  static pw.Widget _sheet(LandPlot land, FloorPlan plan, PlanTypography fonts) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        border: pw.Border.all(color: PdfColors.blueGrey200),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      padding: const pw.EdgeInsets.all(8),
      child: pw.LayoutBuilder(
        builder: (pw.Context context, pw.BoxConstraints? constraints) {
          // The scale needs the box size, and the box size is only known here.
          final double boxWidth = constraints?.maxWidth ?? 500;
          final double boxHeight = constraints?.maxHeight ?? 380;
          final _Sheet sheet = _Sheet.fit(
            land: land,
            plan: plan,
            size: PdfPoint(boxWidth, boxHeight),
            fonts: fonts,
          );
          return pw.SizedBox(
            width: boxWidth,
            height: boxHeight,
            child: pw.Stack(
              children: <pw.Widget>[
                pw.Positioned(
                  left: 0,
                  top: 0,
                  child: pw.CustomPaint(
                    size: PdfPoint(boxWidth, boxHeight),
                    painter: (PdfGraphics canvas, PdfPoint size) =>
                        sheet.paintLand(canvas),
                  ),
                ),
                ...sheet.widgets(),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- side panel ---------------------------------------------------------

  static pw.Widget _summary(
    LandPlot land,
    FloorPlan plan,
    PlanTypography fonts,
  ) {
    final double coverage = land.areaSqm <= 0
        ? 0
        : (plan.builtArea / land.areaSqm) * 100;

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.blueGrey200),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          _panelTitle('Areas'),
          _row('Land', area(land.areaSqm)),
          _row('Built', area(plan.builtArea)),
          _row(
            'Coverage',
            '${coverage.toStringAsFixed(0)} % of '
                '${(BuildingRules.maxCoverageRatio * 100).round()} % max',
          ),
          pw.SizedBox(height: 9),
          _panelTitle('Rooms'),
          if (plan.rooms.isEmpty)
            pw.Text(
              'No rooms yet.',
              style: const pw.TextStyle(
                fontSize: 8,
                color: PdfColors.blueGrey500,
              ),
            )
          else
            ...plan.rooms.map(
              (Room room) => _legendRow(
                colour: _roomColor(room.kind),
                label: room.name,
                fallback: 'Room',
                fonts: fonts,
                value: area(room.area),
              ),
            ),
          if (plan.zones.isNotEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 9),
            _panelTitle('Site'),
            ...plan.zones.map(
              (SiteZone zone) => _legendRow(
                colour: PdfColors.green300,
                label: zone.kind.label,
                fallback: 'Zone',
                fonts: fonts,
                value: area(zone.area),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _legendRow({
    required PdfColor colour,
    required String label,
    required String fallback,
    required PlanTypography fonts,
    required String value,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        children: <pw.Widget>[
          pw.Container(
            width: 6,
            height: 6,
            decoration: pw.BoxDecoration(
              color: colour,
              borderRadius: pw.BorderRadius.circular(1),
            ),
          ),
          pw.SizedBox(width: 5),
          pw.Expanded(
            child: fonts.text(
              label,
              fallback: fallback,
              size: 8,
              maxLines: 1,
              align: pw.TextAlign.left,
            ),
          ),
          pw.Text(
            value,
            style: const pw.TextStyle(
              fontSize: 8,
              color: PdfColors.blueGrey600,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _panelTitle(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 4),
    child: pw.Text(
      text.toUpperCase(),
      style: pw.TextStyle(
        fontSize: 7.5,
        letterSpacing: 0.8,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.blueGrey700,
      ),
    ),
  );

  static pw.Widget _row(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.blueGrey600),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey800,
          ),
        ),
      ],
    ),
  );

  // --- helpers ------------------------------------------------------------

  static PdfColor _roomColor(RoomKind kind) => switch (kind) {
    RoomKind.living => PdfColors.blue400,
    RoomKind.bedroom => PdfColors.indigo400,
    RoomKind.kitchen => PdfColors.orange400,
    RoomKind.bathroom => PdfColors.teal400,
    RoomKind.office => PdfColors.blue300,
    RoomKind.garage => PdfColors.blueGrey400,
    RoomKind.corridor => PdfColors.blueGrey300,
  };

  static String area(double squareMetres) =>
      '${squareMetres.toStringAsFixed(squareMetres >= 100 ? 0 : 1)} m²';

  /// Core-font safe text: what to draw when no embedded font is available.
  static String printable(String value, String fallback) =>
      PlanTypography.printable(value, fallback);
}

/// The plan laid out at a fixed scale inside the drawing box.
class _Sheet {
  _Sheet({
    required this.left,
    required this.top,
    required this.boxHeight,
    required this.scale,
    required this.land,
    required this.plan,
    required this.fonts,
  });

  factory _Sheet.fit({
    required LandPlot land,
    required FloorPlan plan,
    required PdfPoint size,
    required PlanTypography fonts,
  }) {
    final List<PlotPoint> corners = land.corners;
    // A project can exist before its boundary does; fall back to a unit box so
    // the sheet still renders (it just has no land to draw).
    final double minX = corners.isEmpty
        ? 0
        : corners.map((PlotPoint p) => p.x).reduce(math.min);
    final double maxX = corners.isEmpty
        ? 10
        : corners.map((PlotPoint p) => p.x).reduce(math.max);
    final double minY = corners.isEmpty
        ? 0
        : corners.map((PlotPoint p) => p.y).reduce(math.min);
    final double maxY = corners.isEmpty
        ? 10
        : corners.map((PlotPoint p) => p.y).reduce(math.max);

    final double width = math.max(maxX - minX, 0.1);
    final double height = math.max(maxY - minY, 0.1);
    // Small inset so the boundary never touches the frame of the sheet.
    const double inset = 10;
    final double scale = math.min(
      math.max(size.x - inset * 2, 10) / width,
      math.max(size.y - inset * 2, 10) / height,
    );

    return _Sheet(
      left: (size.x - width * scale) / 2 - minX * scale,
      top: (size.y - height * scale) / 2 - minY * scale,
      boxHeight: size.y,
      scale: scale,
      land: land,
      plan: plan,
      fonts: fonts,
    );
  }

  final double left;
  final double top;
  final double boxHeight;
  final double scale;
  final LandPlot land;
  final FloorPlan plan;
  final PlanTypography fonts;

  /// Plot metres to widget points: y grows downwards, like the canvas.
  PdfPoint _at(double x, double y) =>
      PdfPoint(left + x * scale, top + y * scale);

  /// The same point for the raw graphics context, whose origin sits at the
  /// bottom-left of the paint box and whose y axis points up.
  PdfPoint _atCanvas(double x, double y) =>
      PdfPoint(left + x * scale, boxHeight - (top + y * scale));

  /// Land boundary, drawn under everything else.
  void paintLand(PdfGraphics canvas) {
    final List<PlotPoint> corners = land.corners;
    if (corners.length < 3) return;

    canvas
      ..setFillColor(PdfColors.white)
      ..setStrokeColor(PdfColors.blueGrey500)
      ..setLineWidth(1);

    final PdfPoint first = _atCanvas(corners.first.x, corners.first.y);
    canvas.moveTo(first.x, first.y);
    for (final PlotPoint corner in corners.skip(1)) {
      final PdfPoint point = _atCanvas(corner.x, corner.y);
      canvas.lineTo(point.x, point.y);
    }
    // One operator: filling the path consumes it, so stroke in the same call.
    canvas.fillAndStrokePath(close: true);
  }

  List<pw.Widget> widgets() {
    final List<pw.Widget> children = <pw.Widget>[];

    for (final SiteZone zone in plan.zones) {
      final PdfPoint origin = _at(zone.x, zone.y);
      children.add(
        pw.Positioned(
          left: origin.x,
          top: origin.y,
          child: pw.Container(
            width: zone.width * scale,
            height: zone.height * scale,
            decoration: pw.BoxDecoration(
              color: _zoneColour(zone.kind),
              border: pw.Border.all(color: PdfColors.green500, width: 0.4),
            ),
            padding: const pw.EdgeInsets.all(1),
            child: pw.Text(
              _zoneLabel(zone.kind),
              style: const pw.TextStyle(
                fontSize: 5.5,
                color: PdfColors.green800,
              ),
              maxLines: 1,
            ),
          ),
        ),
      );
    }

    for (final Room room in plan.rooms) {
      children.addAll(_roomWidgets(room));
    }

    return children;
  }

  List<pw.Widget> _roomWidgets(Room room) {
    final PdfPoint origin = _at(room.x, room.y);
    final double width = room.width * scale;
    final double height = room.height * scale;
    final PdfColor colour = PlanPdfBuilder._roomColor(room.kind);
    final bool labelled = width > 26 && height > 12;

    return <pw.Widget>[
      pw.Positioned(
        left: origin.x,
        top: origin.y,
        child: pw.Container(
          width: width,
          height: height,
          decoration: pw.BoxDecoration(
            color: _tint(colour),
            border: pw.Border.all(color: colour, width: 0.9),
          ),
          padding: const pw.EdgeInsets.all(1.5),
          child: labelled
              ? pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: <pw.Widget>[
                    fonts.text(
                      room.name,
                      fallback: 'Room',
                      size: 6.5,
                      bold: true,
                      color: PdfColors.blueGrey800,
                      maxLines: 1,
                      align: pw.TextAlign.left,
                    ),
                    pw.Text(
                      PlanPdfBuilder.area(room.area),
                      style: const pw.TextStyle(
                        fontSize: 5.5,
                        color: PdfColors.blueGrey600,
                      ),
                      maxLines: 1,
                    ),
                  ],
                )
              : pw.SizedBox(),
        ),
      ),
      ...room.openings.map(
        (RoomOpening opening) => _openingWidget(room, opening, colour),
      ),
    ];
  }

  /// Doors are a gap in the wall, windows a thin double line: the same reading
  /// as the on-screen canvas.
  pw.Widget _openingWidget(Room room, RoomOpening opening, PdfColor colour) {
    final bool horizontal = opening.side.togglesWidth;
    final double length = opening.width * scale;
    const double thickness = 2.4;
    final bool isDoor = opening.kind == OpeningKind.door;

    if (horizontal) {
      final double wallY = _at(
        0,
        opening.side == WallSide.north ? room.y : room.bottom,
      ).y;
      final double startX = _at(room.x + opening.offset, 0).x;
      return pw.Positioned(
        left: startX,
        top: wallY - thickness / 2,
        child: pw.Container(
          width: length,
          height: thickness,
          decoration: pw.BoxDecoration(
            color: isDoor ? PdfColors.white : _tint(colour),
            border: !isDoor
                ? const pw.Border(
                    top: pw.BorderSide(
                      color: PdfColors.blueGrey700,
                      width: 0.5,
                    ),
                    bottom: pw.BorderSide(
                      color: PdfColors.blueGrey700,
                      width: 0.5,
                    ),
                  )
                : null,
          ),
        ),
      );
    }

    final double wallX = _at(
      opening.side == WallSide.west ? room.x : room.right,
      0,
    ).x;
    final double startY = _at(0, room.y + opening.offset).y;
    return pw.Positioned(
      left: wallX - thickness / 2,
      top: startY,
      child: pw.Container(
        width: thickness,
        height: length,
        decoration: pw.BoxDecoration(
          color: isDoor ? PdfColors.white : _tint(colour),
          border: !isDoor
              ? const pw.Border(
                  left: pw.BorderSide(color: PdfColors.blueGrey700, width: 0.5),
                  right: pw.BorderSide(
                    color: PdfColors.blueGrey700,
                    width: 0.5,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  static PdfColor _tint(PdfColor colour) {
    const double alpha = 0.22;
    return PdfColor(
      colour.red * alpha + 0.78,
      colour.green * alpha + 0.78,
      colour.blue * alpha + 0.78,
    );
  }

  static PdfColor _zoneColour(SiteZoneKind kind) => switch (kind) {
    SiteZoneKind.garden => PdfColors.green100,
    SiteZoneKind.driveway => PdfColors.grey300,
    SiteZoneKind.entrance => PdfColors.amber100,
    SiteZoneKind.path => PdfColors.brown100,
  };

  static String _zoneLabel(SiteZoneKind kind) => switch (kind) {
    SiteZoneKind.garden => 'Garden',
    SiteZoneKind.driveway => 'Driveway',
    SiteZoneKind.entrance => 'Entrance',
    SiteZoneKind.path => 'Path',
  };
}
