import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/extras.dart';
import 'package:precotizador_hs/motor/muros.dart';
import 'package:precotizador_hs/motor/tramos.dart';

void main() {
  final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
  final torre = m.catalogo.firstWhere((p) => p.codigo == 'PA3690').clave;

  Muro muroA() => Muro(vistaTecho: false, ajustesAuto: false, esquineroSuperior: false, 
        nombre: 'Muro A',
        largo: 144,
        izquierda: Punta(tipo: TipoPunta.esquinaOtroMuro),
        derecha: Punta(tipo: TipoPunta.torre, clave: torre),
        tarja: 36,
        altoSuperior: 36,
      );
  Muro muroB() => Muro(vistaTecho: false, ajustesAuto: false, esquineroSuperior: false, 
        nombre: 'Muro B',
        largo: 120,
        derecha: Punta(tipo: TipoPunta.esquinero),
        altoSuperior: 36,
        sinSuperior: 24,
      );

  test('Las restas del muro', () {
    expect(muroA().netoInferior(m), 72);
    expect(muroA().netoSuperior(m), 72);
    expect(muroB().netoInferior(m), 84);
    expect(muroB().netoSuperior(m), 60);
    final t = muroB().tramos(m);
    expect(t.first.largoPulg, 120); // 84 + esquinero de 36
    expect(t.first.esquineros, 1);
    expect(muroA().tramos(m).where((x) => x.tipo == TipoTramo.torre).length, 1);
    expect(muroA().cinta(m, abajo: true).map((s) => s.ancho).fold(0.0, (a, b) => a + b), 144);
  });

  test('Croquis por muros = mismo costo que capturado por tramos netos', () {
    Proyecto base() {
      final p = Proyecto.nuevo(m);
      p.cubierta
        ..tipo = 'formaica'
        ..tramos = [TramoCubierta(largo: 10), TramoCubierta(largo: 6.875), TramoCubierta(largo: 6, fondo: 3)];
      p.extras.complementos.add(Complemento(tipo: 'repisa', ancho: 24, fondo: 10, cant: 1));
      return p;
    }

    final porMuros = base()
      ..muros = [muroB(), muroA()]
      ..tramos = [Tramo(tipo: TipoTramo.isla, nombre: 'Isla', largoPulg: 72)];
    final porTramos = base()
      ..tramos = [
        Tramo(tipo: TipoTramo.inferior, nombre: 'B', largoPulg: 120, esquineros: 1),
        Tramo(tipo: TipoTramo.inferior, nombre: 'A', largoPulg: 72, tarja: 36),
        Tramo(tipo: TipoTramo.superior, nombre: 'Bs', largoPulg: 60, alto: 36, fondo: 12),
        Tramo(tipo: TipoTramo.superior, nombre: 'As', largoPulg: 72, alto: 36, fondo: 12),
        Tramo(tipo: TipoTramo.torre, nombre: 'T', clave: torre),
        Tramo(tipo: TipoTramo.isla, nombre: 'Isla', largoPulg: 72),
      ];
    final a = Cotizacion.calcular(m, porMuros);
    final b = Cotizacion.calcular(m, porTramos);
    expect(a.costo, closeTo(b.costo, 0.001));
    // Gabinetería + zoclo de aluminio + repisa. La cubierta ya no entra al costo:
    // va a precio de lista (22.875 ftl × \$600).
    expect(a.costo, closeTo(38185.86, 0.01));
    expect(a.precioCubierta, closeTo(22.875 * 600, 0.001));
    expect(a.piesLineales, 22);
    final copia = Proyecto.fromJson(jsonDecode(jsonEncode(porMuros.toJson())));
    expect(Cotizacion.calcular(m, copia).costo, closeTo(a.costo, 0.001));
  });

  test('Superior de esquina EW24: ocupa 24″ en los dos muros', () {
    final a = Muro(nombre: 'Tarja', largo: 96, derecha: Punta(tipo: TipoPunta.esquinero), altoSuperior: 27);
    final b = Muro(nombre: 'Parrilla', largo: 99, izquierda: Punta(tipo: TipoPunta.esquinaOtroMuro), altoSuperior: 27);
    expect(a.netoSuperior(m), 72);
    expect(b.netoSuperior(m), 75);
    expect(a.tramos(m).where((t) => t.clave == m.catalogo.firstWhere((p) => p.codigo == 'EW24x27').clave).length, 1);
  });

  test('Complementos automáticos del muro: ajustes y vista al techo', () {
    final x = Muro(nombre: 'Tarja', largo: 96, derecha: Punta(tipo: TipoPunta.esquinero), tarja: 36, altoSuperior: 27, esquineroSuperior: false);
    final comp = x.tramos(m).where((t) => t.tipo == TipoTramo.complemento).toList();
    // Una punta contra pared: un ajuste abajo y uno arriba; 60″ de superiores = 1 vista de 96″.
    expect(comp.map((t) => '${t.clave}:${t.cant}').toList(), ['340:1.0', '340:1.0', '341:1.0']);
  });

  test('Aviso si las puntas miden más que el muro', () {
    final x = Muro(nombre: 'Corto', largo: 30, izquierda: Punta(tipo: TipoPunta.esquinero));
    expect(x.avisos(m), isNotEmpty);
  });
}
