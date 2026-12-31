// PDF del cliente: textos, datos que se guardan y pantalla previa.
// Con PDF_DIR=carpeta deja ahí los PDF de ejemplo para revisarlos (FOTO=imagen opcional).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/descripcion.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/calculo.dart';
import 'package:precotizador_hs/motor/closet.dart';
import 'package:precotizador_hs/motor/extras.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/motor/tramos.dart';
import 'package:precotizador_hs/ui/estilo.dart';
import 'package:precotizador_hs/ui/pdf.dart';
import 'package:precotizador_hs/ui/pdf_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));

Proyecto cocina() {
  final p = Proyecto.nuevo(m)
    ..cliente = 'Cliente de ejemplo'
    ..telefono = '(686) 000 0000'
    ..direccion = 'Calle Ejemplo #100, Col. Centro'
    ..folio = '100'
    ..muros = [
      Muro(
        nombre: 'Muro A',
        largo: 126,
        derecha: Punta(tipo: TipoPunta.esquinero),
        tarja: 36,
        cajoneras: 1,
        altoSuperior: 36,
        barra: Barra(derecha: false, fondo: 12, largo: 58),
      ),
      Muro(
        nombre: 'Muro B',
        largo: 96,
        izquierda: Punta(tipo: TipoPunta.esquinaOtroMuro),
        estufa: 'piso',
        altoSuperior: 36,
      ),
    ];
  aplicarPaquete(m, p, paquetes(m).first);
  p.cubierta.tipo = 'solidaBlanca';
  p.extras.lista.add(ExtraLista(id: 'ledAngular'));
  return p;
}

Proyecto closet() => Proyecto.nuevo(m)
  ..cliente = 'Cliente de ejemplo'
  ..producto = 'Closet'
  ..esCotizacion = true
  ..closets = [Closet.plantilla('U')];

