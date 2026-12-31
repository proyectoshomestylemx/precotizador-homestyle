// Genera las imágenes del instructivo (assets/ayuda) desde las pantallas reales.
//   flutter test herramientas/capturas_test.dart
// Corre de nuevo este archivo cuando cambie una pantalla que salga en el instructivo.
import 'dart:io';
import 'dart:ui' show Canvas, ImageByteFormat, Paint, PictureRecorder;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/motor/tramos.dart';
import 'package:precotizador_hs/ui/barra.dart';
import 'package:precotizador_hs/ui/estilo.dart';
import 'package:precotizador_hs/ui/inicio.dart';
import 'package:precotizador_hs/ui/muro_dialog.dart';
import 'package:precotizador_hs/ui/pdf_page.dart';
import 'package:precotizador_hs/ui/proyecto_page.dart';
import 'package:precotizador_hs/ui/repisas.dart';
import 'package:precotizador_hs/ui/resumen.dart';
import 'package:precotizador_hs/ui/tramo_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fuentes() async {
  // <flutter>/bin/cache/dart-sdk/bin/dart(.exe) → <flutter>/bin/cache
  final cache = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final dir = '$cache/bin/cache/artifacts/material_fonts';
  Future<ByteData> leer(String f) async => ByteData.sublistView(File('$dir/$f').readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    roboto.addFont(leer(f));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(leer('MaterialIcons-Regular.otf'))).load();
}

final _raiz = GlobalKey();

