import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/calculo.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/motor/tramos.dart';

void main() {
  final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
  final acabado = Proyecto.nuevo(m).acabado;
  CostoPartida partida(Tramo t) {
    final d = Despiece(m).desglosar([t], acabado);
    return Motor(m)
        .calcular(
          gabinetes: d.gabinetes,
          paneles: d.paneles,
          complementos: d.complementos,
          accesoriosVenta: 0,
          ajustes: Ajustes(ciudad: m.ciudades.first.nombre, unidad: m.unidades.first.nombre),
        )
        .partidas
        .single;
  }

  Tramo mensula({double cant = 2}) => Tramo(tipo: TipoTramo.repisa, clave: claveMensula, largoPulg: 35.75, fondo: 12, espesorMensula: 3, cant: cant);
  Tramo repisa({double largo = 35.75, bool soportes = true}) =>
      Tramo(tipo: TipoTramo.repisa, clave: claveRepisa, largoPulg: largo, fondo: 12, cant: 2, soportes: soportes);

  test('Las claves del Excel son ménsula y tablero de dos caras', () {
    expect(m.porClave[claveMensula]!.codigo, 'ME');
    expect(m.porClave[claveRepisa]!.codigo, 'PA2C');
  });

  test('Ménsula: fórmula ME del Excel, con grosor y 2.5 h por pieza', () {
    final p = partida(mensula());
    final linea = m.linea(acabado.linea)!;
    final hoja = m.precios['${linea.tipoPrecio} ${acabado.color}']!;
    const area = (35.75 * 12 * 2 + 3 * 12 * 2 + 35.75 * 3) / 144;
    expect(p.frentes, closeTo(area * hoja.min / hoja.pie2 * 2, 0.001));
    expect(p.horas, 5);
  });

  test('Repisa: un tablero, 0.5 h y soportes L según el largo', () {
    final p = partida(repisa());
    expect(p.horas, 1);
    expect(p.frentes, lessThan(partida(mensula()).frentes / 2));
    double soportes(Tramo t) => Despiece(m).desglosar([t], acabado).soportesL;
    expect(soportes(repisa()), 6); // más de 30″: 3 por repisa
    expect(soportes(repisa(largo: 30)), 4);
    expect(soportes(repisa(soportes: false)), 0);
    expect(soportes(mensula()), 0);
  });

  test('Los soportes L entran al costo con la tarifa del modelo', () {
    Cotizacion c(bool s) => Cotizacion.calcular(m, Proyecto.nuevo(m)..tramos = [repisa(soportes: s)]);
    final con = c(true).extras.partidas.firstWhere((x) => x.clave == 'soportesL');
    expect(con.importe, 6 * m.extra('repisa.soporteL'));
    expect(c(true).costo, closeTo(c(false).costo + con.importe * (1 + m.extra('mermaExtras')), 0.01));
  });

  test('En el muro, las ménsulas quitan largo a los superiores', () {
    final x = Muro(nombre: 'A', largo: 120, altoSuperior: 36);
    expect(x.netoSuperior(m), 120);
    x.repisas = [RepisaMuro(ancho: 36, cant: 2)];
    expect(x.netoSuperior(m), 84);
    expect(x.cinta(m, abajo: false).fold(0.0, (a, s) => a + s.ancho), 120);
    expect(x.tramos(m).where((t) => t.tipo == TipoTramo.repisa).single.cant, 2);
    // Debajo de los superiores: se cobran, pero no quitan espacio.
    x.repisas.single.enLugarDeSuperiores = false;
    expect(x.netoSuperior(m), 120);
    expect(x.tramos(m).where((t) => t.tipo == TipoTramo.repisa).length, 1);
    // Pared de puras ménsulas.
    x
      ..superiores = false
      ..inferiores = false
      ..repisas = [RepisaMuro(ancho: 130)];
    expect(x.avisos(m).single, contains('miden más'));
  });

  test('Se guardan y se duplican sin tocar la original', () {
    final p = Proyecto.nuevo(m)
      ..nombre = 'Sala'
      ..tramos = [mensula()]
      ..muros = [
        Muro(
          largo: 96,
          repisas: [RepisaMuro(tipo: 'repisa', acabado: acabado.copia())],
        ),
      ];
    final c = p.duplicado();
    expect(c.id, isNot(p.id));
    expect(c.nombre, 'Sala (copia)');
    expect(Cotizacion.calcular(m, c).costo, closeTo(Cotizacion.calcular(m, p).costo, 0.001));
    c.muros.single.repisas.clear();
    expect(p.muros.single.repisas.length, 1);
  });
}
