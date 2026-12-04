/// Formatting & validation helpers (pure Dart, zero API dependencies).
abstract final class AppFormatters {
  static String countdown(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = (safe ~/ 60).toString().padLeft(2, '0');
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  static String formatPhoneDisplay(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return '+20 10 1234 5678';
    if (cleaned.startsWith('+20')) return cleaned;
    final noLeadingZero = cleaned.startsWith('0') ? cleaned.substring(1) : cleaned;
    return '+20 $noLeadingZero';
  }

  static String egp(int amount) => '$amount ج.م';
}
