// Gabinetes especiales con medidas libres (bloque "GAB. ESP." de la hoja COT).
//
// Réplica de las fórmulas de la hoja BDD del Cotizador 6.68 (columnas U a CZ)
// para los tipos Base (B), Wall (W), Torre (T) y Pantry (BP). Con estas mismas
// fórmulas el Excel calcula las piezas del catálogo, así que también sirven
// para sacar una pieza del catálogo con otro fondo (15″, 20″, 23″) o sin puertas.

import '../modelo/modelo.dart';

/// Constantes de la hoja LIS.
class _K {
  static const ca = 1.25;
  static const dc = 1.5;
  static const lc = 19.75;
  static const bk = 1.0625;
  static const k = 8.0;
  static const lc18 = 15.75;
}

/// Alto de cajón por número de rieles (LIS Alt_cajon, cajones normales).
const _altoCajon = {1: 5.25, 2: 18.0, 3: 19.5, 4: 21.0, 5: 26.25, 6: 31.5, 7: 36.75};

const tiposEspecial = {'B': 'Base', 'W': 'Superior (wall)', 'T': 'Torre', 'BP': 'Alacena (pantry)'};

/// Bisagras por puerta según el alto (2 hasta 40″, 3 hasta 60″, 4 arriba).
int bisagrasPorPuerta(double alto) => alto <= 40 ? 2 : (alto <= 60 ? 3 : 4);

/// Calcula una pieza con las fórmulas de BDD.
/// [rieles] = cajones con riel lento, [rielesSimples] = cajones con riel sencillo.
Pieza piezaParametrica({
  required String tipo,
  required double ancho,
  required double alto,
  required double fondo,
  double entrepanos = 0,
  double bisagras = 0,
  double bisEasy = 0,
  double bisDiag = 0,
  double rieles = 0,
  double rielesSimples = 0,
  double push = 0,
  double piston = 0,
  int clave = -1,
  String codigo = 'ESP',
  String descripcion = '',
  double factorHoras = 1.05,
  double? cajonesConCaja,
  bool drawer = false,
  bool trasero = true,
}) {
  final f = tipo, g = ancho, j = alto, l = fondo, m = entrepanos;
  final n = bisEasy, o = bisDiag, p = bisagras, q = rieles, r = rielesSimples, s = push, t = piston;
  const ca = _K.ca, k = _K.k, dc = _K.dc, bk = _K.bk;
  final lcF = l == 24 ? _K.lc : _K.lc18;

  final w = 2 * l * j; // U + V: costados
  final x = (g - ca) * l; // piso / techo
  final y = f == 'B' ? (g - ca) * k * 2 : x;
  final z = x + y;
  final ac = trasero && (f == 'B' || f == 'BP' || f == 'W') ? (j - ca) * (g - ca) : 0.0; // trasero
  final ae = ac + z + w;
  final af = (g - ca) * (l - dc) * m; // entrepaños
  final ag = (m + n + o + p + q + r + s + t) > 0 ? g * j : 0.0; // frentes
  final cajones = cajonesConCaja ?? (q + r);
  double aj = 0, am = 0, an = 0;
  final alt = drawer ? (cajones.round() == 2 ? 10.5 : null) : _altoCajon[cajones.round()];
  if (cajones > 0 && alt != null) {
    aj = 2 * alt * lcF;
    final akv = alt * ((g - 1) - bk);
    am = 2 * akv;
  }
  if (cajones > 0) an = ((g - ca) - bk) * lcF * cajones; // fondos de cajón
  final ap = f.startsWith('B') ? k * g : 0.0; // zoclo de triplay

  final blancaPie2 = (ae + af) / 144;
  final hColor = ag / 144 / 48;
  final hBlanca12 = (am + aj) / 144 / 32;
  final hMdf14 = an / 144 / 32;
  final hTriplay = ap / 144 / 32;

  final bs = ((l * 6) + ((g - ca) * 2)) / 12;
  final entre = (((g - ca) * 2) + ((l - dc) * 2)) * m / 12;
  final bt = f == 'T' ? entre + bs : entre;
  final bu = l == 24 ? ((_K.lc * 2) + ((g - 1) * 2)) * cajones / 12 : ((_K.lc18 * 2) + ((g - 1) * 2)) * cajones / 12;
  final bv = bs + bt + bu;
  final by = ((g * 2) + (j * 2) + (2 * cajones * g) + (drawer ? j * 2 : 0)) / 12 + ((g * 2) + (j * (drawer ? 3 : 2))) / 12;

  double chilillo2;
  if (f == 'B') {
    chilillo2 = g < 13 ? 18 : (g < 25 ? 20 : (g < 49 ? 22 : 20));
  } else if (f == 'W') {
    chilillo2 = g < 13 ? 16 : (g < 25 ? 18 : (g < 49 ? 20 : 20));
  } else if (f == 'BP') {
    chilillo2 = g < 13 ? 20 : (g < 25 ? 22 : (g < 49 ? 24 : 20));
  } else {
    chilillo2 = 20;
  }
  final chilillo15 = f == 'B' ? (g < 13 ? 8.0 : (g < 25 ? 10.0 : (g < 49 ? 12.0 : 12.0))) : 12.0;

  double horas;
  if (o + p + q + r == 0) {
    horas = 1;
  } else {
    horas = (r + q) + (o / 2) * 0.25 + (p / 2) * 0.25 + ((f == 'BP' || f == 'T') ? 2 : 0) + (f == 'W' ? 1.5 : 0.8);
  }

  return Pieza({
    'grupo': 'gabinete',
    'clave': clave,
    'codigo': codigo,
    'descripcion': descripcion.isEmpty ? '${tiposEspecial[f] ?? f} ${_n(g)}″ × ${_n(j)}″ × ${_n(l)}″' : descripcion,
    'tipo': f,
    'B': g,
    'H': j,
    'P': l,
    'entrepanos': m,
    'bisEasy': n,
    'bisDiag': o,
    'bisagras': p,
    'rieles': q,
    'rielesSimples': r,
    'push': s,
    'piston': t,
    'blancaPie2': blancaPie2,
    'hBlanca58': blancaPie2 / 32,
    'hColor': hColor,
    'hBlanca12': hBlanca12,
    'hMdf14': hMdf14,
    'hTriplay': hTriplay,
    'hFormaica': 0.0,
    'hAluminio': hTriplay,
    'ccGab': bs,
    'ccEntre': bt,
    'ccCajon': bu,
    'ccBlanco': bv,
    'ccColor': by,
    'chilillo2': chilillo2,
    'chilillo15': chilillo15,
    'chilillo1': 8.0,
    'chilillo58': p * 4 + q * 8 + r * 8 + t * 2 + o * 4 + n * 4,
    'clavos': q * 12 + r * 12,
    'taquete': 4.0,
    'pija': 4.0,
    'tapas': 16.0,
    'topes': p + q * 2 + r * 2,
    'soportes': m * 4,
    'estopa': 90.0,
    'unirapid': cajones > 0 ? 35.0 : 0.0,
    'thinner': 450.0,
    'siliconB': 80.0,
    'siliconT': 20.0,
    'plaster': m > 0 ? 24.0 : 0.0,
    'resanador': n > 0 ? 24.0 : 0.0,
    'lacaN': 20.0,
    'lacaB': 20.0,
    'lacaA': 20.0,
    'lacaR': 20.0,
    'spray': f.startsWith('B') ? 0.03 * g : 0.0,
    'discoSierra': 0.009,
    'discoPanel': 0.009,
    'pegCantos': 0.003,
    'horas': horas,
    'factorHoras': factorHoras,
    'especial': factorHoras != 1 ? 1.0 : 0.0,
    'drawer': 'No',
    'cd': drawer ? 'Si' : 'No',
    'pantry': '',
  });
}

