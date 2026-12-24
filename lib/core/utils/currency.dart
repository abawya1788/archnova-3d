/// Currency helper kept tiny on purpose; real prices will come from Supabase.
class Currency {
  const Currency._();

  static const String symbol = r'$';

  static String format(num amount, {int decimals = 0}) {
    final String fixed = amount.toStringAsFixed(decimals);
    final List<String> parts = fixed.split('.');
    final StringBuffer buffer = StringBuffer();

    for (int i = 0; i < parts.first.length; i++) {
      if (i > 0 && (parts.first.length - i) % 3 == 0) buffer.write(',');
      buffer.write(parts.first[i]);
    }

    return parts.length > 1
        ? '$symbol$buffer.${parts.last}'
        : '$symbol$buffer';
  }
}
