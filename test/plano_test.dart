import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/datos/repositorio.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/closet.dart';
import 'package:precotizador_hs/plano/plano_page.dart';
import 'package:precotizador_hs/plano/propuesta.dart';
import 'package:precotizador_hs/plano/servicio.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _ejemplo() => jsonDecode(File('assets/plano/ejemplo.json').readAsStringSync());
final _modelo = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));

String _flujo(String texto, {String fin = 'end_turn'}) => [
  {
    'type': 'message_start',
    'message': {
      'usage': {'input_tokens': 10000, 'output_tokens': 1},
    },
  },
  {
    'type': 'content_block_delta',
    'index': 0,
    'delta': {'type': 'thinking_delta', 'thinking': 'no va en la respuesta'},
  },
  // Partido en dos para comprobar que se junta.
  for (final t in [texto.substring(0, texto.length ~/ 2), texto.substring(texto.length ~/ 2)])
    {
      'type': 'content_block_delta',
      'index': 1,
      'delta': {'type': 'text_delta', 'text': t},
    },
  {
    'type': 'message_delta',
    'delta': {'stop_reason': fin},
    'usage': {'output_tokens': 6000},
  },
  {'type': 'message_stop'},
].map((e) => 'event: ${e['type']}\ndata: ${jsonEncode(e)}\n\n').join();

