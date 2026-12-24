// Propuesta de muebles leída de un plano. Los campos son los de
// servidor/plano/src/esquema.js: si cambia uno, cambia el otro.

import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/closet.dart';
import '../motor/extras.dart';
import '../motor/tramos.dart';

enum MuroPlano { fondo, izquierdo, derecho, frente, isla }

extension MuroPlanoTexto on MuroPlano {
  String get titulo => switch (this) {
    MuroPlano.fondo => 'Muro del fondo',
    MuroPlano.izquierdo => 'Muro izquierdo',
    MuroPlano.derecho => 'Muro derecho',
    MuroPlano.frente => 'Muro del acceso',
    MuroPlano.isla => 'Isla',
  };
}

enum TipoMueble { torre, base, superior, tocador, repisa }

extension TipoMuebleTexto on TipoMueble {
  String get titulo => switch (this) {
    TipoMueble.torre => 'Torre o clóset',
    TipoMueble.base => 'Mueble bajo',
    TipoMueble.superior => 'Superior',
    TipoMueble.tocador => 'Tocador',
    TipoMueble.repisa => 'Repisa o ménsula',
  };
}

double _d(dynamic v, [double sin = 0]) => (v as num?)?.toDouble() ?? sin;
int _i(dynamic v) => math.max(0, (v as num?)?.round() ?? 0);
T _enum<T extends Enum>(List<T> valores, dynamic v, T sin) => valores.where((x) => x.name == v).firstOrNull ?? sin;

class MueblePropuesto {
  String nombre;
  MuroPlano muro;
  TipoMueble tipo;
  double separacion; // pulgadas vacías antes del mueble
  double ancho, alto, fondo;
  double desdePiso;
  int puertas, cajones, entrepanos, tubos;
  double ocultoEnEsquina; // parte del ancho que tapa el mueble de otro muro
  Set<String> porConfirmar; // ancho, alto, fondo
  String nota;

  MueblePropuesto({
    this.nombre = 'Mueble',
    this.muro = MuroPlano.fondo,
    this.tipo = TipoMueble.torre,
    this.separacion = 0,
    this.ancho = 24,
    this.alto = 84,
    this.fondo = 21,
    this.desdePiso = 0,
    this.puertas = 1,
    this.cajones = 0,
    this.entrepanos = 1,
    this.tubos = 0,
    this.ocultoEnEsquina = 0,
    Set<String>? porConfirmar,
    this.nota = '',
  }) : porConfirmar = porConfirmar ?? {};

  factory MueblePropuesto.fromJson(Map<String, dynamic> j) => MueblePropuesto(
    nombre: j['nombre'] ?? 'Mueble',
    muro: _enum(MuroPlano.values, j['muro'], MuroPlano.fondo),
    tipo: _enum(TipoMueble.values, j['tipo'], TipoMueble.torre),
    separacion: math.max(0, _d(j['separacion'])),
    ancho: _d(j['ancho']),
    alto: _d(j['alto']),
    fondo: _d(j['fondo']),
    desdePiso: math.max(0, _d(j['desdePiso'])),
    puertas: _i(j['puertas']),
    cajones: _i(j['cajones']),
    entrepanos: _i(j['entrepanos']),
    tubos: _i(j['tubos']),
    ocultoEnEsquina: math.max(0, _d(j['ocultoEnEsquina'])),
    porConfirmar: {for (final x in (j['medidasPorConfirmar'] ?? []) as List) x.toString()},
    nota: j['nota'] ?? '',
  );

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'muro': muro.name,
    'tipo': tipo.name,
    'separacion': separacion,
    'ancho': ancho,
    'alto': alto,
    'fondo': fondo,
    'desdePiso': desdePiso,
    'puertas': puertas,
    'cajones': cajones,
    'entrepanos': entrepanos,
    'tubos': tubos,
    'ocultoEnEsquina': ocultoEnEsquina,
    'medidasPorConfirmar': porConfirmar.toList(),
    'nota': nota,
  };

  MueblePropuesto copia() => MueblePropuesto.fromJson(toJson());

  /// Va colgado: no ocupa piso, así que no choca con los de abajo.
  bool get arriba => tipo == TipoMueble.superior || tipo == TipoMueble.repisa;
  bool get medidasCompletas => ancho > 0 && alto > 0 && fondo > 0;
  double get anchoVisible => math.max(0, ancho - ocultoEnEsquina);
  double medida(String cual) => switch (cual) {
    'ancho' => ancho,
    'alto' => alto,
    _ => fondo,
  };
}

