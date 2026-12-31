import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/motor/tramos.dart';
import 'package:precotizador_hs/ui/estilo.dart';
import 'package:precotizador_hs/ui/muro_dialog.dart';
import 'package:precotizador_hs/ui/proyecto_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Repositorio repo;

  Future<Proyecto> abrir(WidgetTester t, double ancho) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(ancho, 5000);
    addTearDown(t.view.reset);
    repo = Repositorio();
    await t.runAsync(repo.iniciar);
    final p = Proyecto.nuevo(repo.modelo)
      ..muros = [Muro(nombre: 'Muro A', largo: 132, altoSuperior: 36, tarja: 36, barra: Barra(largo: 58)), Muro(nombre: 'Muro B', largo: 96, altoSuperior: 36)];
    await t.pumpWidget(
      MaterialApp(
        theme: temaHomeStyle(),
        home: ProyectoPage(repo: repo, proyecto: p),
      ),
    );
    await t.pumpAndSettle();
    return p;
  }

  Future<void> tocar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  for (final ancho in [1366.0, 390.0]) {
    testWidgets('Dentro del muro cada punto se esconde y conserva lo capturado $ancho', (t) async {
      final p = await abrir(t, ancho);
      await tocar(t, find.text('Muro A').first);
      final largo = find.widgetWithText(TextField, 'Largo total');
      expect(largo, findsOneWidget);
      expect(find.text('Tarja'), findsNothing); // los demás puntos empiezan escondidos
      expect(find.textContaining('Tarja de 36″'), findsOneWidget); // pero dicen lo que llevan

      await t.enterText(largo, '140');
      await tocar(t, find.text('Medida total, de pared a pared'));
      expect(largo, findsNothing);
      expect(find.text('Medida total, de pared a pared'), findsOneWidget);
      expect(find.text('140″'), findsOneWidget);
      await tocar(t, find.text('Medida total, de pared a pared'));
      expect(t.widget<TextField>(largo).controller!.text, '140');

      await tocar(t, find.text('Desplegar todo').last);
      await t.scrollUntilVisible(
        find.text('Tarja'),
        200,
        scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first,
      );
      expect(find.text('Tarja'), findsOneWidget);
      await t.scrollUntilVisible(
        find.descendant(of: find.byType(ListView).last, matching: find.text('Esconder todo')),
        -200,
        scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first,
      );
      await tocar(t, find.text('Esconder todo').last);
      expect(largo, findsNothing);
      await tocar(t, find.text('Guardar'));
      expect(p.muros.first.largo, 140);
      expect(p.muros.first.barra!.largo, 58);
      expect(t.takeException(), isNull);
    });

    testWidgets('Los pasos se esconden y el aviso de medida se ve siempre $ancho', (t) async {
      final p = await abrir(t, ancho);
      final antes = Cotizacion.calcular(repo.modelo, p).precio.subtotal;
      await tocar(t, find.text('Espacio y muebles'));
      expect(find.byType(CintaMuro), findsNothing);
      await tocar(t, find.text('Espacio')); // el botón de arriba lo vuelve a abrir
      expect(find.byType(CintaMuro), findsNWidgets(2));
      await tocar(t, find.byTooltip('Esconder dibujo').first);
      expect(find.byType(CintaMuro), findsOneWidget);
      await tocar(t, find.text('Esconder todo'));
      expect(find.byType(Seccion), findsNothing);
      await tocar(t, find.text('Desplegar todo'));
      expect(find.byType(CintaMuro), findsNWidgets(2));
      expect(Cotizacion.calcular(repo.modelo, p).precio.subtotal, antes);

      await tocar(t, find.text('Muro B').first);
      await tocar(t, find.text('Esconder todo').last);
      expect(find.text('Ya está en Muro A'), findsOneWidget);
      await tocar(t, find.text('Medida total, de pared a pared'));
      await t.enterText(find.widgetWithText(TextField, 'Largo total'), '0');
      await tocar(t, find.text('Medida total, de pared a pared'));
      expect(find.textContaining('falta la medida total'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('La barra del muro no se vuelve a pedir y se avisa si está suelta', (t) async {
    final p = await abrir(t, 1366);
    await tocar(t, find.text('Isla, torres y muebles sueltos'));
    expect(find.textContaining('ya está considerada en Muro A'), findsOneWidget);

    expect(p.avisosBarra(repo.modelo), isEmpty);
    p.tramos.add(Tramo(tipo: TipoTramo.isla, nombre: 'Isla', largoPulg: 60));
    expect(p.avisosBarra(repo.modelo), isEmpty); // la isla va aparte
    p.tramos.add(Tramo(tipo: TipoTramo.isla, nombre: 'Barra', largoPulg: 58));
    expect(Cotizacion.calcular(repo.modelo, p).avisosMuros.where((a) => a.contains('dos veces')), hasLength(1));
  });

  testWidgets('Al apagar la medida automática, la barra ya viene en la cubierta', (t) async {
    final p = await abrir(t, 1366);
    p.cubierta.tipo = repo.modelo.extraLista('cubiertas').first['id'] as String;
    await tocar(t, find.text('Esconder todo'));
    await tocar(t, find.text('Desplegar todo'));
    final medidos = [for (final x in p.tramosCubierta(repo.modelo)) (x.nombre, x.largo, x.fondo)];
    final antes = Cotizacion.calcular(repo.modelo, p).precioCubierta;
    await tocar(t, find.text('Medida automática'));
    expect(p.cubierta.automatica, isFalse);
    expect([for (final x in p.cubierta.tramos) (x.nombre, x.largo, x.fondo)], medidos);
    expect(p.cubierta.tramos.where((x) => x.nombre.contains('barra')), hasLength(1));
    expect(Cotizacion.calcular(repo.modelo, p).precioCubierta, closeTo(antes, .01));
  });
}
