import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/calculo.dart';
import 'package:precotizador_hs/motor/tramos.dart';

void main() {
  final modelo = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
  final motor = Motor(modelo);
  // Resultados recalculados con el Excel 6.68 (LibreOffice) y verificados
  // partida por partida. Ver herramientas/motor_referencia.py.
  final esc = jsonDecode(File('test/fixtures/escenarios_excel.json').readAsStringSync()) as Map<String, dynamic>;

  for (final e in esc.entries) {
    test('Escenario ${e.key} coincide con el Excel', () {
      final ent = e.value['entrada'] as Map<String, dynamic>;
      final ac = Acabado.fromJson(ent['acabado']);
      final gabs = (ent['gabinetes'] as List)
          .map(
            (g) => LineaGabinete(
              clave: g['clave'],
              cant: (g['cant'] ?? 1).toDouble(),
              cierre: g['cierre'] ?? 'Estándar',
              interiorColor: g['interiorColor'] ?? false,
              frente: g['frente'] ?? 'Estándar',
              aventos: g['aventos'] ?? false,
              acabado: ac,
            ),
          )
          .toList();
      final pans = ((ent['paneles'] ?? []) as List)
          .map(
            (p) => LineaPanel(
              clave: p['clave'],
              cant: (p['cant'] ?? 1).toDouble(),
              ancho: (p['B'] as num).toDouble(),
              alto: (p['H'] as num).toDouble(),
              espesorMensula: ((p['G'] ?? 0) as num).toDouble(),
              acabado: ac,
            ),
          )
          .toList();
      final r = motor.calcular(
        gabinetes: gabs,
        paneles: pans,
        ajustes: Ajustes(ciudad: ent['ciudad'], unidad: ent['unidad'], sistemaBisagras: ent['sistemaBisagras'] ?? 'Estándar'),
      );
      final items = e.value['items'] as List;
      for (var i = 0; i < items.length; i++) {
        final x = items[i];
        final p = r.partidas[i];
        expect(p.estructura, closeTo(x['estructura'], 0.005), reason: '${p.codigo} estructura');
        expect(p.frentes, closeTo(x['frentes'], 0.005), reason: '${p.codigo} frentes');
        expect(p.insumos, closeTo(x['insumos'], 0.005), reason: '${p.codigo} insumos');
        expect(p.herrajes, closeTo(x['herrajes'], 0.005), reason: '${p.codigo} herrajes');
        expect(p.consumibles, closeTo(x['consumibles'], 0.005), reason: '${p.codigo} consumibles');
        expect(p.horas, closeTo(x['horas'], 0.0001), reason: '${p.codigo} horas');
      }
      expect(r.resumen.totalCostos, closeTo(e.value['resumen']['totalCostos'], 0.01));
    });
  }

  test('Reparto de módulos', () {
    final (a, s) = Despiece.repartir(120, [9, 12, 15, 18, 21, 24, 27, 30, 33, 36, 39]);
    expect(a.fold<double>(0, (x, y) => x + y) + s, 120);
    expect(s, 0);
    expect(a.every((w) => w <= 36), true);
    final (b, s2) = Despiece.repartir(100, [9, 12, 15, 18, 21, 24, 27, 30, 33, 36]);
    expect(s2, lessThan(3));
    expect(b.isNotEmpty, true);
  });

  test('Tramo de 10 ft de inferiores = 4 x BA30 y mismo costo que el Excel', () {
    final ac = Acabado(linea: 'Melam. Text.', marca: 'ARAUCO', color: 'Acacia Arena de 3/4"');
    final d = Despiece(modelo).desglosar([Tramo(tipo: TipoTramo.inferior, largoPulg: 120)], ac);
    expect(d.gabinetes.length, 1);
    expect(modelo.porClave[d.gabinetes.first.clave]!.codigo, 'BA30');
    expect(d.gabinetes.first.cant, 4);
    final r = motor.calcular(
      gabinetes: d.gabinetes,
      ajustes: Ajustes(ciudad: 'Mexicali', unidad: 'TC07'),
    );
    expect(r.resumen.totalCostos, closeTo(esc['ba30x4']['resumen']['totalCostos'], 0.01));
  });

  test('Cocina completa por tramos da un costo positivo y piezas válidas', () {
    final ac = Acabado(linea: 'MDF HG', marca: 'ALVIC', color: 'Luxe Agua Marina de 3/4"', jaladera: 'Integrada', modeloJaladera: 'Tipo J Aluminio');
    final d = Despiece(modelo).desglosar([
      Tramo(tipo: TipoTramo.inferior, largoPulg: 150, tarja: 36, cajoneras: 1, cierre: 'Lento'),
      Tramo(tipo: TipoTramo.superior, largoPulg: 132, alto: 30),
      Tramo(tipo: TipoTramo.isla, largoPulg: 96),
      Tramo(tipo: TipoTramo.torre, clave: 92, cant: 1),
    ], ac);
    expect(d.gabinetes.isNotEmpty, true);
    final r = motor.calcular(
      gabinetes: d.gabinetes,
      paneles: d.paneles,
      ajustes: Ajustes(ciudad: 'Mexicali', unidad: 'TC07'),
    );
    expect(r.avisos, isEmpty);
    expect(r.costoTotal, greaterThan(0));
  });

  test('Cocina en L con isla por tramos = mismo total que el Excel con esas piezas', () {
    final ac = Acabado(linea: 'Melam. Text.', marca: 'ARAUCO', color: 'Acacia Arena de 3/4"', jaladera: 'Integrada', modeloJaladera: 'Tipo S Negra');
    final d = Despiece(modelo).desglosar([
      Tramo(tipo: TipoTramo.inferior, largoPulg: 150, tarja: 36, cajoneras: 1, cierre: 'Lento'),
      Tramo(tipo: TipoTramo.superior, largoPulg: 132, alto: 36, fondo: 12, cierre: 'Lento'),
      Tramo(tipo: TipoTramo.isla, largoPulg: 96, cierre: 'Lento'),
      Tramo(tipo: TipoTramo.torre, clave: 96, cant: 1, cierre: 'Lento'),
    ], ac);
    final r = motor.calcular(
      gabinetes: d.gabinetes,
      paneles: d.paneles,
      ajustes: Ajustes(ciudad: 'Mexicali', unidad: 'TC07'),
    );
    // Total de costos (RDC!C31) del Excel 6.68 recalculado con las mismas piezas.
    expect(r.resumen.totalCostos, closeTo(39081.6683, 0.01));
  });
}
