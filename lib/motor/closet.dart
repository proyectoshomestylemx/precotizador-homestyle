// Captura de clósets: lineal, en L, en U o de cuatro paredes.
//
// Un clóset no es un muro de cocina: todo son torres del mismo alto y fondo.
// Se captura el ancho de cada mueble y la app resta las esquinas y agrega
// tubos, costados a la vista y remate.
//
// En L y en U los laterales llegan hasta la pared del fondo, así que su primer
// mueble queda tapado en parte por los del fondo (lo que mide el fondo del clóset).
// Con cuatro paredes pasa lo mismo en la pared de la entrada.
//
// Alturas, según diseño: con pared de 100″ o menos la torre llega al techo (zoclo
// de 4″, la hoja da 96″ y arriba va una vista de 1″ o más). Con más de 100″ la
// torre llega a 80″ del piso, como las GES del Excel (76″ de mueble y 4″ de zoclo),
// y arriba va un maletero de 18, 21 o 24″, o queda abierto.
// Con 100″ o menos el maletero va dentro de la torre: dos entrepaños juntos (1½″) a 80″
// del piso y dos puertas arriba, opcionales.

import 'dart:math' as math;

import 'tramos.dart';

enum TipoMuebleCloset { colgar, colgarDoble, entrepanos, cajones, tocador, hueco, puerta }

extension TipoMuebleClosetTexto on TipoMuebleCloset {
  String get titulo => switch (this) {
    TipoMuebleCloset.colgar => 'Para colgar',
    TipoMuebleCloset.colgarDoble => 'Para colgar, doble tubo',
    TipoMuebleCloset.entrepanos => 'Entrepaños',
    TipoMuebleCloset.cajones => 'Cajones abajo',
    TipoMuebleCloset.tocador => 'Tocador',
    TipoMuebleCloset.hueco => 'Hueco sin mueble',
    TipoMuebleCloset.puerta => 'Puerta de entrada',
  };

  /// Tubos para colgar que lleva el mueble.
  int get tubos => switch (this) {
    TipoMuebleCloset.colgar => 1,
    TipoMuebleCloset.colgarDoble => 2,
    _ => 0,
  };

  bool get esTorre => esMueble && this != TipoMuebleCloset.tocador;
  bool get esMueble => this != TipoMuebleCloset.hueco && this != TipoMuebleCloset.puerta;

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
  double? fondo; // null = la profundidad general del clóset
  bool? maletero; // null = sí en los muebles, no en huecos y puertas

  MuebleCloset(this.tipo, this.ancho, {this.puertas, int? cajones, int? entrepanos, this.fondo, this.maletero})
    : cajones = cajones ?? tipo.cajonesEstandar,
      entrepanos = entrepanos ?? tipo.entrepanosEstandar;

  /// Cambia el tipo y pone lo que lleva ese mueble de estándar.
  void cambiarTipo(TipoMuebleCloset t) {
    tipo = t;
    cajones = t.cajonesEstandar;
    entrepanos = t.entrepanosEstandar;
    puertas = null;
    maletero = null;
  }

  bool get llevaMaletero => maletero ?? tipo.esMueble;

  MuebleCloset copia() => MuebleCloset(tipo, ancho, puertas: puertas, cajones: cajones, entrepanos: entrepanos, fondo: fondo, maletero: maletero);

  Map<String, dynamic> toJson() => {
    'tipo': tipo.name,
    'ancho': ancho,
    'puertas': puertas,
    'cajones': cajones,
    'entrepanos': entrepanos,
    'fondo': fondo,
    'maletero': maletero,
  };
  factory MuebleCloset.fromJson(Map<String, dynamic> j) => MuebleCloset(
    TipoMuebleCloset.values.firstWhere((x) => x.name == j['tipo'], orElse: () => TipoMuebleCloset.entrepanos),
    (j['ancho'] as num?)?.toDouble() ?? 0,
    puertas: (j['puertas'] as num?)?.toInt(),
    cajones: (j['cajones'] as num?)?.toInt(),
    entrepanos: (j['entrepanos'] as num?)?.toInt(),
    fondo: (j['fondo'] as num?)?.toDouble(),
    maletero: j['maletero'],
  );
}