/// El tema de la app, con Roboto en los botones (en las pruebas no hay tipografía del sistema).
ThemeData _tema() {
  final x = temaHomeStyle();
  ButtonStyle con(ButtonStyle? s) => s!.copyWith(textStyle: WidgetStatePropertyAll(s.textStyle!.resolve({})!.copyWith(fontFamily: 'Roboto')));
  return x.copyWith(
    filledButtonTheme: FilledButtonThemeData(style: con(x.filledButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: con(x.textButtonTheme.style)),
  );
}

void main() {
  testWidgets('Capturas del instructivo', (t) async {
    await t.runAsync(_fuentes);
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(400 * 2, 6000 * 2);
    final repo = Repositorio();
    await t.runAsync(repo.iniciar);
    final m = repo.modelo;

    Proyecto cocina(String nombre, String cliente, String nivel, double a, double b) {
      final p = Proyecto.nuevo(m)
        ..nombre = nombre
        ..cliente = cliente
        ..muros = [
          Muro(
            nombre: 'Muro A',
            largo: a,
            derecha: Punta(tipo: TipoPunta.esquinero),
            tarja: 36,
            cajoneras: 1,
            altoSuperior: 36,
          ),
          Muro(
            nombre: 'Muro B',
            largo: b,
            izquierda: Punta(tipo: TipoPunta.esquinaOtroMuro),
            estufa: 'piso',
            altoSuperior: 36,
            repisas: [RepisaMuro()],
          ),
        ];
      aplicarPaquete(m, p, paquetes(m).firstWhere((k) => k.id == nivel));
      return p;
    }

    final p = cocina('Cocina en L', 'Cliente de ejemplo', 'platino', 126, 96)..fecha = DateTime(2026, 12, 22);
    final otro = Proyecto.nuevo(m)
      ..id = '2'
      ..nombre = 'Ménsulas sala'
      ..cliente = 'Otro cliente'
      ..producto = 'Mueble'
      ..fecha = DateTime(2026, 12, 15)
      ..tramos = [Tramo(tipo: TipoTramo.repisa, clave: claveMensula, largoPulg: 48, fondo: 12, espesorMensula: 3, cant: 3)];

    Future<void> ver(Widget w) async {
      await t.pumpWidget(
        RepaintBoundary(
          key: _raiz,
          child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: _tema(), home: w),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<void> desplegar() async {
      await t.tap(find.text('Desplegar todo').last);
      await t.pumpAndSettle();
    }

    /// Recorta de la pantalla el área que cubren los widgets dados.
    Future<void> foto(String nombre, List<Finder> partes, {double margen = 10}) async {
      var r = t.getRect(partes.first.first);
      for (final f in partes.skip(1)) {
        r = r.expandToInclude(t.getRect(f.first));
      }
      r = Rect.fromLTRB(0, (r.top - margen).clamp(0, 1e9), t.view.physicalSize.width / 2, r.bottom + margen);
      await t.runAsync(() async {
        final img = await t.renderObject<RenderRepaintBoundary>(find.byKey(_raiz)).toImage(pixelRatio: 2);
        final rec = PictureRecorder();
        final destino = Rect.fromLTWH(0, 0, r.width * 2, r.height * 2);
        Canvas(rec).drawImageRect(img, Rect.fromLTRB(r.left * 2, r.top * 2, r.right * 2, r.bottom * 2), destino, Paint());
        final out = await rec.endRecording().toImage(destino.width.round(), destino.height.round());
        final png = await out.toByteData(format: ImageByteFormat.png);
        File('assets/ayuda/$nombre.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    await t.runAsync(() async {
      await repo.guardar(p);
      await repo.guardar(otro);
    });
    t.view.physicalSize = const Size(400 * 2, 640 * 2);
    await ver(InicioPage(repo: repo));
    await foto('inicio', [find.byType(InicioPage)], margen: 0);

    t.view.physicalSize = const Size(400 * 2, 6000 * 2);
    await ver(ProyectoPage(repo: repo, proyecto: Proyecto.nuevo(m)));
    Finder junto(String texto, Type tipo) => find.ancestor(of: find.text(texto), matching: find.byType(tipo));
    await foto('forma', [find.text('Cocina: ¿qué forma tiene?'), find.text('En U (3 muros)')], margen: 14);
    await desplegar();
    await foto('sueltos', [find.text('Isla, torres y muebles sueltos'), find.text('Maletero')], margen: 14);

    await ver(ProyectoPage(repo: repo, proyecto: p));
    await foto('modo', [find.text('Cocina en L'), find.byType(SegmentedButton<String>)]);
    await foto('nivel', [find.byType(TarjetaOpcion).first, find.byType(TarjetaOpcion).last]);
    await foto('muro', [find.byType(CintaMuro).at(1)]);
    await foto('gabineteria', [junto('Gabinetería', Paso)], margen: 4);
    await desplegar();
    await foto('cubierta', [junto('Se cobra aparte de los muebles. Superficie sólida, cuarzo y granito llevan un margen extra.', Paso)], margen: 4);
    await foto('extras', [junto('Extras y accesorios', Paso)], margen: 4);

    await ver(
      Scaffold(
        body: SingleChildScrollView(
          child: ResumenPanel(
            modelo: m,
            cot: Cotizacion.calcular(m, p),
            onPdfCliente: () {},
            onPdfInterno: () {},
            onDesglose: () {},
            onPrompt: () {},
            onIva: (_) {},
          ),
        ),
      ),
    );
    await foto('precio', [find.text('PRECIO DE LISTA ANTES DE IVA'), find.text('Total')], margen: 14);
    await foto('botones', [junto('Precotización PDF para cliente', FilledButton), find.text('Prompt para imagen')], margen: 24);

    // Datos del PDF.
    p
      ..telefono = '(686) 000 0000'
      ..direccion = 'Calle Ejemplo #100'
      ..folio = '100';
    await ver(PdfPage(repo: repo, proyecto: p));
    await foto('pdf_datos', [junto('Datos del cliente', Paso), junto('Descripción', Paso)], margen: 4);

    // Editor de un muro.
    for (final (muro, partes) in [
      (
        p.muros.first,
        {
          'abajo': [find.text('Abajo'), find.text('Cajoneras'), junto('Cajones', InputDecorator), junto('Tarja', InputDecorator)],
        },
      ),
      (
        p.muros.last,
        {
          'puntas': [find.text('¿Qué hay en cada punta?'), junto('Arriba en esa punta', InputDecorator).last],
          'repisas': [find.byType(TarjetaRepisa)],
        },
      ),
      (
        Muro(
          nombre: 'Muro A',
          largo: 132,
          derecha: Punta(tipo: TipoPunta.esquinero, arriba: ArribaPunta.corrido),
          altoSuperior: 36,
          barra: Barra(derecha: false, largo: 72, tarja: 36, segundoNivel: true),
        ),
        {
          'esquinero': [find.text('Medida total, de pared a pared'), junto('Arriba en esa punta', InputDecorator).last],
          'barra': [find.text('Este muro lleva barra'), junto('Fondo del desayunador', TextField)],
        },
      ),
    ]) {
      await ver(const Scaffold());
      editarMuro(t.element(find.byType(Scaffold)), m, muro, p.acabado, rapido: true);
      await t.pumpAndSettle();
      if (muro == p.muros.first) await foto('secciones', [find.text('Medida total, de pared a pared'), find.text('Estándares que se usan')], margen: 22);
      await desplegar();
      for (final e in partes.entries) {
        await foto(e.key, e.value, margen: e.key == 'repisas' ? 6 : 16);
      }
    }

    // Isla y torre de refrigerador.
    for (final (nombre, tramo, fin) in [
      ('isla', Tramo(tipo: TipoTramo.isla, nombre: 'Isla', largoPulg: 84, parrilla: 30, segundoNivel: true).estandar(), 'Fondo del desayunador'),
      ('refri', Tramo(tipo: TipoTramo.refri, nombre: 'Torre de refrigerador', largoPulg: 36, alto: 90), 'Costados'),
    ]) {
      await ver(const Scaffold());
      editarTramo(t.element(find.byType(Scaffold)), m, tramo, p.acabado);
      await t.pumpAndSettle();
      await foto(nombre, [nombre == 'isla' ? find.byType(CintaIsla) : find.byType(DibujoRefri), junto(fin, InputDecorator)], margen: 16);
    }

    if (Platform.environment['REVISION'] == null) return;
    // Solo para revisar a ojo: las cuatro formas, por los dos lados.
    var i = 0;
    for (final f in FormaBarra.values) {
      for (final der in [false, true]) {
        await ver(
          Scaffold(
            body: Column(
              children: [
                for (final fondo in [24.0, 12.0])
                  for (final esq in [false, true])
                    PlantaMuro(
                      modelo: m,
                      muro: Muro(
                        nombre: 'Muro ${f.name}',
                        largo: 150,
                        altoSuperior: 36,
                        izquierda: Punta(tipo: der ? TipoPunta.esquinero : TipoPunta.nada),
                        derecha: Punta(tipo: der ? TipoPunta.nada : TipoPunta.hueco),
                        barra: Barra(forma: f, derecha: der, fondo: fondo, largo: 70, largoVuelta: 80, esquinero: esq, segundoNivel: esq),
                      ),
                    ),
              ],
            ),
          ),
        );
        await foto('zz${i++}', [find.byType(PlantaMuro).first, find.byType(PlantaMuro).last]);
      }
    }
  });
}
