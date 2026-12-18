import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/calculo.dart';
import 'package:precotizador_hs/motor/especial.dart';
import 'package:precotizador_hs/motor/tramos.dart';

/// Valores de la hoja DCG del Excel 6.68 (cocina Miriam Jiménez, HSC8575).
void main() {
  final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
  final monarca = Acabado(linea: 'Melam. Text.', marca: 'ARAUCO', color: 'Monarca de 3/4"', jaladera: 'Integrada', modeloJaladera: 'Tipo C Negra');
  final blanca = Acabado(linea: 'Melam. Blanca', marca: 'BestBoard', color: 'Blanca de 3/4"');
  final aj = Ajustes(ciudad: 'Mexicali', unidad: 'TC07');

  test('Las fórmulas de especiales reproducen el catálogo del Excel', () {
    const claves = ['blancaPie2', 'hColor', 'hBlanca12', 'hMdf14', 'hTriplay', 'ccBlanco', 'ccColor', 'chilillo58', 'topes', 'horas'];
    var iguales = 0, total = 0;
    for (final c in m.catalogo.where((p) => p.grupo == 'gabinete')) {
      final v = variante(c);
      if (v == null) continue;
      total++;
      if (claves.every((k) => (c.n(k) - v.n(k)).abs() < 1e-6 * (1 + c.n(k).abs()))) iguales++;
    }
    expect(total, greaterThan(290));
    expect(iguales, total);
  });

  test('Gabinetes especiales iguales al Excel', () {
    final base = piezaParametrica(tipo: 'B', ancho: 27, alto: 30.5, fondo: 12, entrepanos: 2, bisagras: 4, push: 2);
    final refri = piezaParametrica(tipo: 'W', ancho: 16, alto: 40, fondo: 30, entrepanos: 1, bisagras: 4, push: 2);
    final r = Motor(m).calcular(
      gabinetes: [
        LineaGabinete(clave: -1, pieza: base, acabado: monarca),
        LineaGabinete(clave: -1, pieza: refri, acabado: monarca),
      ],
      ajustes: aj,
    );
    expect(r.partidas[0].materiales, closeTo(1261.11, 0.01));
    expect(r.partidas[0].horas, closeTo(1.5015, 0.0001));
    expect(r.partidas[1].materiales, closeTo(1285.65, 0.01));
    expect(r.partidas[1].horas, closeTo(2.31, 0.0001));
  });

  test('Zoclo de aluminio, ajustes y vistas iguales al Excel', () {
    final r = Motor(m).calcular(
      gabinetes: [],
      complementos: [
        LineaComplemento(clave: 338, cant: 3, ancho: 96, alto: 4, acabado: monarca),
        LineaComplemento(clave: 340, ancho: 2, alto: 30.5, acabado: monarca),
        LineaComplemento(clave: 341, ancho: 48, alto: 4, acabado: monarca),
        LineaComplemento(clave: 341, cant: 2, ancho: 96, alto: 4, acabado: blanca),
      ],
      ajustes: aj,
    );
    expect(r.partidas.map((p) => p.materiales.toStringAsFixed(2)).toList(), ['937.95', '57.21', '99.78', '422.48']);
    expect(r.partidas.map((p) => p.horas).toList(), [closeTo(0.6, 1e-9), 0.2, 0.2, 0.4]);
  });

  test('Fondo fuera de catálogo y torre abierta', () {
    final d = Despiece(m).desglosar([
      Tramo(tipo: TipoTramo.inferior, largoPulg: 60, fondo: 15),
      Tramo(tipo: TipoTramo.pieza, clave: m.catalogo.firstWhere((p) => p.tipo == 'BP' && p.n('bisagras') > 0).clave, frente: 'Ninguna'),
    ], monarca);
    final bases = d.gabinetes.where((g) => g.pieza != null && g.pieza!.fondo == 15);
    expect(bases, isNotEmpty);
    final torre = d.gabinetes.last;
    expect(torre.pieza!.n('bisagras'), 0);
    expect(torre.pieza!.n('horas'), 1);
  });
}
