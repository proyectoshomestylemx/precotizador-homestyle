// Vista de planta: cada muro con sus muebles, unido en las esquinas con los demás.
//
// Todo va en pulgadas. Un muro se mira desde adentro del cuarto, de izquierda a
// derecha; al unirse por su punta derecha, el siguiente da vuelta a la derecha.
// Nada de lo que hay aquí cambia el precio.

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import '../modelo/modelo.dart';
import 'muros.dart';
import 'tramos.dart';

const double grueso = 5; // pared dibujada

/// Un mueble o espacio de un muro, con el lugar que ocupa desde la punta izquierda.
class Colocada {
  final String clave; // tarja, estufa, cajoneras, hueco, sinSuperior, repisa0...; vacío = relleno
  final String nombre;
  final String clase;
  final double ini;
  final double fin;
  final bool dePunta; // esquinas, torres, refri y barra: su lugar no se mueve
  const Colocada(this.clave, this.nombre, this.clase, this.ini, this.fin, {this.dePunta = false});
  double get ancho => fin - ini;
}

/// Reparte las piezas entre [ini] y [fin] sin encimarlas. Las que tienen lugar en [pos] se respetan
/// hasta donde quepan; sin ninguno, quedan repartidas con gabinetes en medio.
Map<String, double> acomodar(double ini, double fin, List<(String, double)> piezas, Map<String, double> pos) {
  if (piezas.isEmpty) return {};
  final total = piezas.fold(0.0, (a, x) => a + x.$2);
  final libre = math.max(0.0, fin - ini - total);
  if (!piezas.any((x) => pos.containsKey(x.$1))) {
    // Los espacios de gabinete de menos de 9″ no existen: se hacen menos y más grandes.
    final n = (libre / 9).floor().clamp(1, piezas.length + 1);
    final hueco = (libre / n).floorToDouble();
    final out = <String, double>{};
    var u = ini;
    for (final (i, x) in piezas.indexed) {
      if (i < n) u += hueco;
      out[x.$1] = u;
      u += x.$2;
    }
    return out;
  }
  final puestas = [
    for (final x in piezas)
      if (pos[x.$1] case final p?) (x.$1, x.$2, p.clamp(ini, math.max(ini, fin - x.$2)).toDouble()),
  ]..sort((a, b) => a.$3.compareTo(b.$3));
  for (final x in piezas.where((x) => !pos.containsKey(x.$1))) {
    // Una pieza nueva va en medio del espacio más grande que quede.
    var mejor = (ini, 0.0), desde = ini;
    for (final y in [...puestas, ('', 0.0, fin)]) {
      if (y.$3 - desde > mejor.$2) mejor = (desde, y.$3 - desde);
      desde = math.max(desde, y.$3 + y.$2);
    }
    // En medio, si a cada lado cabe un gabinete; si no, pegada al inicio.
    final sobra = mejor.$2 - x.$2;
    puestas.add((x.$1, x.$2, mejor.$1 + (sobra >= 18 ? (sobra / 2).floorToDouble() : 0)));
    puestas.sort((a, b) => a.$3.compareTo(b.$3));
  }
  final u = [for (final x in puestas) x.$3];
  var p = ini;
  for (var i = 0; i < u.length; i++) {
    u[i] = math.max(u[i], p);
    p = u[i] + puestas[i].$2;
  }
  if (p > fin && total <= fin - ini + 0.001) {
    var q = fin;
    for (var i = u.length - 1; i >= 0; i--) {
      u[i] = math.min(u[i], q - puestas[i].$2);
      q = u[i];
    }
  }
  return {for (final (i, x) in puestas.indexed) x.$1: u[i]};
}

