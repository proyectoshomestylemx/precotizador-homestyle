import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/closet.dart';
import 'package:precotizador_hs/motor/tramos.dart';

void main() {
  final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
  Proyecto con(Closet c) => Proyecto.nuevo(m)..closets = [c];

  // Walk-in closet en U del croquis: fondo 21, 21, 30, 21, 21 y laterales 45, 42, 21.
  test('Medidas y piezas del walk-in en U', () {
    final c = Closet.plantilla('U');
    expect(c.ocupado(PosicionLado.fondo), 114);
    expect(c.ocupado(PosicionLado.izquierdo), 108);
    expect(c.anchoVista(PosicionLado.izquierdo, 0), 24);
    expect(c.puertasDe(PosicionLado.izquierdo, 0), 1);
    expect(c.puertasDe(PosicionLado.izquierdo, 1), 2);
    // Dos puntas libres y los dos lados del tocador.
    expect(c.costados, 4);
    final t = c.tramos();
    expect(t.where((x) => x.tipo == TipoTramo.especial && x.tipoGab == 'BP').length, 8);
    expect(t.firstWhere((x) => x.nombre.endsWith('costados')).cant, 4);
    // 87 a la vista por lateral, 42 de torres al fondo y 21 por costado de punta = 258″ → 3 tiras.
    expect(c.largoTorresVista, 258);
    expect(t.firstWhere((x) => x.nombre.endsWith('remate')).cant, 3);
  });

  test('Cuesta lo mismo que capturarlo mueble por mueble, menos el frente tapado y más los tubos', () {
    Tramo torre(double a, int pu, int caj, int ent) =>
        Tramo(tipo: TipoTramo.especial, tipoGab: 'BP', largoPulg: a, alto: 84, fondo: 21, puertas: pu, cajoneras: caj, entrepanos: ent, cant: 2);
    final suelto = Proyecto.nuevo(m)
      ..tramos = [
        torre(45, 1, 0, 1),
        torre(42, 2, 0, 1),
        torre(21, 1, 0, 5),
        torre(21, 1, 3, 3),
        Tramo(tipo: TipoTramo.especial, tipoGab: 'W', largoPulg: 30, alto: 6, fondo: 21, puertas: 0, cajoneras: 2, entrepanos: 0),
        Tramo(tipo: TipoTramo.repisa, clave: claveRepisa, largoPulg: 30, fondo: 21),
        Tramo(tipo: TipoTramo.panel, clave: 309, largoPulg: 21, alto: 84, cant: 4),
        Tramo(tipo: TipoTramo.complemento, clave: 341, largoPulg: 96, alto: 3, cant: 3),
      ];
    final a = Cotizacion.calcular(m, suelto);
    final b = Cotizacion.calcular(m, con(Closet.plantilla('U')));
    double frentes(Cotizacion c) => c.resultado.partidas.fold(0.0, (s, x) => s + x.frentes);
    double sinFrentes(Cotizacion c) => c.resultado.partidas.fold(0.0, (s, x) => s + x.materiales - x.merma - x.frentes);
    expect(sinFrentes(b), closeTo(sinFrentes(a), 0.01));
    expect(b.resultado.horasProduccion, a.resultado.horasProduccion);
    final hoja = m.precios['Melamina ${suelto.acabado.color}']!;
    // 21″ × 84″ tapados en cada esquina. El Excel redondea la hoja a 4 decimales.
    expect(frentes(a) - frentes(b), closeTo(2 * 21 * 84 / 144 / 48 * hoja.min, 0.5));
    // Tubos: 45 y 42 en cada lado, con 2 bridas cada uno.
    final tubo = b.extras.partidas.firstWhere((x) => x.clave == 'tuboCloset');
    expect(tubo.importe, closeTo(174 / 12 * 31.059 + 8 * 18.9, 0.01));
  });

  test('Se guarda y se abre igual', () {
    final c = Closet.plantilla('U')
      ..simetrico = false
      ..alto = 90;
    c.derecho.muebles.first.puertas = 0;
    c.centro.pared = 116;
    final p = con(c);
    final q = Proyecto.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(jsonEncode(q.toJson()), jsonEncode(p.toJson()));
    expect(Cotizacion.calcular(m, q).costo, closeTo(Cotizacion.calcular(m, p).costo, 0.001));
    // Las cotizaciones de versiones anteriores no traen clósets.
    final viejo = p.toJson()..remove('closets');
    expect(Proyecto.fromJson(jsonDecode(jsonEncode(viejo))).closets, isEmpty);
  });

  test('Pared: ajuste si sobra poco, avisos si sobra mucho o no cabe', () {
    final c = Closet.plantilla('lineal'); // 42 + 24 + 42 = 108
    bool ajuste() => c.tramos().any((t) => t.nombre.endsWith('ajuste'));
    c.centro.pared = 111;
    expect(ajuste(), isTrue);
    expect(c.avisos(), isEmpty);
    c.centro.pared = 130;
    expect(ajuste(), isFalse);
    expect(c.avisos().single, contains('sobran 22″'));
    c.centro.pared = 100;
    expect(c.avisos().single, contains('se pasan 8″'));
  });

  test('Costados y esquina en cada forma', () {
    final lineal = Closet.plantilla('lineal');
    expect(lineal.costados, 0);
    lineal.centro
      ..libreInicio = true
      ..libreFin = true;
    expect(lineal.costados, 2);
    final l = Closet.plantilla('L');
    expect(l.lados.keys, [PosicionLado.izquierdo, PosicionLado.fondo]);
    expect(l.ocupado(PosicionLado.fondo), 129);
    expect(l.costados, 1);
    l.izquierdo.muebles.first.ancho = 20;
    expect(l.avisos().any((a) => a.contains('esquina debe medir más de 21″')), isTrue);
    expect(() => Cotizacion.calcular(m, con(l)), returnsNormally);
  });

  test('Sin tablero de atrás se agrega el zoclo aparte', () {
    final c = Closet.plantilla('lineal')..conFondo = false;
    expect(c.tramos().any((t) => t.nombre.endsWith('zoclo')), isTrue);
    expect(c.tramos().where((t) => t.tipo == TipoTramo.especial).every((t) => t.tipoGab == 'T'), isTrue);
  });
}
