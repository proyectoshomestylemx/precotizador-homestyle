import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/ui/pdf_page.dart';
import 'package:precotizador_hs/ui/proyecto_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final ancho in [1366.0, 390.0]) {
    testWidgets('Los datos del cliente son los mismos en el paso 1 y en el PDF ($ancho)', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = Size(ancho, 9000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final repo = Repositorio();
      await t.runAsync(repo.iniciar);
      final p = Proyecto.nuevo(repo.modelo)..muros = [Muro(nombre: 'Muro A', largo: 120)];
      await t.pumpWidget(
        MaterialApp(
          home: ProyectoPage(repo: repo, proyecto: p),
        ),
      );
      await t.pumpAndSettle();
      Finder campo(String x) => find.widgetWithText(TextField, x).hitTestable();
      String texto(String x) => t.widget<TextField>(campo(x)).controller!.text;

      await t.enterText(campo('Cliente'), 'Cliente Uno');
      await t.enterText(campo('Teléfono'), '686 000 0000');
      await t.enterText(campo('Dirección'), 'Calle Ejemplo 1');
      await t.enterText(campo('No. de proyecto'), 'HS100');
      await t.tap(find.text('Por definir'));
      await t.pumpAndSettle();
      await t.tap(find.text('Transferencia').last);
      await t.pumpAndSettle();
      final g = repo.proyectos().single;
      expect((g.cliente, g.telefono, g.direccion, g.folio, g.metodoPago), ('Cliente Uno', '686 000 0000', 'Calle Ejemplo 1', 'HS100', 'Transferencia'));

      // En la pantalla del PDF ya vienen puestos.
      if (ancho < 1000) {
        await t.tap(find.text('Ver resumen'));
        await t.pumpAndSettle();
      }
      await t.tap(find.text('Precotización PDF para cliente'));
      await t.pumpAndSettle();
      expect(find.byType(PdfPage), findsOneWidget);
      expect([texto('Cliente'), texto('Teléfono'), texto('Dirección'), texto('No. de proyecto')], ['Cliente Uno', '686 000 0000', 'Calle Ejemplo 1', 'HS100']);
      expect(find.text('Transferencia').hitTestable(), findsOneWidget);

      // Y lo que se corrige allá regresa al paso 1.
      await t.enterText(campo('Cliente'), 'Cliente Dos');
      await t.enterText(campo('Teléfono'), '686 111 1111');
      await t.pump();
      Navigator.of(t.element(find.byType(PdfPage))).pop();
      await t.pumpAndSettle();
      if (find.text('Ver resumen').evaluate().isNotEmpty && find.byType(BottomSheet).evaluate().isNotEmpty) {
        Navigator.of(t.element(find.byType(BottomSheet))).pop();
        await t.pumpAndSettle();
      }
      expect([texto('Cliente'), texto('Teléfono')], ['Cliente Dos', '686 111 1111']);

      // Escondido dice lo que ya tiene.
      await t.tap(find.text('Datos para la precotización'));
      await t.pumpAndSettle();
      expect(find.text('686 111 1111 · Calle Ejemplo 1 · No. HS100 · Transferencia'), findsOneWidget);
    });
  }
}
