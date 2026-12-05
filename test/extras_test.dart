import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/calculo.dart';
import 'package:precotizador_hs/motor/extras.dart';

/// Valores de referencia obtenidos al ejecutar calculator.js del precotizador
/// anterior (Modelo 1.2.5) con las mismas entradas.
void main() {
  final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
  final motor = MotorExtras(m);
  List<TramoCubierta> tramos() => [
        TramoCubierta(largo: 10, fondo: 2.125, nariz: 3),
        TramoCubierta(largo: 6, fondo: 3.5, nariz: 6, cascada: 3),
      ];
  double sinMerma(ResultadoExtras r) =>
      r.cubierta.where((p) => p.clave != 'cubiertaMerma').fold(0.0, (a, p) => a + p.importe);

  final esperado = {
    'formaica': 9600.0,
    'formaicaColor': 16800.0,
    'solidaBlanca': 106662.38,
    'solidaColor': 128343.38,
    'cuarzoBlanco': 57094.12,
    'cuarzoColor': 81917.64,
  };
  for (final e in esperado.entries) {
    test('Cubierta ${e.key} igual al precotizador anterior', () {
      final r = motor.calcular(Extras(), Cubierta(tipo: e.key, tramos: tramos(), tipoCambio: 22), piesInferiores: 0, precioHoja: 0, pie2Hoja: 32);
      expect(sinMerma(r), closeTo(e.value, 0.02));
      expect(r.costoCubierta, closeTo(e.value * 1.03, 0.05));
    });
  }

  test('Cubierta de proveedor en USD como precio final', () {
    final r = motor.calcular(Extras(),
        Cubierta(tipo: 'cuarzoBlanco', modo: 'proveedorVenta', importeProveedor: 1000, monedaProveedor: 'USD', tipoCambio: 20),
        piesInferiores: 0, precioHoja: 0, pie2Hoja: 32);
    expect(r.costoCubierta, 0);
    expect(r.ventaDirectaCubierta, 20000);
  });

  test('Backsplash, lambrín, luz, zoclo, repisas y ménsulas', () {
    final r = motor.calcular(
      Extras(backsplash: 'vesto', backsplashPie2: 30, lambrinPie2: 20, iluminacionM: 4, zoclo: 'aluminio', complementos: [
        Complemento(tipo: 'repisa', ancho: 30, fondo: 10, cant: 2),
        Complemento(tipo: 'mensula', ancho: 36, fondo: 12, cant: 1),
      ]),
      Cubierta(),
      piesInferiores: 12,
      precioHoja: 1000,
      pie2Hoja: 32,
    );
    double imp(String k) => r.partidas.where((p) => p.clave.startsWith(k)).fold(0.0, (a, p) => a + p.importe);
    expect(imp('backsplash'), 7500);
    expect(imp('lambrin'), 1800);
    expect(imp('iluminacion'), 4364);
    expect(imp('zoclo'), closeTo(12 * 1.92 * 280, 0.001));
    expect(imp('complemento'), closeTo(751.41, 0.01));
    final base = 7500 + 1800 + 4364 + 12 * 1.92 * 280 + imp('complemento');
    expect(imp('mermaExtras'), closeTo(base * 0.03, 0.01));
  });

  test('Cadena comercial del precotizador anterior', () {
    final g = (m.extras['cadenaPrecotizador'] as Map).cast<String, dynamic>();
    final pr = Precio(costo: 106662.38 * 1.03, cadena: CadenaComercial.fromJson(g), tasaIva: 0.08, pagos: m.pagos);
    // Cubierta solidSurface: costo + adm + reserva + contribución + ajuste comercial.
    const esperado = 106662.38 + 3199.8714 + 5493.11257 + 5767.7681985 + 90842.349126375 + 48752.06069782125;
    expect(pr.precioCarpinteria, closeTo(esperado, 0.01));
  });

  test('Cadena en 0 %: precio igual al costo', () {
    final pr = Precio(costo: 12345.67, cadena: CadenaComercial(), tasaIva: 0, pagos: m.pagos);
    expect(pr.subtotal, 12345.67);
  });
}
