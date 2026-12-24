// Captura de clósets: lineal, en L o en U.
//
// Un clóset no es un muro de cocina: todo son torres del mismo alto y fondo.
// Se captura el ancho de cada mueble y la app resta las esquinas y agrega
// tubos, costados a la vista y remate.
//
// En L y en U los laterales llegan hasta la pared del fondo, así que su primer
// mueble queda tapado en parte por los del fondo (lo que mide el fondo del clóset).

import 'dart:math' as math;

import 'tramos.dart';

enum TipoMuebleCloset { colgar, colgarDoble, entrepanos, cajones, tocador, hueco }

extension TipoMuebleClosetTexto on TipoMuebleCloset {
  String get titulo => switch (this) {
    TipoMuebleCloset.colgar => 'Para colgar',
    TipoMuebleCloset.colgarDoble => 'Para colgar, doble tubo',
    TipoMuebleCloset.entrepanos => 'Entrepaños',
    TipoMuebleCloset.cajones => 'Cajones abajo',
    TipoMuebleCloset.tocador => 'Tocador',
    TipoMuebleCloset.hueco => 'Hueco sin mueble',
  };

  /// Tubos para colgar que lleva el mueble.
  int get tubos => switch (this) {
    TipoMuebleCloset.colgar => 1,
    TipoMuebleCloset.colgarDoble => 2,
    _ => 0,
  };

  bool get esTorre => this != TipoMuebleCloset.tocador && this != TipoMuebleCloset.hueco;

  /// Entrepaños que trae cada mueble, según las torres de clóset del Excel (GES).
  int get entrepanosEstandar => switch (this) {
    TipoMuebleCloset.colgar || TipoMuebleCloset.colgarDoble => 1,
    TipoMuebleCloset.entrepanos => 5,
    TipoMuebleCloset.cajones => 3,
    _ => 0,
  };

  int get cajonesEstandar => switch (this) {
    TipoMuebleCloset.cajones => 3,
    TipoMuebleCloset.tocador => 2,
    _ => 0,
  };
}

class MuebleCloset {
  TipoMuebleCloset tipo;
  double ancho;
  int? puertas; // null = automático según el ancho a la vista
  int cajones;
  int entrepanos;

  MuebleCloset(this.tipo, this.ancho, {this.puertas, int? cajones, int? entrepanos})
    : cajones = cajones ?? tipo.cajonesEstandar,
      entrepanos = entrepanos ?? tipo.entrepanosEstandar;

  /// Cambia el tipo y pone lo que lleva ese mueble de estándar.
  void cambiarTipo(TipoMuebleCloset t) {
    tipo = t;
    cajones = t.cajonesEstandar;
    entrepanos = t.entrepanosEstandar;
    puertas = null;
  }

  MuebleCloset copia() => MuebleCloset(tipo, ancho, puertas: puertas, cajones: cajones, entrepanos: entrepanos);

  Map<String, dynamic> toJson() => {'tipo': tipo.name, 'ancho': ancho, 'puertas': puertas, 'cajones': cajones, 'entrepanos': entrepanos};
  factory MuebleCloset.fromJson(Map<String, dynamic> j) => MuebleCloset(
    TipoMuebleCloset.values.firstWhere((x) => x.name == j['tipo'], orElse: () => TipoMuebleCloset.entrepanos),
    (j['ancho'] as num?)?.toDouble() ?? 0,
    puertas: (j['puertas'] as num?)?.toInt(),
    cajones: (j['cajones'] as num?)?.toInt(),
    entrepanos: (j['entrepanos'] as num?)?.toInt(),
  );
}

enum PosicionLado { izquierdo, fondo, derecho }

class LadoCloset {
  /// Fondo: de izquierda a derecha. Laterales: desde la pared del fondo hacia afuera.
  List<MuebleCloset> muebles;
  double pared; // medida de la pared, 0 = no se sabe
  bool libreInicio; // la punta queda a la vista y lleva costado
  bool libreFin;

  LadoCloset({List<MuebleCloset>? muebles, this.pared = 0, this.libreInicio = false, this.libreFin = false}) : muebles = muebles ?? [];

  double get largo => muebles.fold(0.0, (a, x) => a + x.ancho);
  LadoCloset copia() => LadoCloset(muebles: [for (final x in muebles) x.copia()], pared: pared, libreInicio: libreInicio, libreFin: libreFin);