void main() {
  test('El walk-in closet cuadra: 114 al fondo, 108 por lado y sin avisos', () {
    final p = Propuesta.fromJson(_ejemplo());
    final (col, ancho, largo) = p.colocar();
    expect((col.length, ancho, largo), (9, 114.0, 108.0));
    expect(p.avisos(), isEmpty);
    expect(p.medidasPorConfirmar, 10);
  });

  test('Avisa cuando las medidas no suman o los muebles se enciman', () {
    final p = Propuesta.fromJson(_ejemplo());
    p.largos[MuroPlano.fondo] = 114;
    for (final x in p.muebles.where((x) => x.muro == MuroPlano.fondo && x.tipo == TipoMueble.torre)) {
      x.ancho = 24;
    }
    expect(p.avisos().single, contains('Se pasan 6″'));
    p.muebles.firstWhere((x) => x.muro == MuroPlano.fondo).separacion = 0;
    expect(p.avisos(), contains('Los muebles 1 y 7 se enciman en la esquina.'));
    p.muebles.first.ocultoEnEsquina = 0;
    expect(p.avisos().join(), contains('puertas de 45″'));
  });

  test('El clóset pasa a la captura de clóset y conserva el precio al guardar y abrir', () {
    final p = Propuesta.fromJson(_ejemplo());
    final proyecto = p.aProyecto(_modelo);
    expect(proyecto.producto, 'Closet');
    expect(proyecto.acabado.color, 'Chardonnay de 3/4"');
    expect(proyecto.tramos, isEmpty);
    final c = proyecto.closets.single;
    expect((c.forma, c.alto, c.fondo, c.simetrico), ('U', 84.0, 21.0, true));
    expect((c.ocupado(PosicionLado.fondo), c.ocupado(PosicionLado.derecho)), (114.0, 108.0));
    expect(c.centro.muebles.map((x) => (x.tipo, x.ancho, x.cajones)), [
      (TipoMuebleCloset.cajones, 21.0, 3),
      (TipoMuebleCloset.tocador, 30.0, 2),
      (TipoMuebleCloset.cajones, 21.0, 3),
    ]);
    final a = Cotizacion.calcular(_modelo, proyecto).precio.subtotal;
    final b = Cotizacion.calcular(_modelo, Proyecto.fromJson(jsonDecode(jsonEncode(proyecto.toJson())))).precio.subtotal;
    expect(a, greaterThan(0));
    expect(b, a);
  });

  test('Un lado distinto no se toma como simétrico, y un vacío queda como hueco', () {
    final p = Propuesta.fromJson(_ejemplo());
    p.muebles.lastWhere((x) => x.muro == MuroPlano.derecho).ancho = 30;
    p.muebles.firstWhere((x) => x.muro == MuroPlano.fondo).separacion = 25;
    final c = p.closet()!;
    expect(c.simetrico, isFalse);
    expect(c.derecho.largo, 117);
    expect((c.centro.muebles.first.tipo, c.centro.muebles.first.ancho), (TipoMuebleCloset.hueco, 4.0));
  });

  test('En L con la esquina a la derecha se captura como L', () {
    final p = Propuesta.fromJson(_ejemplo());
    p.muebles.removeWhere((x) => x.muro == MuroPlano.izquierdo);
    p.muebles.firstWhere((x) => x.muro == MuroPlano.fondo).separacion = 0;
    final c = p.closet()!;
    expect((c.forma, c.izquierdo.largo, c.ocupado(PosicionLado.fondo)), ('L', 108.0, 93.0));
  });

  test('Lo que no cabe en la captura de clóset pasa como piezas a medida', () {
    final p = Propuesta.fromJson(_ejemplo());
    p.muebles.first.alto = 90;
    final proyecto = p.aProyecto(_modelo);
    expect(proyecto.closets, isEmpty);
    expect(proyecto.tramos.fold(0.0, (a, t) => a + t.cant), 9);
    expect(proyecto.tramos.first.anchoFrente, 24);
    expect(Cotizacion.calcular(_modelo, proyecto).precio.subtotal, greaterThan(0));
  });

  test('Un acabado que no está en la lista de precios no se usa', () {
    final j = _ejemplo();
    j['acabado']['color'] = 'Color inventado';
    expect(Propuesta.fromJson(j).acabadoDe(_modelo), isNull);
  });

  test('Guardar y leer la propuesta no pierde nada', () {
    final j = _ejemplo();
    expect(jsonDecode(jsonEncode(Propuesta.fromJson(j).toJson())), j);
  });

  test('Lee el flujo de la IA y calcula su costo', () {
    final r = leerFlujo(_flujo(jsonEncode(_ejemplo())));
    expect(r.propuesta.muebles.length, 9);
    expect(r.costoUsd, closeTo(0.16, 1e-9));
    expect(() => leerFlujo(_flujo('{}', fin: 'refusal')), throwsA(isA<ErrorPlano>()));
    expect(() => leerFlujo(''), throwsA(isA<ErrorPlano>().having((e) => e.codigo, 'codigo', 'incompleta')));
  });

  test('Muestra el mensaje del servicio cuando falta la clave', () async {
    final s = ServicioPlano(
      url: Uri.parse('https://prueba.local/api/propuesta'),
      cliente: MockClient((_) async => http.Response.bytes(utf8.encode('{"codigo":"sin_clave","mensaje":"Falta conectar la cuenta de la IA."}'), 503)),
    );
    await expectLater(s.pedir(modelo: _modelo, archivos: [], descripcion: ''), throwsA(isA<ErrorPlano>().having((e) => e.codigo, 'codigo', 'sin_clave')));
  });

  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets('Del ejemplo a la cotización, con una corrección, en ${size.width}', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final repo = Repositorio();
      await t.runAsync(repo.iniciar);
      Map<String, dynamic>? enviado;
      final corregida = _ejemplo()..['dudas'] = [];
      final servicio = ServicioPlano(
        url: Uri.parse('https://prueba.local/api/propuesta'),
        cliente: MockClient((r) async {
          enviado = jsonDecode(r.body);
          return http.Response.bytes(utf8.encode(_flujo(jsonEncode(corregida))), 200);
        }),
      );
      Proyecto? hecho;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => hecho = await Navigator.of(context).push<Proyecto>(
                MaterialPageRoute(
                  builder: (_) => PlanoPage(repo: repo, servicio: servicio),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await t.tap(find.text('abrir'));
      await t.pumpAndSettle();

      final ejemplo = find.text('Ver un ejemplo: walk-in closet en U');
      await t.scrollUntilVisible(ejemplo, 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(ejemplo);
      await t.pumpAndSettle();
      await t.runAsync(() async {
        await t.tap(ejemplo);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();

      final duda = find.text('84″');
      await t.scrollUntilVisible(duda, 300, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(duda);
      await t.pumpAndSettle();
      await t.tap(duda);
      await t.pumpAndSettle();
      final actualizar = find.text('Actualizar propuesta');
      await t.scrollUntilVisible(actualizar, 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(actualizar);
      await t.pumpAndSettle();
      await t.tap(actualizar);
      await t.pumpAndSettle();
      expect(enviado!['correcciones'], '- ¿Qué alto llevan los clósets? 84″');
      expect((enviado!['propuesta']['muebles'] as List).length, 9);

      final juntas = find.text('Confirmar alto 84″ en los 8');
      await t.scrollUntilVisible(juntas, 300, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(juntas);
      await t.pumpAndSettle();
      await t.tap(juntas);
      await t.pumpAndSettle();

      final pasar = find.text('Pasar a cotización');
      await t.scrollUntilVisible(pasar, 400, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(pasar);
      await t.pumpAndSettle();
      await t.tap(pasar);
      await t.pumpAndSettle();
      expect(find.text('Faltan por confirmar 2 medidas'), findsOneWidget);
      await t.tap(find.text('Pasar así'));
      await t.pumpAndSettle();
      expect(hecho?.closets.single.forma, 'U');
      expect(repo.proyectos().single.id, hecho!.id);
    });
  }
}
