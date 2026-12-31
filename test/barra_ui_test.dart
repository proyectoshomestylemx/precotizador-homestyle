import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/motor/tramos.dart';
import 'package:precotizador_hs/ui/barra.dart';
import 'package:precotizador_hs/ui/pdf.dart';
import 'package:precotizador_hs/ui/proyecto_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final ancho in [1366.0, 390.0]) {
    testWidgets('Barra, blanco y torre de refrigerador desde la pantalla $ancho', (t) async {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(ancho, 6000);
      final repo = Repositorio();
      await t.runAsync(repo.iniciar);
      final p = Proyecto.nuevo(repo.modelo)
        ..muros = [
          Muro(
            nombre: 'Muro A',
            largo: 132,
            derecha: Punta(tipo: TipoPunta.esquinero),
            altoSuperior: 36,
          ),
        ];
      await t.pumpWidget(
        MaterialApp(
          home: ProyectoPage(repo: repo, proyecto: p),
        ),
      );

      Future<void> tocar(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tocar(find.text('Muro A').first);
      await tocar(find.text('Barra'));
      await t.scrollUntilVisible(find.text('Este muro lleva barra'), 200, scrollable: find.byType(Scrollable).last);
      await tocar(find.text('Este muro lleva barra'));
      await tocar(find.text('Sale y da vuelta'));
      await tocar(find.text('Guardar'));
      expect(p.muros.single.barra!.forma, FormaBarra.vuelta);
      expect(p.muros.single.barra!.derecha, isFalse); // la derecha ya tiene esquinero
      expect(find.byType(PlantaMuro), findsOneWidget);

      // Primero el color de los superiores y después el de los inferiores.
      double y(String x) => t.getTopLeft(find.text(x)).dy;
      expect(y('Color de los gabinetes superiores'), lessThan(y('Color de los gabinetes inferiores')));
      await tocar(find.text('Otro color'));
      expect(p.muros.single.acabadoSuperior!.marca, 'BestBoard');
      expect(p.muros.single.acabadoSuperior!.linea, 'Melam. Blanca');
      expect(find.text('Superiores blancos'), findsOneWidget);
      await tocar(find.text('Igual que los inferiores'));
      expect(p.muros.single.acabadoSuperior, isNull);

      // BestBoard está en la lista de marcas, con su blanco y sus demás colores juntos.
      Future<void> elegir(String campo, String valor) async {
        await tocar(find.widgetWithText(DropdownButtonFormField<String>, campo).first);
        await t.tap(find.text(valor).last);
        await t.pumpAndSettle();
      }

      await elegir('Marca', 'BestBoard');
      await elegir('Color', 'Blanca de 3/4"');
      expect((p.acabado.linea, p.acabado.marca), ('Melam. Blanca', 'BestBoard'));
      await elegir('Color', 'Maple de 3/4"');
      expect((p.acabado.linea, p.acabado.marca), ('Melam. Text.', 'BestBoard'));

      await tocar(find.text('Isla, torres y muebles sueltos'));
      await tocar(find.text('Torre de refrigerador'));
      await tocar(find.text('Guardar'));
      expect(p.tramos.single.tipo, TipoTramo.refri);
      expect(find.byType(DibujoRefri), findsOneWidget);

      await tocar(find.text('Isla'));
      expect(find.text('Parrilla'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Largo neto (pulgadas)'), '72');
      await tocar(find.text('Segundo nivel para desayunador'));
      await tocar(find.text('Guardar'));
      expect(p.tramos.last.segundoNivel, isTrue);

      final m = repo.modelo;
      for (final interno in [true, false]) {
        final b = await t.runAsync(() => generarPdf(m, Cotizacion.calcular(m, p), interno: interno));
        expect(b!.length, greaterThan(1000));
      }
      await t.pump(const Duration(seconds: 1));
    });
  }
}