  Map<String, dynamic> toJson() => {
    'muebles': [for (final x in muebles) x.toJson()],
    'pared': pared,
    'libreInicio': libreInicio,
    'libreFin': libreFin,
  };
  factory LadoCloset.fromJson(Map<String, dynamic>? j) => j == null
      ? LadoCloset()
      : LadoCloset(
          muebles: ((j['muebles'] ?? []) as List).map((e) => MuebleCloset.fromJson(e)).toList(),
          pared: (j['pared'] as num?)?.toDouble() ?? 0,
          libreInicio: j['libreInicio'] ?? false,
          libreFin: j['libreFin'] ?? false,
        );
}

class Closet {
  String nombre;
  String forma; // lineal | L | U
  double alto; // alto de las torres
  double fondo; // profundidad de los muebles
  String cierre;
  bool conFondo; // tablero de atrás, como las torres GES del Excel
  bool remate; // vista al techo
  double altoRemate;
  bool simetrico; // en U: el lado derecho es igual al izquierdo
  LadoCloset izquierdo;
  LadoCloset centro;
  LadoCloset derecho;

  Closet({
    this.nombre = 'Clóset',
    this.forma = 'lineal',
    this.alto = 84,
    this.fondo = 21,
    this.cierre = 'Estándar',
    this.conFondo = true,
    this.remate = true,
    this.altoRemate = 3,
    this.simetrico = true,
    LadoCloset? izquierdo,
    LadoCloset? centro,
    LadoCloset? derecho,
  }) : izquierdo = izquierdo ?? LadoCloset(libreFin: true),
       centro = centro ?? LadoCloset(),
       derecho = derecho ?? LadoCloset(libreFin: true);

  /// Muebles de arranque para cada forma; luego solo se corrigen las medidas.
  factory Closet.plantilla(String forma) {
    LadoCloset lateral() => LadoCloset(
      libreFin: true,
      muebles: [MuebleCloset(TipoMuebleCloset.colgar, 45), MuebleCloset(TipoMuebleCloset.colgar, 42), MuebleCloset(TipoMuebleCloset.entrepanos, 21)],
    );
    return Closet(
      forma: forma,
      izquierdo: lateral(),
      centro: LadoCloset(
        muebles: forma == 'U'
            ? [MuebleCloset(TipoMuebleCloset.cajones, 21), MuebleCloset(TipoMuebleCloset.tocador, 30), MuebleCloset(TipoMuebleCloset.cajones, 21)]
            : [MuebleCloset(TipoMuebleCloset.colgar, 42), MuebleCloset(TipoMuebleCloset.cajones, 24), MuebleCloset(TipoMuebleCloset.colgar, 42)],
      ),
      derecho: lateral(),
    );
  }

