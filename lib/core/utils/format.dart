import 'package:intl/intl.dart';

import '../constants.dart';

final _dt = DateFormat('yyyy/MM/dd  HH:mm');
final _d = DateFormat('yyyy/MM/dd');

String fmtDateTime(DateTime d) => _dt.format(d);
String fmtDate(DateTime d) => _d.format(d);
String tradeLabel(String key) => kTrades[key] ?? key;