enum PosicionLado { izquierdo, fondo, derecho, frente }

class LadoCloset {
  /// Fondo y entrada: de izquierda a derecha del plano. Laterales: desde la pared del fondo hacia afuera.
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
  String forma; // lineal | L | U | 4 (cuatro paredes)
  double alto; // alto de las torres cuando no se sabe el de la pared
  double altoPared; // piso a techo; 0 = captura anterior, con el alto puesto a mano
  double altoTorre; // con pared de más de 100″: hasta dónde llega la torre desde el piso, con zoclo
  double vista; // con pared de 100″ o menos: vista pegada al techo
  bool maletero; // con pared de más de 100″
  bool division; // con pared de 100″ o menos: maletero dentro de la torre, a partir de [altoTorre]
  double? altoMaletero; // null = el estándar más alto que quepa
  bool puertasMaletero;
  double fondo; // profundidad de los muebles
  String cierre;
  bool conFondo; // tablero de atrás, como las torres GES del Excel
  bool remate; // vista al techo de la captura anterior
  double altoRemate;
  bool simetrico; // en U: el lado derecho es igual al izquierdo
  LadoCloset izquierdo;
  LadoCloset centro;
  LadoCloset derecho;
  LadoCloset frente; // pared de la entrada

  Closet({
    this.nombre = 'Clóset',
    this.forma = 'lineal',
    this.alto = 84,
    this.altoPared = 0,
    this.altoTorre = 80,
    this.vista = 1,
    this.maletero = true,
    this.division = false,
    this.altoMaletero,
    this.puertasMaletero = true,
    this.fondo = 21,
    this.cierre = 'Estándar',
    this.conFondo = true,
    this.remate = true,
    this.altoRemate = 3,
    this.simetrico = true,
    LadoCloset? izquierdo,
    LadoCloset? centro,
    LadoCloset? derecho,
    LadoCloset? frente,
  }) : izquierdo = izquierdo ?? LadoCloset(libreFin: true),
       centro = centro ?? LadoCloset(),
       derecho = derecho ?? LadoCloset(libreFin: true),
       frente = frente ?? LadoCloset();

  /// Lo que se usa en un clóset nuevo: alto según la pared y sin respaldo, que es lo que más se vende.
  Closet estandar() {
    altoPared = 96;
    conFondo = false;
    return this;
  }

  /// Muebles de arranque para cada forma; luego solo se corrigen las medidas.
  factory Closet.plantilla(String forma) {
    LadoCloset lateral() => LadoCloset(
      libreFin: true,
      muebles: forma == '4'
          ? [MuebleCloset(TipoMuebleCloset.colgar, 45), MuebleCloset(TipoMuebleCloset.entrepanos, 24), MuebleCloset(TipoMuebleCloset.colgar, 45)]
          : [MuebleCloset(TipoMuebleCloset.colgar, 45), MuebleCloset(TipoMuebleCloset.colgar, 42), MuebleCloset(TipoMuebleCloset.entrepanos, 21)],
    );
    return Closet(
      forma: forma,
      izquierdo: lateral(),
      centro: LadoCloset(
        muebles: forma == 'U' || forma == '4'
            ? [MuebleCloset(TipoMuebleCloset.cajones, 21), MuebleCloset(TipoMuebleCloset.tocador, 30), MuebleCloset(TipoMuebleCloset.cajones, 21)]
            : [MuebleCloset(TipoMuebleCloset.colgar, 42), MuebleCloset(TipoMuebleCloset.cajones, 24), MuebleCloset(TipoMuebleCloset.colgar, 42)],
      ),
      derecho: lateral(),
      frente: LadoCloset(
        muebles: forma == '4'
            ? [MuebleCloset(TipoMuebleCloset.entrepanos, 18), MuebleCloset(TipoMuebleCloset.puerta, 36), MuebleCloset(TipoMuebleCloset.entrepanos, 18)]
            : null,
      ),
    );
  }