/// La misma pieza del catálogo con otro fondo, sin puertas o sin cajones.
/// Solo para tipos B, W, T y BP; para los demás devuelve null.
Pieza? variante(Pieza base, {double? fondo, bool sinPuertas = false}) {
  if (!tiposEspecial.containsKey(base.tipo)) return null;
  // Microondas, especieros y cajoneras especiales tienen reglas propias en el Excel.
  if (RegExp(r'^(M|ES|CB|CE)').hasMatch(base.codigo)) return null;
  final fd = fondo ?? base.fondo;
  final cambiaFondo = (fd - base.fondo).abs() > 0.01;
  final v = piezaParametrica(
    tipo: base.tipo,
    ancho: base.ancho,
    alto: base.alto,
    fondo: fd,
    entrepanos: base.n('entrepanos'),
    bisagras: sinPuertas ? 0 : base.n('bisagras'),
    bisEasy: sinPuertas ? 0 : base.n('bisEasy'),
    bisDiag: sinPuertas ? 0 : base.n('bisDiag'),
    rieles: base.n('rieles'),
    rielesSimples: base.n('rielesSimples'),
    push: sinPuertas ? 0 : base.n('push'),
    piston: sinPuertas ? 0 : base.n('piston'),
    clave: base.clave,
    codigo: '${base.codigo}${cambiaFondo ? '·F${_n(fd)}' : ''}${sinPuertas ? '·abierto' : ''}',
    descripcion: '${base.descripcion}${cambiaFondo ? ' · fondo ${_n(fd)}″' : ''}${sinPuertas ? ' · sin puertas' : ''}',
    factorHoras: 1,
    // En el catálogo solo los rieles lentos llevan caja de cajón.
    cajonesConCaja: base.n('rieles'),
    drawer: base.toJson()['cd'] == 'Si',
  );
  // El catálogo usa su propia regla de horas y de spray (por código): se
  // conservan. Sin puertas se usan las horas de la regla de especiales (1 h si
  // no lleva cajones), que es como el Excel cobra una torre abierta.
  final j = v.toJson();
  if (!sinPuertas) j['horas'] = base.n('horas');
  j['spray'] = base.n('spray');
  return Pieza(j);
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
