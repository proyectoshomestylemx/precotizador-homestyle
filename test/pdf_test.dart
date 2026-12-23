import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/ui/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('PDF cliente e interno se generan', () async {
    final m = Modelo.fromJson(jsonDecode(await File('assets/modelo.json').readAsString()));
    final src = Platform.environment['PROY'];
    final p = src == null ? (Proyecto.nuevo(m)..cliente = 'Cliente de prueba') : Proyecto.fromJson((jsonDecode(File(src).readAsStringSync()) as List).first);
    final cot = Cotizacion.calcular(m, p);
    final c = await generarPdf(m, cot, interno: false);
    final i = await generarPdf(m, cot, interno: true);
    expect(c.length, greaterThan(1000));
    expect(i.length, greaterThan(1000));
    final out = Platform.environment['PDF_OUT'];
    if (out != null) File(out).writeAsBytesSync(c);
  });
}
