import '../../../../core/geometry/plot_geometry.dart';

/// Background grid lines for the plan canvas, in plot metres.
///
/// A large plot at a small zoom used to ask for thousands of 0.25 m lines, none
/// of which the eye could separate. The grid therefore picks the smallest step
/// from a 1-2-5 ladder whose on-screen spacing stays readable, and gives up
/// rather than exceed [maxLinesPerAxis] — a frame budget guard, not a rule.
class PlanGrid {
  const PlanGrid({
    required this.stepM,
    required this.minorX,
    required this.minorY,
    required this.majorX,
    required this.majorY,
  });

  /// Metres between adjacent lines, always a value from [ladder].
  final double stepM;

  final List<double> minorX;
  final List<double> minorY;
  final List<double> majorX;
  final List<double> majorY;

  /// Every fifth line is drawn stronger, so counting metres stays possible.
  static const int majorEvery = 5;

  /// Smallest step first: 25 cm is the editor's snap, 500 m is a whole estate.
  static const List<double> ladder = <double>[
    0.25,
    0.5,
    1,
    2,
    5,
    10,
    25,
    50,
    100,
    250,
    500,
    1000,
  ];

  static const int maxLinesPerAxis = 90;

  /// Builds the grid for a plot of [bounds] drawn at [pxPerMetre].
  factory PlanGrid.forView({
    required PlotBounds bounds,
    required double pxPerMetre,
    double minSpacingPx = 9,
  }) {
    final double scale = pxPerMetre.isFinite && pxPerMetre > 0 ? pxPerMetre : 1;
    double step = ladder.last;
    for (final double candidate in ladder) {
      if (candidate * scale >= minSpacingPx) {
        step = candidate;
        break;
      }
    }
    // A plot so wide that even the coarsest ladder step is dense keeps doubling
    // instead of drawing a solid wash of lines.
    while (step * scale < minSpacingPx && step < 1e6) {
      step *= 2;
    }

    final List<double> minorX = <double>[];
    final List<double> majorX = <double>[];
    final List<double> minorY = <double>[];
    final List<double> majorY = <double>[];
    _split(bounds.minX, bounds.maxX, step, minorX, majorX);
    _split(bounds.minY, bounds.maxY, step, minorY, majorY);

    return PlanGrid(
      stepM: step,
      minorX: minorX,
      minorY: minorY,
      majorX: majorX,
      majorY: majorY,
    );
  }

  int get lineCount =>
      minorX.length + minorY.length + majorX.length + majorY.length;

  /// The line at plot coordinate [value] is a millimetre-exact multiple of the
  /// step, so the comparison is done on a rounded metre value.
  static bool isMajorLine(double value, double step) {
    final double index = (value / step).roundToDouble();
    return index % majorEvery == 0;
  }

  static void _split(
    double min,
    double max,
    double step,
    List<double> minor,
    List<double> major,
  ) {
    final double start = (min / step).floorToDouble() * step;
    final double end = (max / step).ceilToDouble() * step;
    int count = 0;
    for (
      double value = start;
      value <= end && count < maxLinesPerAxis;
      value += step, count++
    ) {
      if (isMajorLine(value, step)) {
        major.add(value);
      } else {
        minor.add(value);
      }
    }
  }
}