List<Colocada> _fila(
  Muro x,
  Segmento izq,
  Segmento der,
  Segmento? barra,
  List<(String, String, String, double)> piezas,
  Map<String, double> pos,
  (String, String) relleno,
) {
  final out = <Colocada>[];
  final bIzq = barra != null && !x.barra!.derecha ? barra.ancho : 0.0;
  final bDer = barra != null && x.barra!.derecha ? barra.ancho : 0.0;
  final ini = izq.ancho + bIzq, fin = x.largo - der.ancho - bDer;
  void punta(Segmento s, double u) {
    if (s.ancho > 0.001) out.add(Colocada('', s.nombre, s.clase, u, u + s.ancho, dePunta: true));
  }

  punta(izq, 0);
  if (bIzq > 0) punta(barra!, izq.ancho);
  final donde = acomodar(ini, fin, [for (final p in piezas) (p.$1, p.$4)], pos);
  final orden = [...piezas]..sort((a, b) => donde[a.$1]!.compareTo(donde[b.$1]!));
  var u = ini;
  void gabinetes(double hasta) {
    if (hasta - u > 0.001) out.add(Colocada('', relleno.$1, relleno.$2, u, hasta));
  }

  for (final p in orden) {
    final d = donde[p.$1]!;
    gabinetes(d);
    out.add(Colocada(p.$1, p.$2, p.$3, d, d + p.$4));
    u = d + p.$4;
  }
  gabinetes(fin);
  if (bDer > 0) punta(barra!, fin);
  punta(der, x.largo - der.ancho);
  return out;
}

/// Lo que hay abajo en el muro, de izquierda a derecha.
List<Colocada> filaAbajo(Modelo m, Muro x) {
  final caj = x.cajoneras * x.anchoCajonera;
  return _fila(
    x,
    x.segmentoPunta(m, x.izquierda, abajo: true),
    x.segmentoPunta(m, x.derecha, abajo: true),
    x.barra == null ? null : Segmento('Barra', x.barra!.ocupaAbajo, 'barra'),
    [
      if (x.inferiores) ...[
        if (x.tarja > 0) ('tarja', 'Tarja', 'inferior', x.tarja.toDouble()),
        if (caj > 0) ('cajoneras', x.cajoneras > 1 ? '${x.cajoneras} cajoneras' : 'Cajonera', 'inferior', caj),
        if (x.estufa == 'parrilla') ('estufa', 'Parrilla', 'inferior', x.anchoEstufa) else if (x.huecoEstufa > 0) ('estufa', 'Estufa', 'hueco', x.huecoEstufa),
        if (x.huecoInferior > 0) ('hueco', 'Hueco', 'hueco', x.huecoInferior),
      ],
    ],
    x.posiciones,
    x.inferiores ? ('Gabinetes', 'inferior') : ('Sin inferiores', 'libre'),
  );
}

/// Lo que hay arriba. El espacio sin superiores va sobre la estufa, si hay.
List<Colocada> filaArriba(Modelo m, Muro x) {
  final pos = {...x.posiciones};
  final estufa = filaAbajo(m, x).where((y) => y.clave == 'estufa').firstOrNull;
  if (estufa != null) pos.putIfAbsent('sinSuperior', () => (estufa.ini + estufa.fin - x.sinSuperior) / 2);
  return _fila(
    x,
    x.segmentoPunta(m, x.izquierda, abajo: false),
    x.segmentoPunta(m, x.derecha, abajo: false),
    x.barra == null ? null : Segmento('Sobre la barra', x.barra!.ocupaArriba, 'libre'),
    [
      if (x.superiores && x.sinSuperior > 0) ('sinSuperior', 'Sin superior', 'libre', x.sinSuperior),
      for (final (i, r) in x.repisas.indexed)
        if (r.enLugarDeSuperiores && r.cant > 0 && r.ancho > 0) ('repisa$i', r.esMensula ? 'Ménsulas' : 'Repisas', 'repisa', r.ancho),
    ],
    pos,
    x.superiores ? ('Superiores', 'superior') : ('Sin superiores', 'libre'),
  );
}

