import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/datos/descripcion.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/muros.dart';

void main() {
  Map<String, dynamic> json() => jsonDecode(File('assets/modelo.json').readAsStringSync()) as Map<String, dynamic>;

  Cotizacion cotizar(Modelo m, String gola) {
    final p = Proyecto.nuevo(m)..muros = [Muro(nombre: 'Muro A', largo: 132, altoSuperior: 36, tarja: 36)];
    p.acabado
      ..jaladera = 'Integrada'
      ..modeloJaladera = gola;
    return Cotizacion.calcular(m, p);
  }

  test('La gola de melamina cuesta lo mismo que la Gola Tipo C Negra', () {
    final m = Modelo.fromJson(json());
    final i = m.jaladerasIntegradas;
    expect(i.where((x) => x == 'Gola de melamina'), hasLength(1));
    expect(i.indexOf('Gola de melamina'), i.indexOf('Gola Tipo C Negra') + 1);
    final negra = cotizar(m, 'Gola Tipo C Negra'), melamina = cotizar(m, 'Gola de melamina');
    expect(negra.precio.subtotal, greaterThan(0));
    expect(melamina.precio.subtotal, negra.precio.subtotal);
    expect(descripcionAutomatica(m, melamina), contains('con gola de melamina'));
    expect(descripcionAutomatica(m, negra), contains('sistema gola negro'));
  });

  test('Si cambia el precio de la Tipo C Negra, cambia el de la gola de melamina', () {
    final j = json();
    final fila = (j['precios'] as List).firstWhere((p) => p['nombre'] == 'Jaladera Integrada Gola Tipo C Negra') as Map;
    fila['min'] = 2000.0;
    final m = Modelo.fromJson(j);
    expect(m.precio('Jaladera Integrada Gola de melamina'), 2000);
    expect(cotizar(m, 'Gola de melamina').precio.subtotal, isNot(cotizar(Modelo.fromJson(json()), 'Gola de melamina').precio.subtotal));
  });
}
