import 'package:intl/intl.dart';

/// Shared formatting helpers across ContextOS screens.
class Formatters {
  Formatters._();

  static final DateFormat _timeFormat = DateFormat('HH:mm:ss');
  static final DateFormat _dateTimeFormat = DateFormat('MMM d, HH:mm');

  static String timeOnly(DateTime dt) => _timeFormat.format(dt);

  static String dateTimeShort(DateTime dt) => _dateTimeFormat.format(dt);

  static String percent(double value, {int decimals = 0}) =>
      '${value.toStringAsFixed(decimals)}%';

  static String decibels(double db) => '${db.toStringAsFixed(1)} dB';

  static String acceleration(double ms2) => '${ms2.toStringAsFixed(2)} m/s²';

  static String durationShort(Duration duration) {
    if (duration.inHours >= 1) {
      return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m';
    }
    if (duration.inMinutes >= 1) {
      return '${duration.inMinutes}m ${duration.inSeconds.remainder(60)}s';
    }
    return '${duration.inSeconds}s';
  }
}