  Closet copia() => Closet.fromJson(toJson());

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'forma': forma,
    'alto': alto,
    'fondo': fondo,
    'cierre': cierre,
    'conFondo': conFondo,
    'remate': remate,
    'altoRemate': altoRemate,
    'simetrico': simetrico,
    'izquierdo': izquierdo.toJson(),
    'centro': centro.toJson(),
    'derecho': derecho.toJson(),
  };
  factory Closet.fromJson(Map<String, dynamic> j) => Closet(
    nombre: j['nombre'] ?? 'Clóset',
    forma: j['forma'] ?? 'lineal',
    alto: (j['alto'] as num?)?.toDouble() ?? 84,
    fondo: (j['fondo'] as num?)?.toDouble() ?? 21,
    cierre: j['cierre'] ?? 'Estándar',
    conFondo: j['conFondo'] ?? true,
    remate: j['remate'] ?? true,
    altoRemate: (j['altoRemate'] as num?)?.toDouble() ?? 3,
    simetrico: j['simetrico'] ?? true,
    izquierdo: LadoCloset.fromJson(j['izquierdo']),
    centro: LadoCloset.fromJson(j['centro']),
    derecho: LadoCloset.fromJson(j['derecho']),
  );

  /// Los lados que existen según la forma. En U simétrica el derecho es el izquierdo.
  Map<PosicionLado, LadoCloset> get lados => {
    if (forma != 'lineal') PosicionLado.izquierdo: izquierdo,
    PosicionLado.fondo: centro,
    if (forma == 'U') PosicionLado.derecho: simetrico ? izquierdo : derecho,
  };

  static bool esLateral(PosicionLado p) => p != PosicionLado.fondo;

  String tituloLado(PosicionLado p) => switch (p) {
    PosicionLado.izquierdo => 'Lado izquierdo',
    PosicionLado.fondo => forma == 'lineal' ? 'Muebles' : 'Pared del fondo',
    PosicionLado.derecho => 'Lado derecho',
  };

  /// Pulgadas de la pared del fondo que ocupan los laterales.
  double get esquinas => switch (forma) {
    'U' => fondo * 2,
    'L' => fondo,
    _ => 0,
  };

  /// Largo que ocupa ese lado sobre su pared, con las esquinas.
  double ocupado(PosicionLado p) => lados[p]!.largo + (esLateral(p) ? 0 : esquinas);

  /// Lo que sobra (o falta, si es negativo) contra la medida de la pared.
  double sobra(PosicionLado p) => lados[p]!.pared > 0 ? lados[p]!.pared - ocupado(p) : 0;

  /// Ancho a la vista: al primer mueble de un lateral lo tapan los del fondo.
  double anchoVista(PosicionLado p, int i) {
    final a = lados[p]!.muebles[i].ancho;
    return esLateral(p) && i == 0 ? math.max(0, a - fondo) : a;
  }

  int puertasAuto(double vista) => vista <= 24 ? 1 : (vista <= 48 ? 2 : 3);

  int puertasDe(PosicionLado p, int i) {
    final x = lados[p]!.muebles[i];
    return x.tipo.esTorre ? (x.puertas ?? puertasAuto(anchoVista(p, i))) : 0;
  }

  /// El remate y el zoclo solo corren sobre las torres; una punta libre da la vuelta al costado.
  double get largoTorresVista {
    var total = 0.0;
    lados.forEach((p, l) {
      for (final (i, x) in l.muebles.indexed) {
        if (x.tipo.esTorre) total += anchoVista(p, i);
      }
      total += _costados(p, l).puntas * fondo;
    });
    return total;
  }

  /// Costados que quedan a la vista: puntas libres y torres junto a un tocador o hueco.
  ({int puntas, int torres}) _costados(PosicionLado p, LadoCloset l) {
    final ms = l.muebles;
    var puntas = 0, internos = 0;
    if (ms.isEmpty) return (puntas: 0, torres: 0);
    final conEsquinaIzq = !esLateral(p) && forma != 'lineal';
    final conEsquinaDer = !esLateral(p) && forma == 'U';
    if (!esLateral(p) && !conEsquinaIzq && l.libreInicio && ms.first.tipo.esTorre) puntas++;
    if (!conEsquinaDer && l.libreFin && ms.last.tipo.esTorre) puntas++;
    for (var i = 0; i + 1 < ms.length; i++) {
      if (ms[i].tipo.esTorre != ms[i + 1].tipo.esTorre) internos++;
    }
    return (puntas: puntas, torres: puntas + internos);
  }

  int get costados => lados.entries.fold(0, (a, e) => a + _costados(e.key, e.value).torres);

  static const double altoCajoneraTocador = 6;

  /// Piezas que la app costea con el motor del Excel.
  List<Tramo> tramos() {
    final out = <Tramo>[];
    lados.forEach((p, l) {
      final lado = switch (p) {
        PosicionLado.izquierdo => ' · izquierdo',
        PosicionLado.derecho => ' · derecho',
        PosicionLado.fondo => forma == 'lineal' ? '' : ' · al fondo',
      };
      for (final (i, x) in l.muebles.indexed) {
        if (x.ancho <= 0 || x.tipo == TipoMuebleCloset.hueco) continue;
        final n = '$nombre$lado · ${i + 1} ${x.tipo.titulo.toLowerCase()} ${_f(x.ancho)}″';
        if (x.tipo == TipoMuebleCloset.tocador) {
          if (x.cajones > 0) {
            out.add(
              Tramo(
                tipo: TipoTramo.especial,
                tipoGab: 'W',
                nombre: n,
                largoPulg: x.ancho,
                alto: altoCajoneraTocador,
                fondo: fondo,
                puertas: 0,
                cajoneras: x.cajones,
                entrepanos: 0,
                cierre: cierre,
              ),
            );
          }
          out.add(Tramo(tipo: TipoTramo.repisa, nombre: '$n · tapa', clave: claveRepisa, largoPulg: x.ancho, fondo: fondo));
          continue;
        }
        final vista = anchoVista(p, i);
        out.add(
          Tramo(
            tipo: TipoTramo.especial,
            tipoGab: conFondo ? 'BP' : 'T',
            nombre: n,
            largoPulg: x.ancho,
            anchoFrente: vista < x.ancho ? vista : null,
            alto: alto,
            fondo: fondo,
            puertas: puertasDe(p, i),
            cajoneras: x.cajones,
            entrepanos: x.entrepanos,
            tubos: x.tipo.tubos,
            cierre: cierre,
          ),
        );
      }
      final s = sobra(p);
      if (s > 0.01 && s <= ajusteMaximo) {
        out.add(Tramo(tipo: TipoTramo.complemento, nombre: '$nombre$lado · ajuste', clave: 340, largoPulg: s, alto: alto));
      }
    });
    if (costados > 0) {
      out.add(Tramo(tipo: TipoTramo.panel, nombre: '$nombre · costados', clave: 309, largoPulg: fondo, alto: alto, cant: costados.toDouble()));
    }
    final piezas = (largoTorresVista / 96).ceilToDouble();
    if (remate && altoRemate > 0 && piezas > 0) {
      out.add(Tramo(tipo: TipoTramo.complemento, nombre: '$nombre · remate', clave: 341, largoPulg: 96, alto: altoRemate, cant: piezas));
    }
    // Las torres con tablero de atrás (BP) ya traen el zoclo en la fórmula del Excel.
    if (!conFondo && piezas > 0) {
      out.add(Tramo(tipo: TipoTramo.complemento, nombre: '$nombre · zoclo', clave: 338, largoPulg: 96, alto: 4, cant: piezas));
    }
    return out;
  }

  /// Lo que sobra hasta esta medida se tapa con un ajuste; si es más, cabe otro mueble.
  static const double ajusteMaximo = 6;

  bool get tieneTocador => lados.values.any((l) => l.muebles.any((x) => x.tipo == TipoMuebleCloset.tocador));

  List<String> avisos() {
    final out = <String>[];
    lados.forEach((p, l) {
      if (p == PosicionLado.derecho && simetrico) return;
      final t = '$nombre, ${tituloLado(p).toLowerCase()}';
      if (l.muebles.isEmpty) out.add('$t: no tiene muebles.');
      for (final (i, x) in l.muebles.indexed) {
        if (x.ancho <= 0) {
          out.add('$t: falta el ancho del mueble ${i + 1}.');
        } else if (x.tipo.esTorre) {
          final v = anchoVista(p, i);
          final n = puertasDe(p, i);
          if (v <= 0) {
            out.add('$t: el mueble de la esquina debe medir más de ${_f(fondo)}″, porque esa parte queda tapada.');
          } else if (n > 0 && v / n > 24) {
            out.add('$t: las puertas del mueble ${i + 1} pasan de 24″ de ancho.');
          }
        }
      }
      final s = sobra(p);
      if (s < -0.01) out.add('$t: los muebles se pasan ${_f(-s)}″ de la pared.');
      if (s > ajusteMaximo) out.add('$t: sobran ${_f(s)}″ sin mueble.');
    });
    if (tieneTocador) out.add('$nombre: el espejo y la luz del tocador no están incluidos; agrégalos en Extras.');
    return out;
  }

  String get tituloForma => forma == 'lineal' ? 'lineal' : 'en $forma';

  /// Resumen para la lista y para el PDF del cliente.
  String get descripcion {
    final cuenta = <TipoMuebleCloset, int>{};
    for (final l in lados.values) {
      for (final x in l.muebles) {
        if (x.ancho > 0) cuenta[x.tipo] = (cuenta[x.tipo] ?? 0) + 1;
      }
    }
    final partes = [
      for (final t in TipoMuebleCloset.values)
        if ((cuenta[t] ?? 0) > 0 && t != TipoMuebleCloset.hueco)
          switch (t) {
            TipoMuebleCloset.colgar => _pl(cuenta[t]!, 'mueble para colgar', 'muebles para colgar'),
            TipoMuebleCloset.colgarDoble => _pl(cuenta[t]!, 'mueble de doble tubo', 'muebles de doble tubo'),
            TipoMuebleCloset.entrepanos => _pl(cuenta[t]!, 'torre con entrepaños', 'torres con entrepaños'),
            TipoMuebleCloset.cajones => _pl(cuenta[t]!, 'torre con cajones', 'torres con cajones'),
            _ => _pl(cuenta[t]!, 'tocador', 'tocadores'),
          },
    ];
    final medidas = [for (final p in lados.keys) '${_f(ocupado(p))}″'].join(' + ');
    return 'clóset $tituloForma de $medidas, torres de ${_f(alto)}″ de alto${partes.isEmpty ? '' : ' (${partes.join(', ')})'}';
  }

  List<String> get estandares => [
    'torres de ${_f(alto)}″ de alto y ${_f(fondo)}″ de fondo',
    conFondo ? 'con tablero de atrás' : 'sin tablero de atrás',
    if (costados > 0) _pl(costados, 'costado a la vista', 'costados a la vista'),
    if (remate) 'remate de ${_f(altoRemate)}″',
  ];
}

String _pl(int n, String uno, String varios) => '$n ${n == 1 ? uno : varios}';
String _f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
