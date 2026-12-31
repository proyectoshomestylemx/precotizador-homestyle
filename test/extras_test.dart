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
  List<TramoCubierta> tramos() => [TramoCubierta(largo: 10, fondo: 2.125, nariz: 3), TramoCubierta(largo: 6, fondo: 3.5, nariz: 6, cascada: 3)];

  // Precios de lista de las cotizaciones reales (dic 2026). Tramos: 16 ftl,
  // 10 × 2.125 + 6 × 3.5 = 42.25 ft² más cascada 6 × 3.5 × ... ver abajo.
  test('Formaica blanca: \$600 por pie lineal, sin margen', () {
    final r = motor.calcular(
      Extras(),
      Cubierta(tipo: 'formaica', tramos: [TramoCubierta(largo: 22), TramoCubierta(largo: 8)]),
      piesInferiores: 0,
      precioHoja: 0,
      pie2Hoja: 32,
    );
    // Cotización de cubierta de Miriam Jiménez: 22 + 8 ftl × \$600 = \$18,000.
    expect(r.ventaDirectaCubierta, 18000);
    expect(r.costoCubierta, 0);
    expect(r.cubiertaEsLista, isTrue);
  });

  test('Superficie sólida: 37 USD/ft² + cama de triplay + zoclo higiénico', () {
    final r = motor.calcular(
      Extras(),
      Cubierta(tipo: 'solidaBlanca', tramos: tramos(), tipoCambio: 18, margen: 0),
      piesInferiores: 0,
      precioHoja: 0,
      pie2Hoja: 32,
    );
    const area = 10 * 2.125 + 6 * 3.5; // 42.25 ft²
    const fab = area + 3.5 * 3; // con cascada
    expect(r.ventaDirectaCubierta, closeTo(fab * 37 * 18 + area * 2 * 18 + 16 * 15 * 18, 0.01));
  });

  test('Cuarzo Carrara y Calacatta por ft² en USD', () {
    final t = [TramoCubierta(largo: 10, fondo: 2)];
    double v(String id) =>
        motor.calcular(Extras(), Cubierta(tipo: id, tramos: t, tipoCambio: 18, margen: 0), piesInferiores: 0, precioHoja: 0, pie2Hoja: 32).ventaDirectaCubierta;
    expect(v('cuarzoBlanco'), closeTo(20 * 54 * 18, 0.01));
    expect(v('cuarzoColor'), closeTo(20 * 60 * 18, 0.01));
  });

  test('Extras a precio de lista: PVC, acero e iluminación', () {
    final r = motor.calcular(
      Extras(
        lista: [
          ExtraLista(id: 'pvc', cant: 3),
          ExtraLista(id: 'acero', cant: 5),
          ExtraLista(id: 'ledAngular'),
          ExtraLista(id: 'otro', nombre: 'Vidrio', precio: 1200),
        ],
      ),
      Cubierta(),
      piesInferiores: 0,
      precioHoja: 0,
      pie2Hoja: 32,
    );
    expect(r.ventaExtrasLista, 10500 + 1250 + 13200 + 1200);
    expect(r.partidas, isEmpty);
  });

  test('Cubierta de proveedor en USD como precio final', () {
    final r = motor.calcular(
      Extras(),
      Cubierta(tipo: 'cuarzoBlanco', modo: 'proveedorVenta', importeProveedor: 1000, monedaProveedor: 'USD', tipoCambio: 20),
      piesInferiores: 0,
      precioHoja: 0,
      pie2Hoja: 32,
    );
    expect(r.costoCubierta, 0);
    expect(r.ventaDirectaCubierta, 20000);
  });

  test('Backsplash, lambrín, luz, zoclo, repisas y ménsulas', () {
    final r = motor.calcular(
      Extras(
        backsplash: 'vesto',
        backsplashPie2: 30,
        lambrinPie2: 20,
        iluminacionM: 4,
        zoclo: 'aluminio',
        complementos: [
          Complemento(tipo: 'repisa', ancho: 30, fondo: 10, cant: 2),
          Complemento(tipo: 'mensula', ancho: 36, fondo: 12, cant: 1),
        ],
      ),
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