/// Una pieza vista desde arriba.
class CajaMuro {
  final Rect r;
  final String clase;
  final String texto;
  final Rect? ele; // segunda parte de una pieza en L
  final String clave; // tarja, estufa, cajoneras...
  const CajaMuro(this.r, this.clase, [this.texto = '', this.ele, this.clave = '']);
  Iterable<Rect> get partes => [r, ?ele];
}

/// Geometría en pulgadas: x a lo largo del muro, y hacia el cuarto (0 = pared).
class GeometriaMuro {
  final cajas = <CajaMuro>[];
  final paredes = <Rect>[];
  final vuelos = <Rect>[];
  final superiores = <CajaMuro>[]; // línea punteada
  late final List<Colocada> abajo;
  late final List<Colocada> arriba;
  final sillas = <Offset>[];
  final Set<int> unidas;
  late Rect area;

  /// [unidas]: puntas (0 izquierda, 1 derecha) que hacen esquina con otro muro del plano.
  /// [tapadas]: puntas cuya esquina ya dibuja el otro muro.
  GeometriaMuro(Modelo m, Muro x, {this.unidas = const {}, Set<int> tapadas = const {}}) {
    final b = x.barra;
    final l = x.largo;
    bool barraEn(bool der) => b != null && b.derecha == der;

    // Pared principal: se alarga donde la barra sale de ella y termina donde sigue derecho.
    final sale = b != null && b.saleDelMuro;
    final izqExtra = sale && !b.derecha ? 26.0 : 0.0;
    final derExtra = sale && b.derecha ? 26.0 : 0.0;
    paredes.add(Rect.fromLTRB(unidas.contains(0) ? -grueso : -izqExtra, -grueso, l + (unidas.contains(1) ? grueso : derExtra), 0));

    double punta(Punta p, bool der) {
      final a = x.anchoPunta(m, p, abajo: true);
      Rect r(double u0, double u1, double y0, double y1) => der ? Rect.fromLTRB(l - u1, y0, l - u0, y1) : Rect.fromLTRB(u0, y0, u1, y1);
      final conPared = !unidas.contains(der ? 1 : 0) && p.tipo != TipoPunta.libre && !(barraEn(der) && b!.forma != FormaBarra.pegada);
      if (conPared) paredes.add(der ? Rect.fromLTRB(l, -grueso, l + grueso, 42) : Rect.fromLTRB(-grueso, -grueso, 0, 42));
      switch (p.tipo) {
        case TipoPunta.esquinero || TipoPunta.esquinaOtroMuro:
          if (tapadas.contains(der ? 1 : 0)) break;
          final c = p.tipo == TipoPunta.esquinero ? 'esquinero' : 'esquina';
          cajas.add(CajaMuro(r(0, a, 0, 24), c, 'Esquina\n${_n(a)}″', r(0, 24, 0, 36)));
        case TipoPunta.torre:
          cajas.add(CajaMuro(r(0, a, 0, p.fondo), 'torre', 'Torre\n${_n(a)}″'));
        case TipoPunta.hueco:
          cajas.add(CajaMuro(r(0, a, 0, 28), 'hueco', '${p.refri ? 'Refri' : 'Hueco'}\n${_n(a)}″'));
        default:
      }
      return a;
    }

    final x0 = punta(x.izquierda, false);
    final x1 = l - punta(x.derecha, true);
    if (b != null) {
      final ini = b.derecha ? x1 : x0;
      // u = distancia desde la punta hacia adentro del muro.
      Rect r(double u0, double u1, double y0, double y1) => b.derecha ? Rect.fromLTRB(ini - u1, y0, ini - u0, y1) : Rect.fromLTRB(ini + u0, y0, ini + u1, y1);
      Offset o(double u, double y) => Offset(b.derecha ? ini - u : ini + u, y);
      final f = b.fondo, lg = math.max(b.largo, f);
      final texto = 'Barra\n${_n(b.largo)}″';
      final v = b.segundoNivel ? b.fondoNivel : b.vuelo;
      void afuera(Rect z) => b.segundoNivel ? cajas.add(CajaMuro(z, 'nivel', '+${_n(b.altoNivel)}″')) : vuelos.add(z);
      switch (b.forma) {
        case FormaBarra.peninsula || FormaBarra.vuelta:
          final desde = b.conEsquinero ? math.min(36.0, lg) : 0.0;
          final vuelta = b.daVuelta ? math.max(b.largoVuelta, f) : 0.0;
          if (v > 0) afuera(r(-v, 0, 0, lg + (b.daVuelta ? v : 0)));
          if (v > 0 && b.daVuelta) afuera(r(0, vuelta, lg, lg + v));
          if (b.conEsquinero) {
            cajas.add(CajaMuro(r(0, b.ocupaAbajo, 0, 24), 'esquinero', 'Esq.', r(0, f, 0, desde)));
          }
          final alto = b.daVuelta && b.cabeEquipo ? lg - 36 : lg;
          if (alto > desde) cajas.add(CajaMuro(r(0, f, desde, b.daVuelta && !b.cabeEquipo ? lg - f : alto), 'barra', texto));
          if (b.daVuelta) {
            if (b.cabeEquipo) {
              cajas.add(CajaMuro(r(0, math.min(36, vuelta), lg - f, lg), 'esquinero', 'Esq.', r(0, f, lg - 36, lg)));
            }
            final u0 = b.cabeEquipo ? 36.0 : 0.0;
            if (vuelta > u0) cajas.add(CajaMuro(r(u0, vuelta, lg - f, lg), 'barra', 'Vuelta ${_n(b.largoVuelta)}″'));
          }
          for (var y = math.max(34.0, desde); y < lg - 6; y += 22) {
            sillas.add(o(-v - 7, y));
          }
          if (b.daVuelta) {
            for (var u = 14.0; u < vuelta - 4; u += 22) {
              sillas.add(o(u, lg + v + 7));
            }
          }
        case FormaBarra.recta:
          final y0 = 24 - f;
          final dir = Rect.fromLTRB(b.derecha ? l : -lg, y0, b.derecha ? l + lg : 0, 24);
          if (v > 0) afuera(Rect.fromLTRB(dir.left, y0 - v, dir.right, y0));
          cajas.add(CajaMuro(dir, 'barra', texto));
          for (var s = 14.0; s < lg - 4; s += 22) {
            sillas.add(Offset(dir.left + s, y0 - v - 7));
          }
        case FormaBarra.pegada:
          final nv = b.segundoNivel ? math.min(b.fondoNivel, f * .5) : 0.0;
          cajas.add(CajaMuro(r(0, lg, nv, f), 'barra', texto));
          if (nv > 0) cajas.add(CajaMuro(r(0, lg, 0, nv), 'nivel', '+${_n(b.altoNivel)}″'));
          for (var u = 14.0; u < lg - 4; u += 22) {
            sillas.add(o(u, f + 8));
          }
      }
    }
    abajo = filaAbajo(m, x);
    arriba = filaArriba(m, x);
    for (final y in abajo) {
      if (y.dePunta || y.clase == 'libre' || y.ancho <= 0) continue;
      final alto = y.clase == 'hueco' ? 25.0 : x.fondoInferior;
      cajas.add(CajaMuro(Rect.fromLTRB(y.ini, 0, y.fin, alto), y.clase, '${y.nombre}\n${_n(y.ancho)}″', null, y.clave));
    }
    for (final y in arriba) {
      final r = Rect.fromLTRB(y.ini, 0, y.fin, y.clase == 'repisa' ? 10 : x.fondoSuperior);
      switch (y.clase) {
        case 'superior' || 'repisa':
          superiores.add(CajaMuro(r, y.clase, y.nombre));
        case 'esquinero':
          // En L: 24″ en cada muro.
          final f = x.fondoSuperior;
          superiores.add(CajaMuro(r, y.clase, y.nombre, y.ini < 1 ? Rect.fromLTRB(0, 0, f, 24) : Rect.fromLTRB(l - f, 0, l, 24)));
      }
    }
    var a = paredes.first;
    for (final r in [...paredes, ...vuelos, for (final c in cajas) c.r, for (final s in sillas) Rect.fromCircle(center: s, radius: 6)]) {
      a = a.expandToInclude(r);
    }
    area = Rect.fromLTRB(a.left - 2, a.top - 14, a.right + 2, a.bottom + 2);
  }
}

