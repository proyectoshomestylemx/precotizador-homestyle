import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/tramos.dart';
import 'package:precotizador_hs/ui/proyecto_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in [const Size(1366, 900), const Size(412, 900)]) {
    testWidgets('Pantalla de proyecto se dibuja sin errores ${size.width}', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final repo = Repositorio();
      await t.runAsync(() async {
        await repo.iniciar();
      });
      final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
      final p = Proyecto.nuevo(m)
        ..nombre = 'Prueba'
        ..tramos = [
          Tramo(tipo: TipoTramo.inferior, nombre: 'A', largoPulg: 150, tarja: 36, cajoneras: 1),
          Tramo(tipo: TipoTramo.superior, nombre: 'B', largoPulg: 132, alto: 36, fondo: 12),
          Tramo(tipo: TipoTramo.isla, nombre: 'C', largoPulg: 96),
        ];
      aplicarPaquete(m, p, paquetes(m).firstWhere((k) => k.id == 'platino'));
      p.extras
        ..backsplash = 'vesto'
        ..backsplashPie2 = 30
        ..iluminacionM = 3;
      p.ajustesManuales['Gastos de viaje'] = 1500;
      final cot = Cotizacion.calcular(m, p);
      // La cubierta va a precio de lista (sin margen), aparte del costo.
      expect(cot.precioCubierta, greaterThan(0));
      expect(cot.extras.costoCubierta, 0);
      expect(cot.conceptos.where((c) => c.manual).length, 1);
      // Guardar y volver a leer conserva todo.
      final copia = Proyecto.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(Cotizacion.calcular(m, copia).costo, closeTo(cot.costo, 0.001));
      await t.pumpWidget(
        MaterialApp(
          home: ProyectoPage(repo: repo, proyecto: p),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Prueba'), findsWidgets);
    });
  }
}
