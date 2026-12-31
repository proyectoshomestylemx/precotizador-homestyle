import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precotizador_hs/datos/descripcion.dart';
import 'package:precotizador_hs/datos/prompt.dart';
import 'package:precotizador_hs/datos/proyecto.dart';
import 'package:precotizador_hs/modelo/modelo.dart';
import 'package:precotizador_hs/motor/closet.dart';
import 'package:precotizador_hs/motor/tramos.dart';
import 'package:precotizador_hs/ui/closet_dialog.dart';

void main() {
  final m = Modelo.fromJson(jsonDecode(File('assets/modelo.json').readAsStringSync()));
  Cotizacion cot(Closet c) => Cotizacion.calcular(
    m,
    Proyecto.nuevo(m)
      ..producto = 'Closet'
      ..closets = [c],
  );
  Closet nuevo(String f, [double pared = 96]) => Closet.plantilla(f).estandar()..altoPared = pared;
  Iterable<Tramo> con(Closet c, String s) => c.tramos().where((t) => t.nombre.contains(s));

  test('Pared de 100″ o menos: torre hasta el techo, sin maletero', () {
    final c = nuevo('U', 100);
    expect(c.puedeMaletero, isFalse);
    expect(c.altoMueble, 95); // 4″ de zoclo y 1″ de vista
    expect(c.altoVista, 1);
    expect(con(c, 'maletero'), isEmpty);
    c.altoPared = 96;
    expect(c.altoMueble, 91);
    c.vista = 3;
    expect(c.altoMueble, 89);
    expect(c.altoVista, 3);
    c.vista = 0; // la vista mínima se respeta
    expect(c.altoMueble, 91);
  });

  test('Pared de más de 100″: maletero estándar y lo demás de vista', () {
    final c = nuevo('U', 130);
    expect(c.altoMueble, 76); // la torre llega a 80″ del piso, como las GES del Excel
    expect(c.espacioArriba, 50);
    expect(c.altoMaleteroReal, 24);
    expect(c.altoVista, 26);
    c.altoMaletero = 45; // más alto para dejar menos vista
    expect(c.altoVista, 5);
    c.altoMaletero = 60;
    expect(c.altoMaleteroReal, 49);
    expect(c.avisos().any((a) => a.contains('no cabe')), isTrue);
    c.altoMaletero = null;
    for (final (pared, alto) in const [(100.5, 18), (101.0, 18), (102.0, 21), (105.0, 24)]) {
      c.altoPared = pared;
      expect(c.altoMaleteroReal, alto, reason: 'pared de $pared');
      expect(c.altoVista, greaterThanOrEqualTo(1));
    }
    c.altoTorre = 90; // más chico que el estándar cuando no cabe
    expect(c.altoMaleteroReal, 14);
  });

  test('Sin maletero queda abierto arriba, sin vista', () {
    final c = nuevo('lineal', 130)..maletero = false;
    expect(c.altoMueble, 76);
    expect(c.conVista, isFalse);
    expect(con(c, 'maletero'), isEmpty);
    expect(con(c, 'vista'), isEmpty);
    expect(c.descripcion, contains('abierto arriba'));
    expect(cot(c).costo, lessThan(cot(nuevo('lineal', 130)).costo));
  });

  test('Los maleteros se dividen igual que los muebles', () {
    final c = nuevo('L', 120);
    final anchos = [for (final l in c.lados.values) ...l.muebles.map((x) => x.ancho)];
    expect(con(c, '· maletero').map((t) => t.largoPulg), unorderedEquals(anchos));
    expect(con(c, '· maletero').every((t) => t.alto == 24 && t.sinFondo && t.tipoGab == 'W'), isTrue);
    // La puerta no lleva, el tocador sí; se puede cambiar en cada uno.
    c.centro.muebles[0].cambiarTipo(TipoMuebleCloset.puerta);
    c.centro.muebles[1].cambiarTipo(TipoMuebleCloset.tocador);
    expect(con(c, '· maletero').length, anchos.length - 1);
    c.centro.muebles[1].maletero = false;
    expect(con(c, '· maletero').length, anchos.length - 2);
  });

  test('Pared de 100″ o menos con maletero dentro de la torre', () {
    final c = nuevo('lineal', 96);
    final antes = c.tramos().length;
    Tramo torre() => con(c, '· 1 ').single;
    Pieza pieza() => especialDe(torre(), Proyecto.nuevo(m).acabado);
    final entera = pieza();
    c.division = true;
    expect(c.altoMueble, 91); // sigue siendo un solo mueble
    expect(c.altoDivision, 13.5); // 91 − 76 − 1½
    expect(c.tramos().length, antes);
    expect(torre().puertasDivision, 2);
    final dividida = pieza();
    // Dos entrepaños más y dos puertas con dos bisagras cada una; el mismo frente de color.
    expect(dividida.n('entrepanos'), entera.n('entrepanos') + 2);
    expect(dividida.n('bisagras'), entera.n('bisagras') + 4);
    expect(dividida.n('hColor'), closeTo(entera.n('hColor'), 1e-9));
    final conPuertas = cot(c).costo;
    // Sin puertas arriba no se cobran ni el frente ni sus bisagras, pero sí los entrepaños.
    c.puertasMaletero = false;
    final abierta = pieza();
    expect(abierta.n('entrepanos'), entera.n('entrepanos') + 2);
    expect(abierta.n('bisagras'), entera.n('bisagras'));
    expect(abierta.n('hColor'), closeTo(entera.n('hColor') * (91 - 13.5 - 0.75) / 91, 1e-9));
    expect(cot(c).costo, lessThan(conPuertas));
    // Abajo abierto y arriba con puertas: solo el frente de arriba.
    c.puertasMaletero = true;
    c.centro.muebles.first.puertas = 0;
    expect(pieza().n('hColor'), closeTo(entera.n('hColor') * 14.25 / 91, 1e-9));
    expect(cot(c).desglose.gabinetes.first.frente, isNot('Ninguna'));
    // Un mueble sin maletero se queda entero.
    c.centro.muebles.first.maletero = false;
    expect(torre().altoDivision, 0);
    c.altoPared = 84;
    expect(c.avisos().any((a) => a.contains('baja la división')), isTrue);
    c.altoTorre = 66;
    expect(c.altoDivision, 15.5);
    expect(c.avisos(), isEmpty);
    // Con más de 100″ es un mueble aparte.
    c.altoPared = 130;
    expect(c.altoDivision, 0);
  });

  test('El maletero de adentro sale en la descripción y el prompt', () {
    final c = nuevo('U', 96)..division = true;
    final a = cot(c);
    expect(descripcionAutomatica(m, a), contains('maleteros'));
    expect(promptImagen(m, a.proyecto), contains('es un maletero de 13.5″ con dos puertas propias'));
    final b = Proyecto.fromJson(jsonDecode(jsonEncode(a.proyecto.toJson())));
    expect(Cotizacion.calcular(m, b).costo, closeTo(a.costo, 0.001));
  });

  test('Respaldo: apagado de inicio y más barato; con respaldo, el maletero es el del Excel', () {
    final sin = nuevo('lineal', 130);
    final conR = sin.copia()..conFondo = true;
    expect(sin.conFondo, isFalse);
    expect(cot(sin).costo, lessThan(cot(conR).costo));
    // GES35: maletero de 36″ × 18″ × 21″.
    final c = nuevo('lineal', 130)
      ..conFondo = true
      ..altoMaletero = 18;
    c.centro.muebles = [MuebleCloset(TipoMuebleCloset.colgar, 36)];
    final t = con(c, '· maletero').single;
    final p = especialDe(t, Proyecto.nuevo(m).acabado);
    final ges = m.catalogo.firstWhere((x) => x.codigo == 'GES35');
    expect(p.n('blancaPie2'), closeTo(ges.n('blancaPie2'), 0.001));
    expect(p.n('bisagras'), ges.n('bisagras'));
    final s = especialDe(t..sinFondo = true, Proyecto.nuevo(m).acabado);
    expect(ges.n('blancaPie2') - s.n('blancaPie2'), closeTo((18 - 1.25) * (36 - 1.25) / 144, 0.001));
  });

  test('Profundidad de cada mueble: esquinas, costados y piezas', () {
    final c = nuevo('U');
    final base = c.ocupado(PosicionLado.fondo);
    c.izquierdo.muebles.first.fondo = 24; // lados iguales: cuenta en las dos esquinas
    expect(c.ocupado(PosicionLado.fondo), base + 6);
    c.centro.muebles.first.fondo = 18;
    expect(c.anchoVista(PosicionLado.izquierdo, 0), 27);
    expect(c.anchoVista(PosicionLado.derecho, 0), 24);
    expect(con(c, 'izquierdo · 1').single.fondo, 24);
    expect(con(c, 'al fondo · 1').single.fondo, 18);
    // El escalón entre 24″ y 21″ se cubre en los dos lados.
    expect(con(c, '· costados').firstWhere((t) => t.largoPulg == 3).cant, 2);
    c.fondo = 20;
    expect(con(c, 'izquierdo · 2').single.fondo, 20);
  });

  test('Cuatro paredes con puerta de entrada', () {
    final c = nuevo('4', 130);
    expect(c.lados.length, 4);
    expect(c.ocupado(PosicionLado.fondo), 114);
    expect(c.ocupado(PosicionLado.frente), 114);
    // 45″ menos la esquina de atrás y la de la entrada.
    expect(c.anchoVista(PosicionLado.izquierdo, 0), 24);
    expect(c.anchoVista(PosicionLado.izquierdo, 2), 24);
    // Los dos lados del tocador y los dos de la puerta; sin puntas libres.
    expect(c.costados, 4);
    expect(c.avisos().where((a) => a.contains('puerta')), isEmpty);
    expect(con(c, 'entrada').where((t) => t.largoPulg == 36), isEmpty);
    // El dibujo cierra el cuarto sin encimar muebles.
    final cajas = plantaCloset(c);
    for (var i = 0; i < cajas.length; i++) {
      for (var j = i + 1; j < cajas.length; j++) {
        expect(cajas[i].rect.deflate(0.01).overlaps(cajas[j].rect.deflate(0.01)), isFalse, reason: '$i con $j');
      }
    }
    // Puerta pegada a la esquina: el lateral ya no queda tapado y su punta se ve.
    c.frente.muebles.removeAt(0);
    expect(c.anchoVista(PosicionLado.izquierdo, 2), 45);
    expect(c.anchoVista(PosicionLado.derecho, 2), 24);
    expect(c.costados, 4);
    c.frente.muebles.removeWhere((x) => x.tipo == TipoMuebleCloset.puerta);
    expect(c.avisos().any((a) => a.contains('falta la puerta')), isTrue);
  });

  test('Se guarda igual y sale en la descripción y el prompt', () {
    final c = nuevo('4', 130);
    c.izquierdo.muebles[1]
      ..fondo = 18
      ..maletero = false;
    final a = cot(c);
    final b = Proyecto.fromJson(jsonDecode(jsonEncode(a.proyecto.toJson())));
    expect(jsonEncode(b.toJson()), jsonEncode(a.proyecto.toJson()));
    expect(Cotizacion.calcular(m, b).costo, closeTo(a.costo, 0.001));
    final d = descripcionAutomatica(m, a);
    expect(d, startsWith('Closet de cuatro paredes con '));
    expect(d, allOf(contains('sin fondo'), contains('maleteros'), contains('con vista al techo')));
    final t = promptImagen(m, a.proyecto);
    expect(t, contains('De piso a techo, 130″: zoclo de 4″, torre de 76″, maletero de 24″ con puertas'));
    expect(t, contains('puerta de entrada 36″'));
    expect(t, contains('de 18″ de fondo sin maletero'));
    expect(t, contains('Sin respaldo'));
  });

  test('Lo guardado antes conserva su captura', () {
    final j = Closet.plantilla('U').toJson()
      ..removeWhere((k, _) => const {'altoPared', 'altoTorre', 'vista', 'maletero', 'altoMaletero', 'puertasMaletero', 'frente'}.contains(k));
    final c = Closet.fromJson(jsonDecode(jsonEncode(j)));
    expect(c.porPared, isFalse);
    expect(c.altoMueble, 84);
    expect(c.conFondo, isTrue);
    expect(con(c, 'maletero'), isEmpty);
    expect(con(c, 'remate').single.alto, 3);
  });
}