/// Un muro puesto en el plano. [rumbo] en cuartos de vuelta: 0 = al fondo, 1 = a la derecha, 3 = a la izquierda, 2 = enfrente.
class MuroPlanta {
  final int indice;
  final Muro muro;
  final GeometriaMuro geo;
  final int rumbo;
  final Offset origen;
  final int grupo; // muros unidos entre sí
  final bool unido;
  const MuroPlanta(this.indice, this.muro, this.geo, this.rumbo, this.origen, this.grupo, this.unido);

  Offset punto(double u, double v) => _punto(origen, rumbo, u, v);
  Rect rect(Rect r) => Rect.fromPoints(punto(r.left, r.top), punto(r.right, r.bottom));
  Iterable<Rect> get ocupado => geo.cajas.expand((c) => c.partes).map(rect);
}

const _avance = [Offset(1, 0), Offset(0, 1), Offset(-1, 0), Offset(0, -1)];
Offset _punto(Offset o, int h, double u, double v) => o + _avance[h % 4] * u + _avance[(h + 1) % 4] * v;

/// Isla, torre o mueble suelto en el plano.
class MueblePlanta {
  final Tramo tramo;
  final Rect r;
  final String clase;
  final String nombre;
  final Rect? vuelo;
  final List<Offset> sillas;
  final bool dentro; // false = no se sabe dónde va y se dibuja abajo, fuera del cuarto
  const MueblePlanta(this.tramo, this.r, this.clase, this.nombre, this.vuelo, this.sillas, this.dentro);
}

