import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/motor/closet.dart';
import 'package:precotizador_hs/ui/closet_dialog.dart';
import 'package:precotizador_hs/ui/estilo.dart';
import 'package:precotizador_hs/ui/pdf.dart';
import 'package:precotizador_hs/ui/proyecto_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final s in const [Size(1366, 900), Size(390, 844)]) {
    testWidgets('Agregar, cambiar y guardar un clóset en U ${s.width}', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = s;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final repo = Repositorio();
      await t.runAsync(repo.iniciar);
      final p = Proyecto.nuevo(repo.modelo);
      await t.pumpWidget(
        MaterialApp(
          theme: temaHomeStyle(),
          home: ProyectoPage(repo: repo, proyecto: p),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Clóset o walk-in'));
      await t.tap(find.text('Clóset o walk-in'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Clóset en U'));
      await t.tap(find.text('Clóset en U'));
      await t.pumpAndSettle();
      expect(find.byType(PlantaCloset), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Alto de pared'), '90');
      await t.tap(find.text('Desplegar todo').last);
      await t.pump();
      await t.scrollUntilVisible(
        find.textContaining('las dos esquinas'),
        300,
        scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first,
      );
      expect(find.textContaining('Ocupa 114″ de pared'), findsOneWidget);
      await t.tap(find.text('Guardar'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(p.closets.single.altoMueble, 85);
      expect(p.producto, 'Closet');
      expect(repo.proyectos().single.closets.single.forma, 'U');
      expect(find.byType(PlantaCloset), findsOneWidget);
    });
  }

  testWidgets('Los lados distintos parten de una copia', (t) async {
    t.view.physicalSize = const Size(800, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Closet? r;
    await t.pumpWidget(
      MaterialApp(
        theme: temaHomeStyle(),
        home: Builder(
          builder: (c) => TextButton(onPressed: () async => r = await editarCloset(c, Closet.plantilla('U')), child: const Text('abrir')),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Los dos lados son iguales'));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(r!.simetrico, isFalse);
    r!.izquierdo.muebles.removeLast();
    expect(r!.derecho.muebles.length, 3);
  });

  test('Los PDF se generan con clóset', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final repo = Repositorio();
    await repo.iniciar();
    final p = Proyecto.nuevo(repo.modelo)..closets = [Closet.plantilla('U')];
    final cot = Cotizacion.calcular(repo.modelo, p);
    expect((await generarPdf(repo.modelo, cot, interno: false)).length, greaterThan(1000));
    expect((await generarPdf(repo.modelo, cot, interno: true)).length, greaterThan(1000));
  });
}
