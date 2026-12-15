import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static final DateFormat _isoDate = DateFormat('yyyy-MM-dd');

  static String formatDate(DateTime date) => _isoDate.format(date);
}