/// Separación supuesta entre dos muros de frente, mientras no se capture.
const double separacionSupuesta = 96;

class PlantaCocina {
  final muros = <MuroPlanta>[];
  final muebles = <MueblePlanta>[];
  final avisos = <String>[];

  /// Distancia entre muros de frente: puntos, pulgadas y si es supuesta.
  final distancias = <(Offset, Offset, double, bool)>[];
  Rect area = Rect.zero;

  PlantaCocina(Modelo m, List<Muro> todos, List<Tramo> sueltos) {
    final con = [
      for (final (i, x) in todos.indexed)
        if (x.largo > 0) (i, x),
    ];
    for (final x in todos.where((x) => x.largo <= 0)) {
      avisos.add('${x.nombre}: falta su medida para dibujarlo.');
    }
    if (con.isNotEmpty) _ponerMuros(m, [for (final x in con) x.$2], [for (final x in con) x.$1]);
    _ponerMuebles(m, sueltos);
    final rs = [
      for (final x in muros)
        ...[...x.geo.paredes, ...x.geo.vuelos, for (final c in x.geo.cajas) ...c.partes, for (final s in x.geo.sillas) _silla(s)].map(x.rect),
      for (final y in muebles) ...[y.r, ?y.vuelo, for (final s in y.sillas) _silla(s)],
    ];
    if (rs.isNotEmpty) area = rs.reduce((a, b) => a.expandToInclude(b));
  }

  static Rect _silla(Offset s) => Rect.fromCircle(center: s, radius: 6);
  static bool _esquina(Punta p) => p.tipo == TipoPunta.esquinero || p.tipo == TipoPunta.esquinaOtroMuro;