Proyecto tv() => Proyecto.nuevo(m)
  ..cliente = 'Cliente de ejemplo'
  ..producto = 'C. Entretenimiento'
  ..incluirInstalacion = false
  ..descuento = 1500
  ..acabado = Acabado(linea: 'MDF HG', marca: 'GIZIR', color: '6010 White de 3/4"')
  ..tramos = [
    Tramo(tipo: TipoTramo.especial, tipoGab: 'B', nombre: 'Mueble bajo (TV, buró)', largoPulg: 72, alto: 20, fondo: 18, puertas: 4, entrepanos: 1),
    Tramo(tipo: TipoTramo.repisa, clave: claveMensula, largoPulg: 36, fondo: 12, espesorMensula: 3, cant: 2),
  ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String desc(Proyecto p) => descripcionAutomatica(m, Cotizacion.calcular(m, p));
  String no(Proyecto p) => noIncluyeAutomatico(m, Cotizacion.calcular(m, p));

  test('Descripción general, sin medidas ni códigos', () {
    final c = desc(cocina());
    expect(c, startsWith('Muebles de cocina en “L” con barra, con Melamina Exterior'));
    expect(c, contains('superiores en Blanca'));
    expect(c, contains('Melamina Interior en color Blanco 5/8” de espesor'));
    expect(c, contains('bisagras en cierre sencillo'));
    expect(c, isNot(contains('126')));
    expect(no(cocina()), 'No incluye tarja, llave ni electrodomésticos.');

    final k = desc(closet());
    expect(k, startsWith('Closet en “U” con '));
    expect(k, contains('tubos para colgar'));
    expect(no(closet()), 'No incluye espejo ni iluminación.');

    final t = desc(tv());
    expect(t, startsWith('Mueble de TV con mueble bajo'));
    expect(t, contains('en alto brillo'));
    expect(t, contains('push to open'));
    expect(t, contains('2 ménsulas'));
    expect(no(tv()), 'No incluye TV ni instalación.');
  });

  test('Lo que ya se cobra no sale como "no incluye"', () {
    final p = cocina()
      ..accesorios = [AccesorioElegido('Tarja', 'X', 100), AccesorioElegido('Llave mezcladora', 'Y', 100), AccesorioElegido('Campana', 'Z', 100)]
      ..cubierta.tipo = 'ninguna';
    expect(no(p), 'No incluye cubierta ni otros electrodomésticos.');
    expect(desc(p), contains('tarja, llave mezcladora y campana'));
    // Cubierta a costo de proveedor: va dentro de los muebles.
    p.cubierta
      ..tipo = 'cuarzoBlanco'
      ..modo = 'proveedorCosto'
      ..importeProveedor = 20000;
    expect(no(p), isNot(contains('cubierta')));
    expect(desc(p), contains('cubierta de Cuarzo Carrara'));
  });

  test('Los pagos van en pesos cerrados y suman el total', () {
    for (final t in [135504.36, 86000.0, 14207.4, 99999.5, 33.33]) {
      final x = pagosRedondos(t, [0.6, 0.3, 0.1]);
      expect(x.fold(0.0, (a, b) => a + b), t.roundToDouble());
      expect(x.every((v) => v == v.roundToDouble()), isTrue);
    }
    expect(pagosRedondos(86000, [0.6, 0.3, 0.1]), [51600, 25800, 8600]);
  });

  test('Se guardan los datos del PDF, y una cotización vieja abre sin ellos', () {
    final p = cocina()
      ..metodoPago = 'Efectivo'
      ..requiereFactura = true
      ..descripcion = 'A mano'
      ..noIncluye = '';
    final q = Proyecto.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(q.toJson(), p.toJson());
    final cot = Cotizacion.calcular(m, q);
    expect(descripcionPdf(m, cot), 'A mano');
    expect(noIncluyePdf(m, cot), '');
    final viejo = p.toJson()
      ..removeWhere(
        (k, _) => const {'telefono', 'direccion', 'folio', 'metodoPago', 'requiereFactura', 'esCotizacion', 'descripcion', 'noIncluye'}.contains(k),
      );
    final v = Proyecto.fromJson(jsonDecode(jsonEncode(viejo)));
    expect(v.descripcion, isNull);
    expect(v.metodoPago, 'Por definir');
    expect(Cotizacion.calcular(m, v).precio.total, cot.precio.total);
  });

  test('La foto se guarda aparte y se limpia al borrar la cotización', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final r = Repositorio();
    await r.iniciar();
    final p = cocina();
    await r.guardar(p);
    await r.guardarFoto(p.id, Uint8List.fromList([1, 2, 3]));
    await r.iniciar();
    expect(r.foto(p.id), [1, 2, 3]);
    await r.borrar(p.id);
    expect(r.foto(p.id), isNotNull); // todavía se puede deshacer
    await r.iniciar();
    expect(r.foto(p.id), isNull);
  });

  test('Nombre del archivo', () {
    expect(nombrePdf(cocina()..cliente = 'Ana/Luz', interno: false), 'Precotizacion Ana Luz - Cocina.pdf');
    expect(nombrePdf(closet()..cliente = '', interno: false), 'Cotizacion - Closet.pdf');
  });

  testWidgets('La foto se reduce y el PDF sale en una hoja', (t) async {
    await t.runAsync(() async {
      final grande = img.encodePng(img.fill(img.Image(width: 2000, height: 1000), color: img.ColorRgb8(200, 180, 150)));
      final chica = img.decodeJpg(await prepararFoto(grande))!;
      expect([chica.width, chica.height], [1100, 550]);
      final ruta = Platform.environment['FOTO'];
      final foto = await prepararFoto(ruta == null ? grande : File(ruta).readAsBytesSync());
      final dir = Platform.environment['PDF_DIR'];
      for (final (n, p, f) in [
        ('cocina', cocina(), foto),
        ('closet', closet(), null),
        ('tv', tv(), null),
        (
          'llena',
          cocina()..extras.lista.addAll([ExtraLista(id: 'pvc', cant: 3), ExtraLista(id: 'acero', cant: 5), ExtraLista(id: 'lambrinPz', cant: 2)]),
          foto,
        ),
        ('raro', cocina()..descripcion = 'Emoji 😀 y ″ ☎ texto', null),
      ]) {
        final b = await generarPdf(m, Cotizacion.calcular(m, p), interno: false, foto: f);
        if (dir != null) File('$dir/$n.pdf').writeAsBytesSync(b);
        expect(RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(b)).length, lessThanOrEqualTo(1), reason: n);
      }
    });
  });

  testWidgets('Pantalla previa: se edita la descripción y se regresa a la automática', (t) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    for (final ancho in [390.0, 1200.0]) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(ancho, 2400);
      addTearDown(t.view.reset);
      final r = Repositorio();
      await t.runAsync(r.iniciar);
      final p = cocina();
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: temaHomeStyle(),
          home: PdfPage(repo: r, proyecto: p),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, desc(p)), 'Mi texto');
      await t.pumpAndSettle();
      expect(p.descripcion, 'Mi texto');
      await t.tap(find.text('Usar el automático'));
      await t.pumpAndSettle();
      expect(p.descripcion, isNull);
      expect(find.widgetWithText(TextField, desc(p)), findsOneWidget);
      expect(r.proyectos().firstWhere((x) => x.id == p.id).descripcion, isNull);
    }
  });
}