class Duda {
  final String pregunta;
  final List<String> opciones;
  const Duda(this.pregunta, this.opciones);
}

class AcabadoPropuesto {
  final String linea, marca, color, jaladera, motivo;
  const AcabadoPropuesto({this.linea = '', this.marca = '', this.color = '', this.jaladera = 'Ninguna', this.motivo = ''});
}

/// Un mueble ya colocado en la planta, en pulgadas. El origen es el rincón izquierdo del fondo.
class Colocado {
  final MueblePropuesto mueble;
  final int numero;
  final double inicio; // pulgadas desde el arranque de su muro
  final Rect planta;
  const Colocado(this.mueble, this.numero, this.inicio, this.planta);
}

class Propuesta {
  String titulo, producto, resumen;
  Map<MuroPlano, double?> largos;
  List<MueblePropuesto> muebles;
  AcabadoPropuesto acabado;
  List<String> complementos;
  List<Duda> dudas;

  Propuesta({
    this.titulo = '',
    this.producto = 'Otros',
    this.resumen = '',
    Map<MuroPlano, double?>? largos,
    List<MueblePropuesto>? muebles,
    this.acabado = const AcabadoPropuesto(),
    List<String>? complementos,
    List<Duda>? dudas,
  }) : largos = largos ?? {},
       muebles = muebles ?? [],
       complementos = complementos ?? [],
       dudas = dudas ?? [];