  Closet copia() => Closet.fromJson(toJson());

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'forma': forma,
    'alto': alto,
    'altoPared': altoPared,
    'altoTorre': altoTorre,
    'vista': vista,
    'maletero': maletero,
    'division': division,
    'altoMaletero': altoMaletero,
    'puertasMaletero': puertasMaletero,
    'fondo': fondo,
    'cierre': cierre,
    'conFondo': conFondo,
    'remate': remate,
    'altoRemate': altoRemate,
    'simetrico': simetrico,
    'izquierdo': izquierdo.toJson(),
    'centro': centro.toJson(),
    'derecho': derecho.toJson(),
    'frente': frente.toJson(),
  };
  factory Closet.fromJson(Map<String, dynamic> j) => Closet(
    nombre: j['nombre'] ?? 'Clóset',
    forma: j['forma'] ?? 'lineal',
    alto: (j['alto'] as num?)?.toDouble() ?? 84,
    altoPared: (j['altoPared'] as num?)?.toDouble() ?? 0,
    altoTorre: (j['altoTorre'] as num?)?.toDouble() ?? 80,
    vista: (j['vista'] as num?)?.toDouble() ?? 1,
    maletero: j['maletero'] ?? true,
    division: j['division'] ?? false,
    altoMaletero: (j['altoMaletero'] as num?)?.toDouble(),
    puertasMaletero: j['puertasMaletero'] ?? true,
    fondo: (j['fondo'] as num?)?.toDouble() ?? 21,
    cierre: j['cierre'] ?? 'Estándar',
    conFondo: j['conFondo'] ?? true,
    remate: j['remate'] ?? true,
    altoRemate: (j['altoRemate'] as num?)?.toDouble() ?? 3,
    simetrico: j['simetrico'] ?? true,
    izquierdo: LadoCloset.fromJson(j['izquierdo']),
    centro: LadoCloset.fromJson(j['centro']),
    derecho: LadoCloset.fromJson(j['derecho']),
    frente: LadoCloset.fromJson(j['frente']),
  );

  static const double zoclo = 4;
  static const double paredSinMaletero = 100; // hasta aquí la torre llega al techo
  static const double hoja = 96;
  static const double vistaMinima = 1;
  static const List<double> maleterosEstandar = [18, 21, 24];

  bool get porPared => altoPared > 0;
  bool get puedeMaletero => altoPared > paredSinMaletero;
  bool get hastaElTecho => porPared && !puedeMaletero;

  /// Alto del mueble de la torre, sin zoclo.
  double get altoMueble =>
      !porPared ? alto : math.max(0, hastaElTecho ? math.min(hoja, altoPared - zoclo - math.max(vista, vistaMinima)) : math.min(altoTorre, altoPared) - zoclo);

  /// Lo que queda libre entre la torre y el techo.
  double get espacioArriba => porPared ? math.max(0, altoPared - zoclo - altoMueble) : 0;

  /// El maletero más alto que cabe dejando la vista mínima.
  double get maleteroMaximo => puedeMaletero ? math.max(0, espacioArriba - vistaMinima) : 0;

  double get maleteroAuto => maleterosEstandar.lastWhere((x) => x <= maleteroMaximo, orElse: () => maleteroMaximo);

  /// Alto del maletero que se cotiza; 0 si no lleva.
  double get altoMaleteroReal => puedeMaletero && maletero ? math.min((altoMaletero ?? 0) > 0 ? altoMaletero! : maleteroAuto, maleteroMaximo) : 0;

  bool get conMaletero => altoMaleteroReal > 0 && lados.values.any((l) => l.muebles.any((x) => x.ancho > 0 && x.llevaMaletero));

  /// Lo que queda libre arriba de la división; 0 si no lleva o no cabe.
  double get altoDivision => hastaElTecho && division && altoTorre > zoclo ? math.max(0, altoMueble - (altoTorre - zoclo) - gruesoDivision) : 0;

  bool get conDivision => altoDivision > 0 && lados.values.any((l) => l.muebles.any((x) => x.ancho > 0 && x.tipo.esTorre && x.llevaMaletero));

  /// Con maletero aparte o dentro de la torre.
  bool get tieneMaletero => conMaletero || conDivision;

  static const double divisionMinima = 6;

  /// Vista entre el último mueble y el techo; 0 si queda abierto arriba.
  double get altoVista => !porPared
      ? (remate ? altoRemate : 0)
      : hastaElTecho
      ? espacioArriba
      : (conMaletero ? espacioArriba - altoMaleteroReal : 0);

  bool get conVista => altoVista > 0;

  double fondoDe(MuebleCloset? x) => (x?.fondo ?? 0) > 0 ? x!.fondo! : fondo;

  bool get _dosLaterales => forma == 'U' || forma == '4';

  /// Los lados que existen según la forma. Si son iguales, el derecho es el izquierdo.
  Map<PosicionLado, LadoCloset> get lados => {
    if (forma != 'lineal') PosicionLado.izquierdo: izquierdo,
    PosicionLado.fondo: centro,
    if (_dosLaterales) PosicionLado.derecho: simetrico ? izquierdo : derecho,
    if (forma == '4') PosicionLado.frente: frente,
  };

  static bool esLateral(PosicionLado p) => p == PosicionLado.izquierdo || p == PosicionLado.derecho;

  String tituloLado(PosicionLado p) => switch (p) {
    PosicionLado.izquierdo => 'Lado izquierdo',
    PosicionLado.fondo => forma == 'lineal' ? 'Muebles' : 'Pared del fondo',
    PosicionLado.derecho => 'Lado derecho',
    PosicionLado.frente => 'Pared de la entrada',
  };

  /// Pulgadas de esa pared que ocupan los laterales en sus esquinas.
  double esquinas(PosicionLado p) {
    if (esLateral(p) || forma == 'lineal') return 0;
    double de(LadoCloset l) => fondoDe(p == PosicionLado.fondo ? l.muebles.firstOrNull : l.muebles.lastOrNull);
    return de(izquierdo) + (_dosLaterales ? de(lados[PosicionLado.derecho]!) : 0);
  }

  /// Largo que ocupa ese lado sobre su pared, con las esquinas.
  double ocupado(PosicionLado p) => lados[p]!.largo + esquinas(p);

  /// Medida de la pared. Con cuatro paredes, si falta se toma la de enfrente.
  double paredDe(PosicionLado p) {
    final x = lados[p]!.pared;
    if (x > 0 || forma != '4') return x;
    return switch (p) {
      PosicionLado.fondo => frente.pared,
      PosicionLado.frente => centro.pared,
      PosicionLado.izquierdo => lados[PosicionLado.derecho]!.pared,
      PosicionLado.derecho => izquierdo.pared,
    };
  }

  /// Lo que sobra (o falta, si es negativo) contra la medida de la pared.
  double sobra(PosicionLado p) => paredDe(p) > 0 ? paredDe(p) - ocupado(p) : 0;

  /// El mueble de la pared de la entrada que tapa la punta de un lateral, si hay.
  MuebleCloset? _vecinoEntrada(PosicionLado p) {
    if (forma != '4' || !esLateral(p)) return null;
    final x = p == PosicionLado.izquierdo ? frente.muebles.firstOrNull : frente.muebles.lastOrNull;
    return x != null && x.tipo.esMueble ? x : null;
  }

  /// Parte del mueble que tapan los de la pared de junto.
  double tapado(PosicionLado p, int i) {
    if (!esLateral(p)) return 0;
    final vecino = _vecinoEntrada(p);
    return (i == 0 ? fondoDe(p == PosicionLado.izquierdo ? centro.muebles.firstOrNull : centro.muebles.lastOrNull) : 0) +
        (vecino != null && i == lados[p]!.muebles.length - 1 ? fondoDe(vecino) : 0);
  }

  /// Ancho a la vista: a los muebles de esquina de un lateral los tapan los de junto.
  double anchoVista(PosicionLado p, int i) => math.max(0, lados[p]!.muebles[i].ancho - tapado(p, i));

  /// Dos puertas en el maletero de adentro; más solo si el mueble es muy ancho.
  int puertasDivisionDe(double vista) => puertasMaletero ? math.max(2, (vista / 24).ceil()) : 0;

  int puertasAuto(double vista) => vista <= 24 ? 1 : (vista <= 48 ? 2 : 3);

  int puertasDe(PosicionLado p, int i) {
    final x = lados[p]!.muebles[i];
    return x.tipo.esTorre ? (x.puertas ?? puertasAuto(anchoVista(p, i))) : 0;
  }

  /// El zoclo solo corre sobre las torres; una punta libre da la vuelta al costado.
  double get largoTorresVista => _largoVista((x) => x.tipo.esTorre);

  double _largoVista(bool Function(MuebleCloset) lleva) {
    var total = 0.0;
    lados.forEach((p, l) {
      for (final (i, x) in l.muebles.indexed) {
        if (lleva(x)) total += anchoVista(p, i);
      }
      total += _puntas(p, l).where(lleva).fold(0.0, (a, x) => a + fondoDe(x));
    });
    return total;
  }

  /// Muebles de las puntas que quedan a la vista.
  List<MuebleCloset> _puntas(PosicionLado p, LadoCloset l) {
    if (l.muebles.isEmpty) return const [];
    final inicio = p == PosicionLado.fondo && forma == 'lineal' && l.libreInicio;
    final fin = l.libreFin && (esLateral(p) ? _vecinoEntrada(p) == null : p == PosicionLado.fondo && !_dosLaterales);
    return [if (inicio) l.muebles.first, if (fin) l.muebles.last];
  }

  /// Profundidad de cada costado a la vista: puntas libres, muebles junto a uno que no llega
  /// a la misma altura, y lo que sobresale uno más profundo que su vecino.
  Map<double, int> _costados(bool Function(MuebleCloset) lleva) {
    final out = <double, int>{};
    void suma(double f) => out[f] = (out[f] ?? 0) + 1;
    lados.forEach((p, l) {
      final ms = l.muebles;
      for (final x in _puntas(p, l).where(lleva)) {
        suma(fondoDe(x));
      }
      for (var i = 0; i + 1 < ms.length; i++) {
        final a = lleva(ms[i]), b = lleva(ms[i + 1]);
        if (a != b) {
          suma(fondoDe(a ? ms[i] : ms[i + 1]));
        } else if (a && fondoDe(ms[i]) != fondoDe(ms[i + 1])) {
          suma((fondoDe(ms[i]) - fondoDe(ms[i + 1])).abs());
        }
      }
    });
    return out;
  }

  int get costados => _costados((x) => x.tipo.esTorre).values.fold(0, (a, n) => a + n);

  static const double altoCajoneraTocador = 6;

  /// Piezas que la app costea con el motor del Excel.
  List<Tramo> tramos() {
    final out = <Tramo>[];
    final alto = altoMueble, altoMaletero = altoMaleteroReal;
    lados.forEach((p, l) {
      final lado = switch (p) {
        PosicionLado.izquierdo => ' · izquierdo',
        PosicionLado.derecho => ' · derecho',
        PosicionLado.fondo => forma == 'lineal' ? '' : ' · al fondo',
        PosicionLado.frente => ' · entrada',
      };
      for (final (i, x) in l.muebles.indexed) {
        if (x.ancho <= 0) continue;
        final prof = fondoDe(x);
        if (altoMaletero > 0 && x.llevaMaletero) {
          final v = anchoVista(p, i);
          out.add(
            Tramo(
              tipo: TipoTramo.especial,
              tipoGab: 'W',
              nombre: '$nombre$lado · maletero ${i + 1} ${_f(x.ancho)}″',
              largoPulg: x.ancho,
              anchoFrente: v < x.ancho ? v : null,
              alto: altoMaletero,
              fondo: prof,
              puertas: puertasMaletero ? puertasAuto(v) : 0,
              entrepanos: 0,
              sinFondo: !conFondo,
              cierre: cierre,
            ),
          );
        }
        if (!x.tipo.esMueble) continue;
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
                fondo: prof,
                puertas: 0,
                cajoneras: x.cajones,
                entrepanos: 0,
                cierre: cierre,
              ),
            );
          }
          out.add(Tramo(tipo: TipoTramo.repisa, nombre: '$n · tapa', clave: claveRepisa, largoPulg: x.ancho, fondo: prof));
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
            fondo: prof,
            puertas: puertasDe(p, i),
            cajoneras: x.cajones,
            entrepanos: x.entrepanos,
            tubos: x.tipo.tubos,
            altoDivision: x.llevaMaletero ? altoDivision : 0,
            puertasDivision: x.llevaMaletero && altoDivision > 0 ? puertasDivisionDe(vista) : 0,
            cierre: cierre,
          ),
        );
      }
      final s = sobra(p);
      if (s > 0.01 && s <= ajusteMaximo) {
        out.add(Tramo(tipo: TipoTramo.complemento, nombre: '$nombre$lado · ajuste', clave: 340, largoPulg: s, alto: alto));
      }
    });
    void costado(String que, double alto, bool Function(MuebleCloset) lleva) => _costados(lleva).forEach((f, n) {
      out.add(Tramo(tipo: TipoTramo.panel, nombre: '$nombre · $que', clave: 309, largoPulg: f, alto: alto, cant: n.toDouble()));
    });
    costado('costados', alto, (x) => x.tipo.esTorre);
    if (altoMaletero > 0) costado('costados de maletero', altoMaletero, (x) => x.llevaMaletero);
    double piezasDe(bool Function(MuebleCloset) lleva) => (_largoVista(lleva) / 96).ceilToDouble();
    final piezas = piezasDe((x) => x.tipo.esTorre);
    final conRemate = altoMaletero > 0 ? piezasDe((x) => x.llevaMaletero) : piezas;
    if (altoVista > 0 && conRemate > 0) {
      out.add(
        Tramo(
          tipo: TipoTramo.complemento,
          nombre: '$nombre · ${porPared ? 'vista al techo' : 'remate'}',
          clave: 341,
          largoPulg: 96,
          alto: altoVista,
          cant: conRemate,
        ),
      );
    }
    // Las torres con tablero de atrás (BP) ya traen el zoclo en la fórmula del Excel.
    if (!conFondo && piezas > 0) {
      out.add(Tramo(tipo: TipoTramo.complemento, nombre: '$nombre · zoclo', clave: 338, largoPulg: 96, alto: zoclo, cant: piezas));
    }
    return out;
  }

  /// Lo que sobra hasta esta medida se tapa con un ajuste; si es más, cabe otro mueble.
  static const double ajusteMaximo = 6;

  bool get tienePuerta => lados.values.any((l) => l.muebles.any((x) => x.tipo == TipoMuebleCloset.puerta));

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
            out.add('$t: el mueble de la esquina debe medir más de ${_f(tapado(p, i))}″, porque esa parte queda tapada.');
          } else if (n > 0 && v / n > 24) {
            out.add('$t: las puertas del mueble ${i + 1} pasan de 24″ de ancho.');
          }
        }
      }
      final s = sobra(p);
      if (s < -0.01) out.add('$t: los muebles se pasan ${_f(-s)}″ de la pared.');
      if (s > ajusteMaximo) out.add('$t: sobran ${_f(s)}″ sin mueble.');
    });
    if (forma == '4' && !tienePuerta) out.add('$nombre: falta la puerta de entrada en alguna pared.');
    if (porPared) {
      if (altoMueble < 24) out.add('$nombre: revisa el alto de la pared; la torre queda de ${_f(altoMueble)}″.');
      if (altoMueble > hoja) out.add('$nombre: la torre mide ${_f(altoMueble)}″ sin el zoclo y la hoja da ${_f(hoja)}″.');
      if (hastaElTecho && division) {
        if (altoDivision <= 0) {
          out.add('$nombre: no cabe el maletero arriba de ${_f(altoTorre)}″; baja la división.');
        } else if (altoDivision < divisionMinima) {
          out.add('$nombre: el maletero queda de solo ${_f(altoDivision)}″ de alto; baja la división.');
        }
      }
      if (puedeMaletero && maletero) {
        if (altoMaleteroReal <= 0) {
          out.add('$nombre: no queda espacio para maletero arriba de la torre.');
        } else if ((altoMaletero ?? 0) > maleteroMaximo + 0.01) {
          out.add('$nombre: el maletero de ${_f(altoMaletero!)}″ no cabe; se cotiza de ${_f(altoMaleteroReal)}″.');
        }
      }
    }
    if (tieneTocador) out.add('$nombre: el espejo y la luz del tocador no están incluidos; agrégalos en Extras.');
    return out;
  }

  String get tituloForma => switch (forma) {
    'lineal' => 'lineal',
    '4' => 'de cuatro paredes',
    _ => 'en $forma',
  };

  /// Cómo queda de piso a techo, en palabras.
  String get textoAlturas {
    final torre = 'torres de ${_f(altoMueble)}″ de alto';
    if (!porPared) return torre;
    if (hastaElTecho) return '$torre hasta el techo${conDivision ? ', con maletero integrado de ${_f(altoDivision)}″' : ''}';
    return conMaletero ? '$torre con maleteros de ${_f(altoMaleteroReal)}″ arriba' : '$torre, abierto arriba';
  }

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
        if ((cuenta[t] ?? 0) > 0 && t.esMueble)
          switch (t) {
            TipoMuebleCloset.colgar => _pl(cuenta[t]!, 'mueble para colgar', 'muebles para colgar'),
            TipoMuebleCloset.colgarDoble => _pl(cuenta[t]!, 'mueble de doble tubo', 'muebles de doble tubo'),
            TipoMuebleCloset.entrepanos => _pl(cuenta[t]!, 'torre con entrepaños', 'torres con entrepaños'),
            TipoMuebleCloset.cajones => _pl(cuenta[t]!, 'torre con cajones', 'torres con cajones'),
            _ => _pl(cuenta[t]!, 'tocador', 'tocadores'),
          },
    ];
    final medidas = [for (final p in lados.keys) '${_f(ocupado(p))}″'].join(' + ');
    return 'clóset $tituloForma de $medidas, $textoAlturas${partes.isEmpty ? '' : ' (${partes.join(', ')})'}';
  }

  List<String> get estandares => [
    'torres de ${_f(altoMueble)}″ de alto y ${_profundidades()} de fondo',
    if (conDivision) 'maletero integrado de ${_f(altoDivision)}″ de alto',
    if (conMaletero) 'maleteros de ${_f(altoMaleteroReal)}″ de alto',
    conFondo ? 'con respaldo' : 'sin respaldo',
    if (costados > 0) _pl(costados, 'costado a la vista', 'costados a la vista'),
    if (conVista) porPared ? 'vista al techo de ${_f(altoVista)}″' : 'remate de ${_f(altoRemate)}″',
  ];

  /// Las profundidades que se usan: "21″" o "18″ y 21″".
  String _profundidades() {
    final xs = {
      for (final l in lados.values)
        for (final x in l.muebles)
          if (x.ancho > 0 && x.tipo.esMueble) fondoDe(x),
    }.toList()..sort();
    if (xs.isEmpty) return '${_f(fondo)}″';
    final t = [for (final x in xs) '${_f(x)}″'];
    return t.length == 1 ? t.single : '${t.sublist(0, t.length - 1).join(', ')} y ${t.last}';
  }
}

String _pl(int n, String uno, String varios) => '$n ${n == 1 ? uno : varios}';
String _f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
