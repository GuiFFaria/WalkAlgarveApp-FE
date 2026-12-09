import 'package:intl/intl.dart';

String mapSize(int bytes, String locale) =>
    '${NumberFormat('0.0', locale).format(bytes / 1000000)} MB';