  factory Propuesta.fromJson(Map<String, dynamic> j) {
    final a = (j['acabado'] ?? const {}) as Map;
    return Propuesta(
      titulo: j['titulo'] ?? '',
      producto: j['producto'] ?? 'Otros',
      resumen: j['resumen'] ?? '',
      largos: {for (final x in (j['muros'] ?? []) as List) _enum(MuroPlano.values, x['muro'], MuroPlano.fondo): (x['largo'] as num?)?.toDouble()},
      muebles: [for (final x in (j['muebles'] ?? []) as List) MueblePropuesto.fromJson(x)],
      acabado: AcabadoPropuesto(
        linea: a['linea'] ?? '',
        marca: a['marca'] ?? '',
        color: a['color'] ?? '',
        jaladera: a['jaladera'] ?? 'Ninguna',
        motivo: a['motivo'] ?? '',
      ),
      complementos: [for (final x in (j['complementos'] ?? []) as List) x.toString()],
      dudas: [
        for (final x in (j['dudas'] ?? []) as List) Duda(x['pregunta'] ?? '', [for (final o in (x['opciones'] ?? []) as List) o.toString()]),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'titulo': titulo,
    'producto': producto,
    'resumen': resumen,
    'muros': [
      for (final e in largos.entries) {'muro': e.key.name, 'largo': e.value},
    ],
    'muebles': [for (final x in muebles) x.toJson()],
    'acabado': {'linea': acabado.linea, 'marca': acabado.marca, 'color': acabado.color, 'jaladera': acabado.jaladera, 'motivo': acabado.motivo},
    'complementos': complementos,
    'dudas': [
      for (final x in dudas) {'pregunta': x.pregunta, 'opciones': x.opciones},
    ],
  };

  int get medidasPorConfirmar => muebles.fold(0, (a, x) => a + x.porConfirmar.length);
  List<MuroPlano> get murosUsados => [
    for (final x in MuroPlano.values)
      if (muebles.any((y) => y.muro == x)) x,
  ];

  /// Dónde empieza cada mueble en su muro. Los de arriba y los de piso se cuentan aparte.
  Map<MueblePropuesto, double> _inicios() {
    final avance = <(MuroPlano, bool), double>{};
    final out = <MueblePropuesto, double>{};
    for (final x in muebles) {
      final k = (x.muro, x.arriba);
      final ini = (avance[k] ?? 0) + x.separacion;
      out[x] = ini;
      avance[k] = ini + x.ancho;
    }
    return out;
  }

  /// Fondo del mueble lateral que ocupa la esquina con el muro del fondo (0 si está libre).
  double _esquina(MuroPlano lateral, bool arriba, Map<MueblePropuesto, double> ini) {
    final x = muebles.where((x) => x.muro == lateral && x.arriba == arriba).firstOrNull;
    if (x == null) return 0;
    final delFondo = muebles.where((y) => y.muro == MuroPlano.fondo && y.arriba == arriba).fold(0.0, (a, y) => math.max(a, y.fondo));
    return ini[x]! < delFondo - 0.01 ? x.fondo : 0;
  }

  double _fin(MuroPlano muro, bool arriba, Map<MueblePropuesto, double> ini) =>
      muebles.where((x) => x.muro == muro && x.arriba == arriba).fold(0.0, (a, x) => math.max(a, ini[x]! + x.ancho));

  /// Pulgadas ocupadas del muro, con la esquina que toma el lateral derecho.
  double _ocupado(MuroPlano muro, bool arriba, Map<MueblePropuesto, double> ini) {
    final f = _fin(muro, arriba, ini);
    return muro == MuroPlano.fondo && f > 0 ? f + _esquina(MuroPlano.derecho, arriba, ini) : f;
  }

  double _largo(MuroPlano muro, Map<MueblePropuesto, double> ini) =>
      math.max(largos[muro] ?? 0, math.max(_ocupado(muro, false, ini), _ocupado(muro, true, ini)));

  /// Coloca los muebles en la planta. Devuelve también el tamaño del cuarto.
  (List<Colocado>, double ancho, double largo) colocar() {
    final ini = _inicios();
    double fondoDe(MuroPlano x) => muebles.where((y) => y.muro == x).fold(0.0, (a, y) => math.max(a, y.fondo));
    final isla = muebles.where((x) => x.muro == MuroPlano.isla);
    final largoIsla = _fin(MuroPlano.isla, false, ini);
    var w = math.max(_largo(MuroPlano.fondo, ini), _largo(MuroPlano.frente, ini));
    // Sin muro del fondo, los laterales necesitan un pasillo para distinguirse en el dibujo.
    final laterales = fondoDe(MuroPlano.izquierdo) + fondoDe(MuroPlano.derecho);
    if (laterales > 0) w = math.max(w, laterales + 36);
    if (isla.isNotEmpty) w = math.max(w, laterales + largoIsla + 72);
    var h = math.max(_largo(MuroPlano.izquierdo, ini), _largo(MuroPlano.derecho, ini));
    h = math.max(h, fondoDe(MuroPlano.fondo) + (fondoDe(MuroPlano.frente) > 0 ? fondoDe(MuroPlano.frente) + 36 : 0));
    if (isla.isNotEmpty) h = math.max(h, fondoDe(MuroPlano.fondo) + 42 + fondoDe(MuroPlano.isla) + 36);

    final out = <Colocado>[];
    for (var i = 0; i < muebles.length; i++) {
      final x = muebles[i];
      final a = ini[x]!;
      final r = switch (x.muro) {
        MuroPlano.fondo => Rect.fromLTWH(a, 0, x.ancho, x.fondo),
        MuroPlano.izquierdo => Rect.fromLTWH(0, a, x.fondo, x.ancho),
        MuroPlano.derecho => Rect.fromLTWH(w - x.fondo, a, x.fondo, x.ancho),
        MuroPlano.frente => Rect.fromLTWH(a, h - x.fondo, x.ancho, x.fondo),
        MuroPlano.isla => Rect.fromLTWH((w - largoIsla) / 2 + a, fondoDe(MuroPlano.fondo) + 42, x.ancho, x.fondo),
      };
      out.add(Colocado(x, i + 1, a, r));
    }
    return (out, w, h);
  }

  /// Lo que no cuadra. Se revisa con cuentas, sin depender de la IA.
  List<String> avisos() {
    final out = <String>[];
    final ini = _inicios();
    for (final e in largos.entries) {
      final largo = e.value;
      if (largo == null || largo <= 0 || e.key == MuroPlano.isla) continue;
      final usado = math.max(_ocupado(e.key, false, ini), _ocupado(e.key, true, ini));
      if (usado == 0) continue;
      final dif = usado - largo;
      if (dif > 0.5) out.add('${e.key.titulo}: los muebles suman ${_n(usado)}″ y el muro mide ${_n(largo)}″. Se pasan ${_n(dif)}″.');
      if (dif < -0.5) out.add('${e.key.titulo}: los muebles suman ${_n(usado)}″ y el muro mide ${_n(largo)}″. Quedan ${_n(-dif)}″ libres.');
    }
    final (col, _, _) = colocar();
    for (var i = 0; i < col.length; i++) {
      for (var k = i + 1; k < col.length; k++) {
        final a = col[i], b = col[k];
        if (a.mueble.arriba != b.mueble.arriba || a.mueble.muro == b.mueble.muro) continue;
        final r = a.planta.intersect(b.planta);
        if (r.width > 0.5 && r.height > 0.5) out.add('Los muebles ${a.numero} y ${b.numero} se enciman en la esquina.');
      }
    }
    for (final c in col) {
      final x = c.mueble;
      if (!x.medidasCompletas) out.add('Al mueble ${c.numero} le falta una medida.');
      if (x.puertas > 0 && x.anchoVisible / x.puertas > 24.01) {
        out.add('El mueble ${c.numero} llevaría puertas de ${_n(x.anchoVisible / x.puertas)}″ de ancho. Lo usual es hasta 24″.');
      }
    }
    return out;
  }

  /// El acabado propuesto, solo si existe en la lista de precios.
  Acabado? acabadoDe(Modelo m) {
    bool igual(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();
    final l = m.lineasCotizables.where((x) => igual(x.nombre, acabado.linea)).firstOrNull;
    final mk = l?.marcas.where((x) => igual(x.nombre, acabado.marca)).firstOrNull;
    final c = mk?.colores.where((x) => igual(x, acabado.color)).firstOrNull;
    if (l == null || mk == null || c == null) return null;
    final modelos = switch (acabado.jaladera) {
      'HandyHome' => m.jaladerasHandyHome,
      'Integrada' => m.jaladerasIntegradas,
      _ => const <String>[],
    };
    return Acabado(
      linea: l.nombre,
      marca: mk.nombre,
      color: c,
      jaladera: modelos.isEmpty ? 'Ninguna' : acabado.jaladera,
      modeloJaladera: modelos.isEmpty ? '' : modelos.first,
    );
  }

  /// Cotización nueva con estos muebles. El precio lo calcula el motor de siempre.
  Proyecto aProyecto(Modelo m) {
    final p = Proyecto.nuevo(m)
      ..nombre = titulo
      ..producto = producto
      ..modo = 'detallado';
    final a = acabadoDe(m);
    if (a != null) p.acabado = a;
    final c = closet();
    if (c != null) {
      p.closets = [c];
      p.tramos = tramos(muebles.where((x) => x.arriba));
    } else {
      p.tramos = tramos();
    }
    if (producto == 'Cocina') {
      p.cubierta = Cubierta(
        tipo: p.cubierta.tipo,
        tramos: [
          for (final muro in murosUsados)
            for (final largo in [muebles.where((x) => x.muro == muro && x.tipo == TipoMueble.base).fold(0.0, (a, x) => a + x.ancho)])
              if (largo > 0) TramoCubierta(nombre: muro.titulo, largo: largo / 12),
        ],
      );
    }
    return p;
  }

  /// Los muebles de piso como captura de clóset, que cobra también tubos, costados y remate.
  /// Es null si la propuesta no cabe en esa captura: otro producto, isla, muebles bajos,
  /// torres de distinto alto o fondo, o esquinas que no ocupan los laterales.
  Closet? closet() {
    final piso = muebles.where((x) => !x.arriba).toList();
    final torres = piso.where((x) => x.tipo == TipoMueble.torre).toList();
    if (producto != 'Closet' || torres.isEmpty || piso.any((x) => !x.medidasCompletas)) return null;
    if (piso.any((x) => x.muro == MuroPlano.frente || x.muro == MuroPlano.isla || x.tipo == TipoMueble.base)) return null;
    final alto = torres.first.alto, fondo = torres.first.fondo;
    if (torres.any((x) => x.alto != alto) || piso.any((x) => x.fondo != fondo)) return null;

    final ini = _inicios();
    List<MueblePropuesto> de(MuroPlano m) => piso.where((x) => x.muro == m).toList();
    final izq = de(MuroPlano.izquierdo), der = de(MuroPlano.derecho), centro = de(MuroPlano.fondo);
    final laterales = izq.isNotEmpty || der.isNotEmpty;
    if (centro.isEmpty) return null;
    for (final l in [izq, der]) {
      if (l.isNotEmpty && ini[l.first]! > 0) return null;
    }
    // Del lado izquierdo, la esquina va como separación del primer mueble del fondo.
    final esquina = izq.isNotEmpty ? fondo : 0.0;
    if (centro.first.separacion < esquina - 0.01) return null;

    LadoCloset lado(List<MueblePropuesto> ms, MuroPlano m, {double descuento = 0, bool libre = false}) => LadoCloset(
      pared: largos[m] ?? 0,
      libreFin: libre,
      muebles: [
        for (final (i, x) in ms.indexed) ...[
          if (x.separacion - (i == 0 ? descuento : 0) > 0.01) MuebleCloset(TipoMuebleCloset.hueco, x.separacion - (i == 0 ? descuento : 0)),
          MuebleCloset(_tipoCloset(x), x.ancho, puertas: x.tipo == TipoMueble.torre ? x.puertas : null, cajones: x.cajones, entrepanos: x.entrepanos),
        ],
      ],
    );
    final ladoIzq = lado(izq, MuroPlano.izquierdo, libre: true);
    final ladoDer = lado(der, MuroPlano.derecho, libre: true);
    final enU = izq.isNotEmpty && der.isNotEmpty;
    return Closet(
      nombre: titulo.isEmpty ? 'Clóset' : titulo,
      forma: enU ? 'U' : (laterales ? 'L' : 'lineal'),
      alto: alto,
      fondo: fondo,
      simetrico: enU && ladoIzq.toJson().toString() == ladoDer.toJson().toString(),
      // La captura en L solo tiene lado izquierdo; el precio es el mismo si la esquina es la derecha.
      izquierdo: izq.isEmpty && der.isNotEmpty ? ladoDer : ladoIzq,
      centro: lado(centro, MuroPlano.fondo, descuento: esquina),
      derecho: ladoDer,
    );
  }

  static TipoMuebleCloset _tipoCloset(MueblePropuesto x) => switch (x) {
    MueblePropuesto(tipo: TipoMueble.tocador) => TipoMuebleCloset.tocador,
    MueblePropuesto(cajones: > 0) => TipoMuebleCloset.cajones,
    MueblePropuesto(tubos: > 1) => TipoMuebleCloset.colgarDoble,
    MueblePropuesto(tubos: 1) => TipoMuebleCloset.colgar,
    _ => TipoMuebleCloset.entrepanos,
  };

  /// Los muebles como piezas a medida. Los iguales se juntan en un renglón con cantidad.
  List<Tramo> tramos([Iterable<MueblePropuesto>? cuales]) {
    final out = <String, Tramo>{};
    for (final x in (cuales ?? muebles).where((x) => x.medidasCompletas)) {
      final repisa = x.tipo == TipoMueble.repisa;
      final t = Tramo(
        tipo: repisa ? TipoTramo.repisa : TipoTramo.especial,
        nombre: x.nombre,
        largoPulg: x.ancho,
        alto: repisa ? 30 : x.alto,
        fondo: x.fondo,
        clave: repisa ? (x.alto >= 1.5 ? claveMensula : claveRepisa) : 0,
        espesorMensula: repisa ? x.alto : 2,
        // La alacena (BP) incluye el tablero de atrás; la torre (T) no lo cobra.
        tipoGab: switch (x.tipo) {
          TipoMueble.torre => 'BP',
          TipoMueble.superior => 'W',
          _ => 'B',
        },
        puertas: x.puertas,
        cajoneras: x.cajones,
        entrepanos: x.entrepanos,
        tubos: x.tubos,
        anchoFrente: !repisa && x.ocultoEnEsquina > 0 ? x.anchoVisible : null,
      );
      final k = t.toJson().toString();
      if (out.containsKey(k)) {
        out[k]!.cant += 1;
      } else {
        out[k] = t;
      }
    }
    return out.values.toList();
  }
}

/// 30.5, 21, 18.25: sin ceros de más.
String _n(double v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
