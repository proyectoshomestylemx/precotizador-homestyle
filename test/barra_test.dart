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
  final ac = Proyecto.nuevo(m).acabado;
  List<String> codigos(List<Tramo> t) => [
    for (final g in Despiece(m).desglosar(t, ac).gabinetes)
      for (var i = 0; i < g.cant; i++) (g.pieza ?? m.porClave[g.clave])!.codigo.trim(),
  ]..sort();
  double suma(List<Segmento> s) => s.fold(0.0, (a, x) => a + x.ancho);

  group('Barra en el muro', () {
    // Cocina real HSC8575: 24 + tarja 36 + esquinero 36, barra de 58″ con fondo de 12″ y ajuste de 3″.
    Muro muroA([Barra? b]) => Muro(
      nombre: 'Muro A',
      largo: 111,
      derecha: Punta(tipo: TipoPunta.esquinero),
      tarja: 36,
      altoSuperior: 27,
      barra: b ?? Barra(derecha: false, fondo: 12, largo: 58),
    );

    test('la barra que sale ocupa su fondo en el muro y usa las bases de 12″', () {
      final x = muroA();
      expect(x.netoInferior(m), 111 - 36 - 12);
      final t = x.tramos(m).where((t) => t.nombre == 'Muro A · barra').toList();
      expect(codigos(t), ['BA27xD12', 'BA30xD12']);
      expect(suma(x.cinta(m, abajo: true)), 111);
      expect(suma(x.cinta(m, abajo: false)), 111);
      expect(x.cinta(m, abajo: true).first.clase, 'barra');
      expect(x.avisos(m), isEmpty);
    });

    test('con esquinero: BARR24x36 en 12″ y ER36 en 24″', () {
      final chica = muroA(Barra(derecha: false, fondo: 12, largo: 72, esquinero: true));
      expect(chica.netoInferior(m), 111 - 36 - 24);
      expect(codigos([chica.barra!.tramo('b', 'Lento')]), ['BA36xD12', 'BARR24x36']);
      final grande = muroA(Barra(derecha: false, largo: 72, esquinero: true));
      expect(grande.netoInferior(m), 111 - 36 - 36);
      expect(codigos([grande.barra!.tramo('b', 'Lento')]), ['BA36PA', 'ER36']);
    });

    test('la vuelta no cobra dos veces la esquina', () {
      final b = Barra(forma: FormaBarra.vuelta, largo: 72, largoVuelta: 72);
      expect(b.largoTotal, 120);
      expect(codigos([b.tramo('b', 'Lento')]), ['BA36PA', 'BA36PA', 'ER36']); // 36 libres de cada lado
      final c = Barra(forma: FormaBarra.vuelta, fondo: 12, largo: 60, largoVuelta: 48);
      expect(c.largoTotal, 96);
      expect(c.esquinas, isEmpty);
    });

    test('derecha no ocupa muro; pegada ocupa su largo y no lleva panel atrás', () {
      expect(muroA(Barra(forma: FormaBarra.recta, derecha: false, largo: 60)).netoInferior(m), 75);
      final x = muroA(Barra(forma: FormaBarra.pegada, derecha: false, fondo: 12, largo: 36));
      expect(x.netoInferior(m), 39);
      expect(x.barra!.tramo('b', 'Lento').panelTrasero, isFalse);
    });

    test('tarja y parrilla solo en 24″', () {
      expect(codigos([Barra(largo: 96, tarja: 36, parrilla: 30).tramo('b', 'Lento')]), ['BA30PA', 'BP30', 'SBA36']);
      expect(codigos([Barra(largo: 60, fondo: 12, tarja: 36, parrilla: 30).tramo('b', 'Lento')]).any((c) => c.startsWith('SB') || c.startsWith('BP')), isFalse);
    });

    test('cubierta: vuelo de 12″, o dos cubiertas con desayunador', () {
      final p = Proyecto.nuevo(m)..muros = [muroA()];
      var c = p.tramosCubierta(m);
      expect(c.map((t) => (t.largo * 12).round()), [99, 58]);
      expect(c[1].fondo * 12, closeTo(24, .01));
      p.muros.first.barra!.segundoNivel = true;
      c = p.tramosCubierta(m);
      expect(c.map((t) => (t.fondo * 12)), [25.5, 13.5, 12].map((v) => closeTo(v, .01)));
      // La vista de atrás sube 3″ y se agrega el frente del escalón.
      final pan = Despiece(m).desglosar([p.muros.first.barra!.tramo('b', 'Lento')], ac).paneles;
      expect(pan.map((x) => x.alto), containsAll([33.5, 3]));
    });

    test('se guarda y se lee igual', () {
      final p = Proyecto.nuevo(m)
        ..muros = [
          muroA(Barra(forma: FormaBarra.vuelta, derecha: false, largo: 80, largoVuelta: 70, tarja: 36, segundoNivel: true, altoNivel: 6, acabado: ac.copia())),
        ]
        ..muros.first.derecha.arriba = ArribaPunta.corrido
        ..tramos = [Tramo(tipo: TipoTramo.isla, largoPulg: 72, parrilla: 30, segundoNivel: true), Tramo(tipo: TipoTramo.refri, largoPulg: 40, alto: 90)];
      final q = Proyecto.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(jsonEncode(q.toJson()), jsonEncode(p.toJson()));
      expect(Cotizacion.calcular(m, q).costo, closeTo(Cotizacion.calcular(m, p).costo, .001));
    });
  });

  test('Isla con parrilla y desayunador', () {
    final t = Tramo(tipo: TipoTramo.isla, largoPulg: 66, parrilla: 30, segundoNivel: true).estandar();
    expect(codigos([t]), ['BA36PA', 'BP30']);
    expect(suma(segmentosIsla(m, t)), 66);
  });

  group('Esquinero abajo y arriba por separado', () {
    Muro x(ArribaPunta a) => Muro(
      largo: 120,
      altoSuperior: 36,
      derecha: Punta(tipo: TipoPunta.esquinero, arriba: a),
    );
    bool ew(Muro x) => codigos(x.tramos(m)).contains('EW24x36');

    test('abajo sí, arriba no', () {
      expect(ew(x(ArribaPunta.automatico)), isTrue);
      final sin = x(ArribaPunta.corrido);
      expect(ew(sin), isFalse);
      expect(codigos(sin.tramos(m)), contains('ER36'));
      expect(sin.netoSuperior(m), 120);
      final libre = x(ArribaPunta.libre)..derecha.libreArriba = 15;
      expect(ew(libre), isFalse);
      expect(libre.netoSuperior(m), 105);
      expect(suma(libre.cinta(m, abajo: false)), 120);
    });

    test('arriba sí, abajo no', () {
      final y = Muro(largo: 120, altoSuperior: 36, derecha: Punta(arriba: ArribaPunta.esquinero));
      expect(ew(y), isTrue);
      expect(codigos(y.tramos(m)).contains('ER36'), isFalse);
      expect(y.netoSuperior(m), 96);
      expect(y.netoInferior(m), 120);
    });

    test('avisa si no hay esquinero de ese alto', () {
      expect((x(ArribaPunta.esquinero)..altoSuperior = 33).avisos(m), isNotEmpty);
    });
  });

  group('Torre de refrigerador', () {
    test('costados y gabinete encima, igual que en un muro', () {
      final d = Despiece(m).desglosar([Tramo(tipo: TipoTramo.refri, largoPulg: 36, alto: 90)], ac);
      expect((d.gabinetes.single.pieza ?? m.porClave[d.gabinetes.single.clave])!.codigo, 'W36x18D24');
      expect((d.paneles.single.cant, d.paneles.single.ancho, d.paneles.single.alto), (2, 25, 90));
    });
    test('cualquier ancho lleva gabinete', () {
      final d = Despiece(m).desglosar([Tramo(tipo: TipoTramo.refri, largoPulg: 40, alto: 90)], ac);
      expect(d.gabinetes.single.pieza!.ancho, 40);
      final muro = Muro(largo: 120, izquierda: Punta(tipo: TipoPunta.hueco, ancho: 40));
      expect(muro.tramos(m).any((t) => t.nombre.contains('superior de refri')), isTrue);
    });
  });

  test('Blanco: con precio, y los muros nuevos lo toman', () {
    expect(blancos(m).length, 3);
    for (final (_, a) in blancos(m)) {
      expect(m.precios['${m.linea(a.linea)!.tipoPrecio} ${a.color}']!.min, greaterThan(0));
      expect(esBlanco(a), isTrue);
    }
    expect(esBlanco(Acabado(linea: 'x', marca: 'y', color: 'Monarca de 3/4"')), isFalse);
    final p = Proyecto.nuevo(m);
    aplicarPaquete(m, p, paquetes(m).firstWhere((k) => k.id == 'oro'));
    expect(esBlanco(p.acabadoSuperiores!), isTrue); // antes se perdía si aún no había muros
  });

  test('Lo guardado con la 1.0.21 cuesta lo mismo', () {
    final casos = jsonDecode(utf8.decode(gzip.decode(File('test/fixtures/guardados_1_0_21.json.gz').readAsBytesSync()))) as List;
    expect(casos.length, greaterThan(20));
    for (final c in casos) {
      final q = Cotizacion.calcular(m, Proyecto.fromJson(c['p']));
      expect(q.costo, closeTo(c['costo'], .01), reason: 'proyecto ${c['p']['id']}');
      expect(q.precio.subtotal, closeTo(c['sub'], .01), reason: 'proyecto ${c['p']['id']}');
    }
  });
}