  void _ponerMuros(Modelo m, List<Muro> xs, List<int> indices) {
    final n = xs.length;
    // Con quién se une cada muro: (muro anterior, punta de aquel). La punta 2 es "de frente".
    final con = List<(int, int)?>.filled(n, null);
    final usadas = <(int, int)>{};
    bool libre(int i, int lado) => !usadas.contains((i, lado));
    void unir(int i, int j, int lado) {
      con[i] = (j, lado);
      usadas
        ..add((j, lado))
        ..add((i, 1 - lado));
    }

    for (var i = 1; i < n; i++) {
      switch (xs[i].union) {
        case UnionMuro.derecha when libre(i - 1, 1):
          unir(i, i - 1, 1);
        case UnionMuro.izquierda when libre(i - 1, 0):
          unir(i, i - 1, 0);
        case UnionMuro.derecha || UnionMuro.izquierda:
          avisos.add('${xs[i].nombre}: esa punta de ${xs[i - 1].nombre} ya está unida con otro muro.');
        case UnionMuro.enfrente:
          con[i] = (i - 1, 2);
        case UnionMuro.aparte:
          break;
        case UnionMuro.automatica:
          // Primero las esquinas marcadas en los dos muros; luego las marcadas solo en uno.
          for (final exacta in [true, false]) {
            for (var j = i - 1; j >= 0 && con[i] == null; j--) {
              for (final lado in [1, 0]) {
                final a = xs[j].puntas[lado], b = xs[i].puntas[1 - lado];
                final va = exacta ? _esquina(a) && _esquina(b) : _esquina(a) && b.tipo == TipoPunta.nada || _esquina(b) && a.tipo == TipoPunta.nada;
                if (va && con[i] == null && libre(j, lado) && libre(i, 1 - lado)) unir(i, j, lado);
              }
            }
          }
      }
    }

    // Rumbo de cada muro contra el primero de su grupo.
    final grupo = List.filled(n, 0), rumbo = List.filled(n, 0);
    var grupos = 0;
    for (var i = 0; i < n; i++) {
      final c = con[i];
      if (c == null) {
        grupo[i] = grupos++;
      } else {
        grupo[i] = grupo[c.$1];
        rumbo[i] = (rumbo[c.$1] + const [3, 1, 2][c.$2]) % 4;
      }
    }

    var abajo = 0.0;
    for (var g = 0; g < grupos; g++) {
      final suyos = [
        for (var i = 0; i < n; i++)
          if (grupo[i] == g) i,
      ];
      // El muro con vecinos en las dos puntas (el de en medio de una "U") va al fondo.
      final fondo = suyos.firstWhere((i) => !libre(i, 0) && !libre(i, 1), orElse: () => suyos.first);
      final origen = <int, Offset>{suyos.first: Offset.zero};
      int h(int i) => (rumbo[i] - rumbo[fondo] + 4) % 4;
      for (final i in suyos.skip(1)) {
        final (j, lado) = con[i]!;
        final a = xs[j], o = origen[j]!;
        origen[i] = switch (lado) {
          1 => _punto(o, h(j), a.largo, 0),
          0 => o - _avance[h(i)] * xs[i].largo,
          _ => _punto(o, h(j), a.largo, xs[i].separacion ?? separacionSupuesta),
        };
      }
      final puestos = [
        for (final i in suyos)
          () {
            final unidas = {
              for (final lado in [0, 1])
                if (!libre(i, lado)) lado,
            };
            return MuroPlanta(indices[i], xs[i], GeometriaMuro(m, xs[i], unidas: unidas, tapadas: _tapadas(xs, con, i)), h(i), origen[i]!, g, suyos.length > 1);
          }(),
      ];
      // El primer grupo parte del muro del fondo; los demás van abajo, separados.
      Rect caja(MuroPlanta x) => x.rect(x.geo.area);
      final total = puestos.map(caja).reduce((a, b) => a.expandToInclude(b));
      final mover = g == 0 ? -origen[fondo]! : Offset(-total.left, abajo + 60 - total.top);
      for (final x in puestos) {
        muros.add(MuroPlanta(x.indice, x.muro, x.geo, x.rumbo, x.origen + mover, g, x.unido));
      }
      abajo = math.max(abajo, total.bottom + mover.dy);
      if (g > 0) {
        final x = xs[suyos.first];
        if (x.union == UnionMuro.automatica) avisos.add('${x.nombre} no tiene esquina con otro muro y se dibuja aparte. En "Acomodar" puedes decir cómo va.');
      }
    }
    muros.sort((a, b) => a.indice.compareTo(b.indice));

    for (var i = 0; i < n; i++) {
      final c = con[i];
      if (c == null) continue;
      final (j, lado) = c;
      if (lado == 2) {
        // A un lado de los muros, para no tapar los muebles.
        final a = muros[j], u = a.muro.largo + 16, d = xs[i].separacion ?? separacionSupuesta;
        distancias.add((a.punto(u, 0), a.punto(u, d), d, xs[i].separacion == null));
        continue;
      }
      final a = xs[j].puntas[lado], b = xs[i].puntas[1 - lado];
      final par = '${xs[j].nombre} y ${xs[i].nombre}';
      if (a.tipo == TipoPunta.esquinero && b.tipo == TipoPunta.esquinero) {
        avisos.add('$par: el esquinero está marcado en los dos muros; déjalo solo en uno.');
      } else if (a.tipo == TipoPunta.esquinaOtroMuro && b.tipo == TipoPunta.esquinaOtroMuro) {
        avisos.add('$par: la esquina no tiene esquinero en ninguno de los dos muros.');
      } else if (!_esquina(a) || !_esquina(b)) {
        avisos.add('$par: marca la esquina en los dos muros para que se resten sus medidas.');
      }
    }
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        if (grupo[i] == grupo[j] && _encimados(muros[i].ocupado, muros[j].ocupado) && !avisos.any((a) => a.startsWith('${xs[i].nombre} y ${xs[j].nombre}:'))) {
          avisos.add('${xs[i].nombre} y ${xs[j].nombre}: sus muebles se enciman en el plano; revisa las medidas.');
        }
      }
      final piezas = muros[i].geo.abajo.where((y) => y.clave.isNotEmpty).fold(0.0, (a, y) => a + y.ancho);
      final cabe = xs[i].netoInferior(m) + xs[i].huecoEstufa + xs[i].huecoInferior;
      if (xs[i].inferiores && cabe >= 0 && piezas > cabe + 0.01) avisos.add('${xs[i].nombre}: la tarja, la estufa y las cajoneras no caben juntas.');
    }
    // Cuarto cerrado con cuatro muros: el último debe llegar al primero.
    for (var g = 0; g < grupos; g++) {
      final s = [
        for (var i = 0; i < n; i++)
          if (grupo[i] == g) muros[i],
      ];
      final ini = s.where((x) => _esquina(x.muro.izquierda) && !x.geo.unidas.contains(0)).toList();
      final fin = s.where((x) => _esquina(x.muro.derecha) && !x.geo.unidas.contains(1)).toList();
      if (s.length == 4 && ini.length == 1 && fin.length == 1) {
        final d = (fin.first.punto(fin.first.muro.largo, 0) - ini.first.origen).distance;
        if (d > 1) avisos.add('Los cuatro muros no cierran por ${_n(d)}″; revisa sus medidas.');
      }
    }
  }

  /// Puntas cuya esquina dibuja el muro vecino, que es el que lleva el esquinero.
  static Set<int> _tapadas(List<Muro> xs, List<(int, int)?> con, int i) {
    final out = <int>{};
    void ver(int mia, Punta otra) {
      if (xs[i].puntas[mia].tipo == TipoPunta.esquinaOtroMuro && otra.tipo == TipoPunta.esquinero) out.add(mia);
    }

    for (final (k, c) in con.indexed) {
      if (c == null || c.$2 == 2) continue;
      if (k == i) ver(1 - c.$2, xs[c.$1].puntas[c.$2]);
      if (c.$1 == i) ver(c.$2, xs[k].puntas[1 - c.$2]);
    }
    return out;
  }

  static bool _encimados(Iterable<Rect> a, Iterable<Rect> b, [double margen = -1]) => a.any((x) => b.any((y) => x.inflate(margen).overlaps(y)));

  /// Lo que se para en el piso; ménsulas, superiores y paneles sueltos no salen en la planta.
  static bool enPiso(Tramo t) => switch (t.tipo) {
    TipoTramo.isla || TipoTramo.inferior || TipoTramo.torre || TipoTramo.refri => true,
    TipoTramo.especial => t.tipoGab != 'W',
    _ => false,
  };

  void _ponerMuebles(Modelo m, List<Tramo> sueltos) {
    final fondo = muros.where((x) => x.grupo == 0 && x.rumbo == 0).firstOrNull;
    final ocupado = [for (final x in muros) ...x.ocupado];
    var fila = 0.0;
    final base = [for (final x in muros) x.rect(x.geo.area).bottom].fold(0.0, math.max) + 40;
    for (final t in sueltos.where(enPiso)) {
      final pieza = t.tipo == TipoTramo.torre ? m.porClave[t.clave] : null;
      final uno = pieza?.ancho ?? (t.largoPulg + (t.tipo == TipoTramo.refri ? t.costados * .75 : 0));
      var a = t.tipo == TipoTramo.isla || t.tipo == TipoTramo.inferior ? t.largoPulg : uno * t.cant;
      var f = pieza?.fondo ?? t.fondo;
      if (a <= 0 || f <= 0) continue;
      final isla = t.tipo == TipoTramo.isla;
      final v = isla ? (t.segundoNivel ? t.fondoNivel : t.vuelo) : 0.0;
      if (t.plantaGirado) (a, f) = (f, a);
      var dentro = true;
      double x, y;
      if (t.plantaX != null && t.plantaY != null) {
        (x, y) = (t.plantaX!, t.plantaY!);
      } else if (isla && fondo != null) {
        // En medio de lo que queda libre frente al muro del fondo, con 42″ de paso.
        bool lado(int r) => muros.any((z) => z.grupo == 0 && z.unido && z.rumbo == r);
        final x0 = lado(3) ? 25.0 : 0.0, x1 = fondo.muro.largo - (lado(1) ? 25.0 : 0.0);
        x = ((x0 + x1 - a) / 2).roundToDouble();
        y = fondo.muro.fondoInferior + 42;
        Rect r() => Rect.fromLTWH(x, y, a, f + v);
        while (y < 400 && _encimados([r()], [...ocupado, for (final z in muebles) z.r], 24)) {
          y += 6;
        }
      } else {
        dentro = false;
        (x, y) = (fila, base);
        fila += a + 16;
      }
      final r = Rect.fromLTWH(x, y, a, f);
      final vuelo = v <= 0
          ? null
          : (t.plantaGirado ? Rect.fromLTRB(r.right, r.top, r.right + v, r.bottom) : Rect.fromLTRB(r.left, r.bottom, r.right, r.bottom + v));
      final largo = t.plantaGirado ? f : a;
      final sillas = [
        if (v >= 8)
          for (var s = 14.0; s < largo - 4; s += 22) t.plantaGirado ? Offset(r.right + v + 7, r.top + s) : Offset(r.left + s, r.bottom + v + 7),
      ];
      final nombre = t.nombre.isEmpty ? t.tipo.titulo : t.nombre;
      if (dentro && _encimados([r], ocupado)) avisos.add('$nombre se encima con los muebles de un muro; muévela en "Acomodar".');
      muebles.add(MueblePlanta(t, r, isla ? 'barra' : (t.tipo == TipoTramo.inferior ? 'inferior' : 'torre'), nombre, vuelo, sillas, dentro));
    }
  }
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
