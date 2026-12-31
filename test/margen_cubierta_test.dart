import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/extras.dart';
import 'package:precotizador_hs/ui/extras_editor.dart';

void main() {
  final j = jsonDecode(File('assets/modelo.json').readAsStringSync()) as Map<String, dynamic>;
  final m = Modelo.fromJson(j);
  Proyecto proyecto(String tipo) => Proyecto.nuevo(m)..cubierta = Cubierta(tipo: tipo, tramos: [TramoCubierta(largo: 10, fondo: 2)], tipoCambio: 18);
  double precio(Proyecto p, [Modelo? x]) => Cotizacion.calcular(x ?? m, p).precioCubierta;

  test('30 % sobre todo el costo calculado, solo en sólida, cuarzo y granito', () {
    expect(precio(proyecto('cuarzoBlanco')), closeTo(20 * 54 * 18 * 1.3, .01));
    expect(precio(proyecto('solidaBlanca')), closeTo((20 * 37 + 20 * 2 + 10 * 15) * 18 * 1.3, .01));
    expect(precio(proyecto('formaica')), 6000);
    expect(precio(proyecto('kober')), 13000 + 8500);
    expect(Cubierta.llevaMargen('granitoNegro'), isTrue);
    // Mano de obra y otros cargos son parte del costo total.
    final p = proyecto('cuarzoBlanco')
      ..cubierta.manoObra = 1000
      ..cubierta.otros = 500;
    expect(precio(p), closeTo((20 * 54 * 18 + 1500) * 1.3, .01));
  });

  test('un modelo importado sin el dato también usa 30 %', () {
    final viejo = jsonDecode(jsonEncode(j)) as Map<String, dynamic>;
    (viejo['extras'] as Map).remove('margenCubierta');
    expect(precio(proyecto('cuarzoBlanco'), Modelo.fromJson(viejo)), closeTo(20 * 54 * 18 * 1.3, .01));
  });

  test('se cambia por cotización y se guarda, también en 0', () {
    for (final mg in [0.0, .15, null]) {
      final p = proyecto('cuarzoColor')..cubierta.margen = mg;
      final copia = Proyecto.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(copia.cubierta.margen, mg);
      expect(precio(copia), closeTo(20 * 60 * 18 * (1 + (mg ?? .3)), .01));
    }
  });

  test('las cotizaciones guardadas antes conservan su precio', () {
    Proyecto anterior(String tipo) {
      final g = jsonDecode(jsonEncode(proyecto(tipo).toJson())) as Map<String, dynamic>;
      (g['cubierta'] as Map).remove('margen');
      return Proyecto.fromJson(g);
    }

    final p = anterior('cuarzoBlanco');
    expect(precio(p), closeTo(20 * 54 * 18, .01));
    expect(precio(Proyecto.fromJson(jsonDecode(jsonEncode(p.toJson())))), closeTo(20 * 54 * 18, .01));
    // Si no tenía estos materiales y ahora se eligen, ya lleva el estándar.
    expect(precio(anterior('formaica')..cubierta.tipo = 'cuarzoBlanco'), closeTo(20 * 54 * 18 * 1.3, .01));
  });

  test('el importe del proveedor no lleva margen', () {
    for (final modo in ['proveedorVenta', 'proveedorCosto']) {
      final p = proyecto('cuarzoBlanco')
        ..cubierta.modo = modo
        ..cubierta.importeProveedor = 1000;
      final e = Cotizacion.calcular(m, p).extras;
      expect(e.margenCubierta, 0);
      expect(e.ventaDirectaCubierta + e.costoCubierta, 1000);
    }
  });

  for (final modo in ['rapido', 'detallado']) {
    testWidgets('se ve y se cambia en "Más opciones de cubierta" ($modo)', (t) async {
      t.view.physicalSize = const Size(412, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = proyecto('cuarzoBlanco')..modo = modo;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (_, set) =>
                    ExtrasEditor(modelo: m, proyecto: p, onCambio: (f) => set(f), partes: const {'cubierta'}, resultado: Cotizacion.calcular(m, p).extras),
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Margen extra 30 %'), findsOneWidget);
      await t.tap(find.text('Más opciones de cubierta'));
      await t.pumpAndSettle();
      expect(find.textContaining('= \$25,272'), findsOneWidget);
      final campo = find.byKey(const ValueKey('margenCubierta'));
      await t.enterText(campo, '20');
      await t.pump();
      expect(p.cubierta.margen, closeTo(.2, 1e-9));
      expect(find.textContaining('= \$23,328'), findsOneWidget);
      await t.tap(find.text('Usar 30 %'));
      await t.pump();
      expect(p.cubierta.margen, isNull);
      expect(t.widget<TextField>(find.descendant(of: campo, matching: find.byType(TextField))).controller!.text, '30');
      expect(find.text('Cómo se calcula'), modo == 'rapido' ? findsNothing : findsWidgets);
    });
  }
}
