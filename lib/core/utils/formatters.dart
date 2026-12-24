/// Small formatting helpers so the UI layer does not depend on `intl`.
class Formatters {
  const Formatters._();

  /// Adds thousands separators, e.g. `1254000` -> `1,254,000`.
  static String grouped(num value, {int decimals = 0}) {
    final List<String> parts = value.toStringAsFixed(decimals).split('.');
    final String digits = parts.first;
    final StringBuffer buffer = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }

    return parts.length > 1 ? '$buffer.${parts.last}' : buffer.toString();
  }

  /// `1_250` -> `1.3K`, `2_400_000` -> `2.4M`.
  static String compact(num value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return value.toStringAsFixed(0);
  }

  /// Formats a land area, switching to hectares above 10,000 m².
  static String area(double squareMeters) {
    if (squareMeters >= 10000) {
      final double hectares = squareMeters / 10000;
      return '${grouped(hectares, decimals: 2)} ha';
    }
    return '${grouped(squareMeters, decimals: squareMeters % 1 == 0 ? 0 : 1)} m²';
  }

  /// Human readable "x days ago" label used by project cards.
  static String relativeTime(DateTime date, {DateTime? now}) {
    final Duration diff = (now ?? DateTime.now()).difference(date);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'yesterday';
    if (diff.inDays < 30) return '${diff.inDays} days ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()} mo ago';
    return '${(diff.inDays / 365).floor()} y ago';
  }

  /// Greeting used in the dashboard header.
  static String greeting(DateTime time) {
    if (time.hour < 12) return 'Good morning';
    if (time.hour < 18) return 'Good afternoon';
    return 'Good evening';
  }
}
