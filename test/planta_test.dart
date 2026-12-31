import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/prompt.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/motor/planta.dart';
import 'package:precotizador_hs/motor/tramos.dart';
import 'package:precotizador_hs/ui/estilo.dart';
import 'package:precotizador_hs/ui/planta.dart';
import 'package:precotizador_hs/ui/proyecto_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Punta esq() => Punta(tipo: TipoPunta.esquinero);
Punta otra() => Punta(tipo: TipoPunta.esquinaOtroMuro);

List<Muro> cocinaU() => [
  Muro(nombre: 'Muro A', largo: 100, derecha: esq(), altoSuperior: 36),
  Muro(nombre: 'Muro B', largo: 140, izquierda: otra(), derecha: esq(), tarja: 36, cajoneras: 1, altoSuperior: 36),
  Muro(nombre: 'Muro C', largo: 110, izquierda: otra(), estufa: 'piso', altoSuperior: 36, sinSuperior: 30),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Repositorio repo;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    repo = Repositorio();
    await repo.iniciar();
  });

  test('En U, el muro de en medio va al fondo y las paredes se tocan en las esquinas', () {
    final pl = PlantaCocina(repo.modelo, cocinaU(), []);
    final [a, b, c] = pl.muros;
    expect([a.rumbo, b.rumbo, c.rumbo], [3, 0, 1]);
    expect(b.origen, Offset.zero);
    expect(a.punto(100, 0), b.punto(0, 0));
    expect(c.punto(0, 0), b.punto(140, 0));
    expect(a.punto(0, 0), const Offset(0, 100)); // baja hacia el cuarto
    expect(c.punto(110, 0), const Offset(140, 110));
    expect(a.punto(50, 24).dx, 24); // los muebles quedan adentro
    expect(c.punto(50, 24).dx, 116);
    expect(pl.avisos, isEmpty);
    // Cada esquinero se dibuja una vez, en el muro que lo cobra.
    expect([for (final x in pl.muros) x.geo.cajas.where((z) => z.clase == 'esquinero').length], [1, 1, 0]);
    expect(pl.muros.expand((x) => x.geo.cajas).where((z) => z.clase == 'esquina'), isEmpty);
  });

  test('Se une aunque la esquina esté del lado izquierdo, y avisa lo que no cuadra', () {
    final pl = PlantaCocina(repo.modelo, [Muro(nombre: 'Muro A', largo: 120, izquierda: esq()), Muro(nombre: 'Muro B', largo: 90, derecha: otra())], []);
    expect(pl.muros.last.rumbo, 3);
    expect(pl.muros.last.punto(90, 0), Offset.zero);
    expect(pl.avisos, isEmpty);

    List<String> avisos(List<Muro> x) => PlantaCocina(repo.modelo, x, []).avisos;
    expect(avisos([Muro(nombre: 'Muro A', largo: 120, derecha: esq()), Muro(nombre: 'Muro B', largo: 90)]).single, contains('marca la esquina en los dos'));
    expect(avisos([Muro(nombre: 'Muro A', largo: 120, derecha: esq()), Muro(nombre: 'Muro B', largo: 90, izquierda: esq())]).single, contains('solo en uno'));
    expect(avisos([Muro(nombre: 'Muro A', largo: 120), Muro(nombre: 'Muro B', largo: 90)]).single, contains('se dibuja aparte'));
    expect(avisos([Muro(nombre: 'Muro A')]).single, contains('falta su medida'));
    final angosta = cocinaU()..[1].largo = 40;
    expect(avisos(angosta).any((a) => a.contains('se enciman')), isTrue);
  });

  test('De frente: a la distancia capturada, mirando al otro muro', () {
    final xs = [Muro(nombre: 'Muro A', largo: 120), Muro(nombre: 'Muro B', largo: 100, union: UnionMuro.enfrente, separacion: 110)];
    final pl = PlantaCocina(repo.modelo, xs, []);
    expect(pl.muros.last.rumbo, 2);
    expect(pl.muros.last.origen, const Offset(120, 110));
    expect(pl.muros.last.punto(0, 24).dy, 86);
    expect(pl.distancias.single.$4, isFalse);
  });

  test('Los muebles caben sin encimarse y suman la medida del muro', () {
    final m = repo.modelo;
    final x = cocinaU()[1];
    for (final pos in <Map<String, double>>[
      {},
      {'tarja': 40},
      {'tarja': 500, 'cajoneras': 0},
      {'tarja': 50, 'cajoneras': 50},
    ]) {
      x.posiciones = pos;
      for (final fila in [filaAbajo(m, x), filaArriba(m, x)]) {
        var u = 0.0;
        for (final y in fila) {
          expect(y.ini, closeTo(u, .001), reason: '$pos');
          u = y.fin;
        }
        expect(u, closeTo(x.largo, .001));
      }
      final neto = filaAbajo(m, x).where((y) => !y.dePunta && y.clase == 'inferior').fold(0.0, (a, y) => a + y.ancho);
      expect(neto, closeTo(x.netoInferior(m), .001));
    }
    x.posiciones = {'tarja': 45};
    expect(filaAbajo(m, x).firstWhere((y) => y.clave == 'tarja').ini, 45);
  });

  test('Acomodar no cambia el precio y se guarda con la cotización', () {
    final m = repo.modelo;
    final p = Proyecto.nuevo(m)
      ..muros = cocinaU()
      ..tramos = [Tramo(tipo: TipoTramo.isla, nombre: 'Isla', largoPulg: 60, fondo: 24)];
    final antes = Cotizacion.calcular(m, p).precio.total;
    p.muros[1].posiciones = {'tarja': 45};
    p.muros[2].union = UnionMuro.enfrente;
    p.muros[2].separacion = 100;
    p.giroPlanta = 3;
    p.tramos.first
      ..plantaX = 10
      ..plantaY = 80
      ..plantaGirado = true;
    final q = p.duplicado();
    expect(Cotizacion.calcular(m, q).precio.total, antes);
    expect(q.muros[1].posiciones, {'tarja': 45.0});
    expect((q.muros[2].union, q.muros[2].separacion, q.giroPlanta), (UnionMuro.enfrente, 100.0, 3));
    expect((q.tramos.first.plantaX, q.tramos.first.plantaY, q.tramos.first.plantaGirado), (10.0, 80.0, true));
    q.muros[1].posiciones['tarja'] = 60; // la copia es independiente
    expect(p.muros[1].posiciones['tarja'], 45);
  });

  test('El prompt lleva muros, medidas, orden y acabados, sin precios ni cliente', () {
    final m = repo.modelo;
    final p = Proyecto.nuevo(m)
      ..nombre = 'Casa Pérez'
      ..cliente = 'Juan Pérez'
      ..direccion = 'Calle Uno 100'
      ..telefono = '686 000'
      ..muros = cocinaU()
      ..tramos = [Tramo(tipo: TipoTramo.isla, nombre: 'Isla', largoPulg: 60, fondo: 24)];
    aplicarPaquete(m, p, paquetes(m).firstWhere((k) => k.id == 'oro'));
    final t = promptImagen(m, p);
    for (final s in [
      'Muro A (a la izquierda), 100″',
      'Muro B (al fondo',
      'Muro C (a la derecha), 110″',
      'gabinete con tarja y llave de 36″',
      'estufa de piso de 30″',
      'espacio libre para campana',
      'Isla: 60″ de largo',
      'Arauco',
      'Formaica',
    ]) {
      expect(t.toLowerCase(), contains(s.toLowerCase()));
    }
    for (final s in ['Pérez', 'Calle Uno', '686', r'$', 'null']) {
      expect(t, isNot(contains(s)));
    }
  });

  test('Lo que sobra de 3″ o menos es ajuste, no un gabinete', () {
    final m = repo.modelo;
    final p = Proyecto.nuevo(m)..muros = [Muro(nombre: 'Muro A', largo: 66.7, tarja: 36, estufa: 'parrilla')];
    final abajo = promptImagen(m, p).split('\n').firstWhere((x) => x.startsWith('- Abajo'));
    expect(abajo, contains('tira de ajuste lisa de 0.7″'));
    expect(abajo, isNot(contains('gabinetes con puertas')));
  });

  for (final ancho in [1366.0, 390.0]) {
    testWidgets('Plano después de los muros y prompt debajo del reporte interno $ancho', (t) async {
      String? copiado;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copiado = (c.arguments as Map)['text'];
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(ancho, 7000);
      addTearDown(t.view.reset);
      final p = Proyecto.nuevo(repo.modelo)
        ..muros = cocinaU()
        ..tramos = [Tramo(tipo: TipoTramo.isla, nombre: 'Isla', largoPulg: 60, fondo: 24)];
      await t.pumpWidget(
        MaterialApp(
          theme: temaHomeStyle(),
          home: ProyectoPage(repo: repo, proyecto: p),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(PlantaCompleta), findsOneWidget);
      expect(t.getTopLeft(find.text('Vista de planta')).dy, greaterThan(t.getBottomLeft(find.text('Agregar muro')).dy));

      await t.tap(find.text('Acomodar'));
      await t.pumpAndSettle();
      final tarja = find.textContaining('Tarja: a ');
      final antes = t.widget<Text>(tarja).data;
      final barra = find.descendant(
        of: find.ancestor(of: tarja, matching: find.byType(Column)).first,
        matching: find.byType(Slider),
      );
      await t.drag(barra, Offset(ancho * .35, 0));
      await t.pumpAndSettle();
      expect(t.widget<Text>(tarja).data, isNot(antes));
      expect(p.muros[1].posiciones, contains('tarja'));

      await t.tap(find.text('Ver en grande'));
      await t.pumpAndSettle();
      expect(find.byType(PlantaPage), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();

      if (ancho < 1100) {
        t.view.physicalSize = Size(ancho, 1400);
        await t.pumpAndSettle();
        await t.tap(find.text('Ver resumen'));
        await t.pumpAndSettle();
      }
      final boton = find.text('Prompt para imagen');
      await t.ensureVisible(boton);
      await t.pumpAndSettle();
      expect(t.getTopLeft(boton).dy, greaterThan(t.getBottomLeft(find.text('Reporte interno')).dy));
      await t.tap(boton);
      await t.pumpAndSettle();
      expect(copiado, promptImagen(repo.modelo, p));
      expect(find.textContaining('Ya está copiado'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
