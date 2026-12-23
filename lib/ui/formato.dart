import 'package:intl/intl.dart';

final _mxn = NumberFormat.currency(locale: 'es_MX', symbol: '\$', decimalDigits: 2);
final _num = NumberFormat('#,##0.##', 'es_MX');

String dinero(double v) => _mxn.format(v);
String numero(double v) => _num.format(v);
String porcentaje(double v) => '${_num.format(v * 100)} %';
String fecha(DateTime d) => DateFormat('dd/MM/yyyy').format(d);

/// Las medidas siempre van en pulgadas: 126″.
String pulgadas(double pulg) => '${_num.format(pulg)}″';
