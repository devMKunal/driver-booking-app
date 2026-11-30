import 'package:intl/intl.dart';

final _dateTime = DateFormat('EEE, d MMM, h:mm a');

String formatDateTime(DateTime value) => _dateTime.format(value.toLocal());
