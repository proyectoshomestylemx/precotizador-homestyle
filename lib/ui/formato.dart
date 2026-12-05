import 'package:intl/intl.dart';

final _mxn = NumberFormat.currency(locale: 'es_MX', symbol: '\$', decimalDigits: 2);
final _num = NumberFormat('#,##0.##', 'es_MX');

String dinero(double v) => _mxn.format(v);
String numero(double v) => _num.format(v);
String porcentaje(double v) => '${_num.format(v * 100)} %';
String fecha(DateTime d) => DateFormat('dd/MM/yyyy').format(d);

/// "10 ft 6 in" a partir de pulgadas.
String piesPulgadas(double pulg) {
  final ft = (pulg / 12).floor();
  final inch = pulg - ft * 12;
  if (inch.abs() < 0.01) return '$ft ft';
  return '$ft ft ${_num.format(inch)} in';
}
