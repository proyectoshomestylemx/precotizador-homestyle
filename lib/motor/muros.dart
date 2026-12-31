import '../modelo/modelo.dart';
import 'calculo.dart';
import 'tramos.dart';

/// Qué hay en una punta del muro.
enum TipoPunta { nada, esquinero, esquinaOtroMuro, torre, hueco, libre }

extension TipoPuntaTexto on TipoPunta {
  String get titulo => switch (this) {
    TipoPunta.nada => 'Pared',
    TipoPunta.esquinero => 'Esquina: el esquinero va aquí',
    TipoPunta.esquinaOtroMuro => 'Esquina: el esquinero va en el otro muro',
    TipoPunta.torre => 'Torre o alacena',
    TipoPunta.hueco => 'Refri o hueco',
    TipoPunta.libre => 'Termina sin pared (lado visible)',
  };
}

/// Esquineros inferiores que se han usado (censo): en L de 36″ o ciego de 45″.
const esquinerosEstandar = {'ER36': 'Esquinero en L de 36″', 'BC45PA': 'Esquinero ciego de 45″'};

/// Qué hay arriba en una punta. [automatico] sigue lo de abajo.
enum ArribaPunta { automatico, esquinero, esquinaOtroMuro, corrido, libre }

class Punta {
  TipoPunta tipo;
  ArribaPunta arriba; // independiente de lo de abajo
  double libreArriba; // pulgadas sin gabinete, si arriba queda libre
  bool superiorMedida; // refri: gabinete encima aunque el ancho no esté en el catálogo
  int clave; // torre del catálogo (0 = torre a medida)
  double ancho; // hueco o torre a medida, pulgadas
  double alto; // torre a medida
  double fondo; // torre a medida
  String codigo; // esquinero
  bool refri; // hueco de refri: costados y superior encima
  Punta({
    this.tipo = TipoPunta.nada,
    this.clave = 0,
    this.ancho = 36,
    this.alto = 84,
    this.fondo = 24,
    this.codigo = 'ER36',
    this.refri = true,
    this.arriba = ArribaPunta.automatico,
    this.libreArriba = 12,
    this.superiorMedida = true,
  });
  Map<String, dynamic> toJson() => {
    'tipo': tipo.name,
    'clave': clave,
    'ancho': ancho,
    'alto': alto,
    'fondo': fondo,
    'codigo': codigo,
    'refri': refri,
    'arriba': arriba.name,
    'libreArriba': libreArriba,
    'superiorMedida': superiorMedida,
  };
  factory Punta.fromJson(Map<String, dynamic>? j) => j == null
      ? Punta()
      : Punta(
          tipo: TipoPunta.values.firstWhere((x) => x.name == j['tipo'], orElse: () => TipoPunta.nada),
          clave: (j['clave'] as num?)?.toInt() ?? 0,
          ancho: (j['ancho'] as num?)?.toDouble() ?? 36,
          alto: (j['alto'] as num?)?.toDouble() ?? 84,
          fondo: (j['fondo'] as num?)?.toDouble() ?? 24,
          codigo: j['codigo'] ?? 'ER36',
          refri: j['refri'] ?? false,
          arriba: ArribaPunta.values.firstWhere((x) => x.name == j['arriba'], orElse: () => ArribaPunta.automatico),
          libreArriba: (j['libreArriba'] as num?)?.toDouble() ?? 12,
          // Antes, un refri fuera de catálogo no llevaba gabinete encima: lo guardado no cambia.
          superiorMedida: j['superiorMedida'] ?? false,
        );

  /// Pulgadas que ocupa el esquinero en el muro donde se cobra (36 o 45).
  double get anchoEsquinero => double.tryParse(RegExp(r'\d+').firstMatch(codigo)?.group(0) ?? '') ?? 36;
}

/// Ménsulas o repisas colocadas en un muro.
class RepisaMuro {
  String tipo; // mensula (flotante gruesa) o repisa (tablero de ¾″)
  double ancho; // largo de cada una, pulgadas
  double fondo;
  double espesor; // solo ménsula
  int cant; // niveles, una arriba de otra
  bool soportes; // repisa con soportes L
  bool enLugarDeSuperiores; // ocupa ese ancho del muro y ahí no van gabinetes de arriba
  Acabado? acabado; // null = acabado del proyecto
  RepisaMuro({
    this.tipo = 'mensula',
    this.ancho = 36,
    this.fondo = 12,
    this.espesor = 3,
    this.cant = 2,
    this.soportes = true,
    this.enLugarDeSuperiores = true,
    this.acabado,
  });
  bool get esMensula => tipo == 'mensula';

  Map<String, dynamic> toJson() => {
    'tipo': tipo,
    'ancho': ancho,
    'fondo': fondo,
    'espesor': espesor,
    'cant': cant,
    'soportes': soportes,
    'enLugarDeSuperiores': enLugarDeSuperiores,
    'acabado': acabado?.toJson(),
  };
  factory RepisaMuro.fromJson(Map<String, dynamic> j) => RepisaMuro(
    tipo: j['tipo'] ?? 'mensula',
    ancho: (j['ancho'] as num?)?.toDouble() ?? 36,
    fondo: (j['fondo'] as num?)?.toDouble() ?? 12,
    espesor: (j['espesor'] as num?)?.toDouble() ?? 3,
    cant: (j['cant'] as num?)?.toInt() ?? 1,
    soportes: j['soportes'] ?? true,
    enLugarDeSuperiores: j['enLugarDeSuperiores'] ?? true,
    acabado: j['acabado'] == null ? null : Acabado.fromJson(j['acabado']),
  );

  /// "2 ménsulas de 36″ × 12″, grosor 3″".
  String get texto => textoRepisa(mensula: esMensula, cant: cant.toDouble(), largo: ancho, fondo: fondo, grosor: espesor);
}

String textoRepisa({required bool mensula, required double cant, required double largo, required double fondo, required double grosor}) {
  final n = mensula ? 'ménsula' : 'repisa';
  return '${_n(cant)} $n${cant == 1 ? '' : 's'} de ${_n(largo)}″ × ${_n(fondo)}″${mensula ? ', grosor ${_n(grosor)}″' : ''}';
}

/// Formas de barra que comparten pared.
enum FormaBarra { peninsula, vuelta, recta, pegada }

extension FormaBarraTexto on FormaBarra {
  String get titulo => switch (this) {
    FormaBarra.peninsula => 'Sale del muro',
    FormaBarra.vuelta => 'Sale y da vuelta',
    FormaBarra.recta => 'Sigue derecho',
    FormaBarra.pegada => 'Pegada a la pared',
  };
  String get ayuda => switch (this) {
    FormaBarra.peninsula => 'La barra empieza en la pared y sale hacia el cuarto.',
    FormaBarra.vuelta => 'Sale de la pared y luego dobla, frente al muro.',
    FormaBarra.recta => 'La pared termina y los muebles siguen en línea.',
    FormaBarra.pegada => 'Va a lo largo de la pared, con los bancos de frente.',
  };
}

/// Barra unida a un muro.
class Barra {
  FormaBarra forma;
  bool derecha; // en qué punta del muro va
  double fondo; // gabinete: 24 o 12
  double largo; // desde la pared (o desde donde termina, si sigue derecho)
  double largoVuelta; // segundo tramo, de punta a punta
  bool esquinero; // esquinero en la unión con el muro
  bool superioresEncima; // los gabinetes de arriba siguen sobre la barra
  int tarja;
  int parrilla;
  int cajoneras;
  bool panelTrasero;
  int costados;
  double vuelo; // cubierta para los bancos
  bool segundoNivel;
  double altoNivel;
  double fondoNivel;
  Acabado? acabado;
  Barra({
    this.forma = FormaBarra.peninsula,
    this.derecha = true,
    this.fondo = 24,
    this.largo = 60,
    this.largoVuelta = 48,
    this.esquinero = false,
    this.superioresEncima = false,
    this.tarja = 0,
    this.parrilla = 0,
    this.cajoneras = 0,
    this.panelTrasero = true,
    this.costados = 1,
    this.vuelo = 12,
    this.segundoNivel = false,
    this.altoNivel = 3,
    this.fondoNivel = 12,
    this.acabado,
  });

  Map<String, dynamic> toJson() => {
    'forma': forma.name,
    'derecha': derecha,
    'fondo': fondo,
    'largo': largo,
    'largoVuelta': largoVuelta,
    'esquinero': esquinero,
    'superioresEncima': superioresEncima,
    'tarja': tarja,
    'parrilla': parrilla,
    'cajoneras': cajoneras,
    'panelTrasero': panelTrasero,
    'costados': costados,
    'vuelo': vuelo,
    'segundoNivel': segundoNivel,
    'altoNivel': altoNivel,
    'fondoNivel': fondoNivel,
    'acabado': acabado?.toJson(),
  };
  factory Barra.fromJson(Map<String, dynamic> j) {
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    return Barra(
      forma: FormaBarra.values.firstWhere((x) => x.name == j['forma'], orElse: () => FormaBarra.peninsula),
      derecha: j['derecha'] ?? true,
      fondo: d('fondo', 24),
      largo: d('largo', 60),
      largoVuelta: d('largoVuelta', 48),
      esquinero: j['esquinero'] ?? false,
      superioresEncima: j['superioresEncima'] ?? false,
      tarja: (j['tarja'] as num?)?.toInt() ?? 0,
      parrilla: (j['parrilla'] as num?)?.toInt() ?? 0,
      cajoneras: (j['cajoneras'] as num?)?.toInt() ?? 0,
      panelTrasero: j['panelTrasero'] ?? true,
      costados: (j['costados'] as num?)?.toInt() ?? 1,
      vuelo: d('vuelo', 12),
      segundoNivel: j['segundoNivel'] ?? false,
      altoNivel: d('altoNivel', 3),
      fondoNivel: d('fondoNivel', 12),
      acabado: j['acabado'] == null ? null : Acabado.fromJson(j['acabado']),
    );
  }

  bool get saleDelMuro => forma == FormaBarra.peninsula || forma == FormaBarra.vuelta;
  bool get daVuelta => forma == FormaBarra.vuelta;
  bool get conEsquinero => saleDelMuro && esquinero;

  /// Tarja, parrilla y cajoneras necesitan gabinete de 24″.
  bool get cabeEquipo => fondo >= 24;

  /// Pulgadas del muro que ocupa abajo.
  double get ocupaAbajo => switch (forma) {
    FormaBarra.recta => 0,
    FormaBarra.pegada => largo,
    // Esquineros del catálogo: ER36 (36″ × 36″) o BARR24x36 (24″ en el muro y 36″ en la barra).
    _ => esquinero ? (fondo >= 24 ? 36 : 24) : fondo,
  };

  /// Pulgadas del muro sin gabinetes de arriba.
  double get ocupaArriba => superioresEncima ? 0 : (forma == FormaBarra.pegada ? largo : (saleDelMuro ? fondo : 0));

  /// Largo de los muebles, contando la esquina de la vuelta una sola vez.
  double get largoTotal {
    if (!daVuelta) return largo;
    final v = largoVuelta - fondo;
    return largo + (v > 0 ? v : 0);
  }

  List<String> get esquinas => [if (conEsquinero) cabeEquipo ? 'ER36' : 'BARR24x36', if (daVuelta && cabeEquipo) 'ER36'];
  // El ER36 de la vuelta ocupa 36″ de cada lado, y la esquina (24″) solo cuenta una vez en el largo.
  double get largoEsquinas => (conEsquinero ? 36 : 0) + (daVuelta && cabeEquipo ? 48 : 0);

  double get _vuelo => forma == FormaBarra.pegada ? 1.5 : vuelo;

  Tramo tramo(String nombre, String cierre) => Tramo(
    tipo: TipoTramo.isla,
    nombre: nombre,
    largoPulg: largoTotal,
    fondo: fondo,
    tarja: cabeEquipo ? tarja : 0,
    parrilla: cabeEquipo ? parrilla : 0,
    cajoneras: cabeEquipo ? cajoneras : 0,
    panelTrasero: panelTrasero && forma != FormaBarra.pegada,
    costados: costados,
    esquinas: esquinas,
    largoEsquinas: largoEsquinas,
    vuelo: _vuelo,
    segundoNivel: segundoNivel,
    altoNivel: altoNivel,
    fondoNivel: fondoNivel,
    cierre: cierre,
    acabado: acabado?.copia(),
  ).estandar();

  String get texto =>
      'barra de ${_n(largoTotal)}″ con fondo de ${_n(fondo)}″${textoEquipo(cabeEquipo ? tarja : 0, cabeEquipo ? parrilla : 0, segundoNivel, altoNivel)}';
}

/// ", con tarja y desayunador 3″ más alto" (islas y barras).
String textoEquipo(int tarja, int parrilla, bool nivel, double alto) {
  final x = [if (tarja > 0) 'tarja', if (parrilla > 0) 'parrilla', if (nivel) 'desayunador ${_n(alto)}″ más alto'];
  if (x.isEmpty) return '';
  return ', con ${x.length == 1 ? x.first : '${x.sublist(0, x.length - 1).join(', ')} y ${x.last}'}';
}

/// Los muebles de una isla o barra, de color y a escala.
List<Segmento> segmentosIsla(Modelo m, Tramo t) {
  double ancho(String c) => m.catalogo.where((p) => p.codigo.trim() == c).firstOrNull?.ancho ?? 0;
  final tarja = t.tarja > 0 ? t.tarja.toDouble() : 0.0;
  final parrilla = t.parrilla > 0 ? t.parrilla.toDouble() : 0.0;
  final caj = t.cajoneras > 0 ? ancho('DR${_n(t.anchoCajonera)}C${t.cajones}') * t.cajoneras : 0.0;
  return [
    if (t.largoEsquinas > 0) Segmento(t.esquinas.length > 1 ? 'Esquineros' : 'Esquinero', t.largoEsquinas, 'esquinero'),
    if (tarja > 0) Segmento('Tarja', tarja, 'barra'),
    if (parrilla > 0) Segmento('Parrilla', parrilla, 'barra'),
    if (caj > 0) Segmento(t.cajoneras > 1 ? '${t.cajoneras} cajoneras' : 'Cajonera', caj, 'barra'),
    Segmento('Gabinetes', t.largoPulg - t.largoEsquinas - tarja - parrilla - caj, 'barra'),
  ].where((s) => s.ancho > 0.001).toList();
}

/// Un tramo de color en la cinta del muro.
class Segmento {
  final String nombre;
  final double ancho;
  final String clase; // inferior, superior, esquinero, esquina, torre, hueco, repisa, barra, libre
  const Segmento(this.nombre, this.ancho, this.clase);
}

/// Cómo se une un muro con el anterior en la vista de planta.
enum UnionMuro { automatica, derecha, izquierda, enfrente, aparte }

Map<String, double> _posiciones(dynamic j) => {for (final e in ((j ?? {}) as Map).entries) e.key.toString(): (e.value as num).toDouble()};

/// Muro capturado con su medida total; la app resta esquinas, torres y huecos.
class Muro {
  String nombre;
  double largo; // pulgadas, de pared a pared
  Punta izquierda;
  Punta derecha;
  bool inferiores;
  double fondoInferior;
  int tarja;
  int cajoneras;
  double huecoInferior; // estufa u otro hueco en medio, solo abajo
  bool superiores;
  double altoSuperior;
  double fondoSuperior;
  double sinSuperior; // pulgadas sin superiores (repisa, campana, ventana)
  String cierre;
  Acabado? acabadoSuperior; // null = acabado del proyecto
  bool vistaTecho; // vista de 4″ arriba de los superiores (hasta el plafón)
  bool esquineroSuperior; // superior de esquina EW24 (ocupa 24″ en cada muro)
  bool ajustesAuto; // un ajuste de 3″ en cada punta contra pared
  // Estándares del censo de proyectos.
  bool tarjaAntifugas; // SBA
  double anchoCajonera;
  int cajones;
  bool puertaAlta; // bases de puerta alta
  String estufa; // ninguna, piso (hueco sin mueble) o parrilla (base BP)
  double anchoEstufa;
  bool costadosAuto; // costados de refri y de lados visibles
  List<RepisaMuro> repisas; // ménsulas y repisas de este muro
  Barra? barra; // barra unida a este muro
  // Vista de planta: no cambia el precio.
  UnionMuro union; // cómo se une con el muro anterior
  double? separacion; // de frente al anterior: pulgadas entre los dos muros
  Map<String, double> posiciones; // dónde empieza la tarja, la estufa..., desde la punta izquierda

  Muro({
    this.nombre = 'Muro',
    this.largo = 0,
    Punta? izquierda,
    Punta? derecha,
    this.inferiores = true,
    this.fondoInferior = 24,
    this.tarja = 0,
    this.cajoneras = 0,
    this.huecoInferior = 0,
    this.superiores = true,
    this.altoSuperior = 30,
    this.fondoSuperior = 12,
    this.sinSuperior = 0,
    this.cierre = 'Estándar',
    this.acabadoSuperior,
    this.vistaTecho = true,
    this.esquineroSuperior = true,
    this.ajustesAuto = true,
    this.tarjaAntifugas = true,
    this.anchoCajonera = 21,
    this.cajones = 3,
    this.puertaAlta = true,
    this.estufa = 'ninguna',
    this.anchoEstufa = 30,
    this.costadosAuto = true,
    List<RepisaMuro>? repisas,
    this.barra,
    this.union = UnionMuro.automatica,
    this.separacion,
    Map<String, double>? posiciones,
  }) : repisas = repisas ?? [],
       posiciones = posiciones ?? {},
       izquierda = izquierda ?? Punta(),
       derecha = derecha ?? Punta();

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'largo': largo,
    'izquierda': izquierda.toJson(),
    'derecha': derecha.toJson(),
    'inferiores': inferiores,
    'fondoInferior': fondoInferior,
    'tarja': tarja,
    'cajoneras': cajoneras,
    'huecoInferior': huecoInferior,
    'superiores': superiores,
    'altoSuperior': altoSuperior,
    'fondoSuperior': fondoSuperior,
    'sinSuperior': sinSuperior,
    'cierre': cierre,
    'acabadoSuperior': acabadoSuperior?.toJson(),
    'vistaTecho': vistaTecho,
    'esquineroSuperior': esquineroSuperior,
    'ajustesAuto': ajustesAuto,
    'tarjaAntifugas': tarjaAntifugas,
    'anchoCajonera': anchoCajonera,
    'cajones': cajones,
    'puertaAlta': puertaAlta,
    'estufa': estufa,
    'anchoEstufa': anchoEstufa,
    'costadosAuto': costadosAuto,
    'repisas': repisas.map((x) => x.toJson()).toList(),
    'barra': barra?.toJson(),
    'union': union.name,
    'separacion': separacion,
    'posiciones': posiciones,
  };

  factory Muro.fromJson(Map<String, dynamic> j) => Muro(
    nombre: j['nombre'] ?? 'Muro',
    largo: (j['largo'] as num?)?.toDouble() ?? 0,
    izquierda: Punta.fromJson(j['izquierda']),
    derecha: Punta.fromJson(j['derecha']),
    inferiores: j['inferiores'] ?? true,
    fondoInferior: (j['fondoInferior'] as num?)?.toDouble() ?? 24,
    tarja: (j['tarja'] as num?)?.toInt() ?? 0,
    cajoneras: (j['cajoneras'] as num?)?.toInt() ?? 0,
    huecoInferior: (j['huecoInferior'] as num?)?.toDouble() ?? 0,
    superiores: j['superiores'] ?? true,
    altoSuperior: (j['altoSuperior'] as num?)?.toDouble() ?? 30,
    fondoSuperior: (j['fondoSuperior'] as num?)?.toDouble() ?? 12,
    sinSuperior: (j['sinSuperior'] as num?)?.toDouble() ?? 0,
    cierre: j['cierre'] ?? 'Estándar',
    acabadoSuperior: j['acabadoSuperior'] == null ? null : Acabado.fromJson(j['acabadoSuperior']),
    // Proyectos guardados antes de los complementos automáticos no los traen.
    vistaTecho: j['vistaTecho'] ?? false,
    esquineroSuperior: j['esquineroSuperior'] ?? false,
    ajustesAuto: j['ajustesAuto'] ?? false,
    // Antes de los estándares del censo: SB, DR18C3, bases de cajón y puerta, sin costados.
    tarjaAntifugas: j['tarjaAntifugas'] ?? false,
    anchoCajonera: (j['anchoCajonera'] as num?)?.toDouble() ?? 18,
    cajones: (j['cajones'] as num?)?.toInt() ?? 3,
    puertaAlta: j['puertaAlta'] ?? false,
    estufa: j['estufa'] ?? 'ninguna',
    anchoEstufa: (j['anchoEstufa'] as num?)?.toDouble() ?? 30,
    costadosAuto: j['costadosAuto'] ?? false,
    repisas: ((j['repisas'] ?? []) as List).map((e) => RepisaMuro.fromJson(e)).toList(),
    barra: j['barra'] == null ? null : Barra.fromJson(j['barra']),
    union: UnionMuro.values.firstWhere((x) => x.name == j['union'], orElse: () => UnionMuro.automatica),
    separacion: (j['separacion'] as num?)?.toDouble(),
    posiciones: _posiciones(j['posiciones']),
  );

  static const double esquina = 36;
  static const double esquinaSuperior = 24;
  static const int claveZoclo = 338;
  static const int claveAjuste = 340;
  static const int claveVista = 341;

  List<Punta> get puntas => [izquierda, derecha];
  int get esquineros => puntas.where((p) => p.tipo == TipoPunta.esquinero).length;

  /// Superior de esquina del catálogo (EW24 con el alto de los superiores), si aplica.
  Pieza? esquineroArriba(Modelo m) {
    if (!superiores || fondoSuperior != 12) return null;
    for (final p in m.catalogo) {
      if (p.codigo.startsWith('EW24') && p.alto == altoSuperior) return p;
    }
    return null;
  }

  /// Dónde se puede elegir lo de arriba aparte de lo de abajo.
  static bool eligeArriba(Punta p) => p.tipo == TipoPunta.nada || p.tipo == TipoPunta.esquinero || p.tipo == TipoPunta.esquinaOtroMuro;

  /// Lo que queda arriba en una punta, ya resuelto el automático.
  ArribaPunta arribaDe(Modelo m, Punta p) {
    if (!eligeArriba(p)) return ArribaPunta.automatico;
    if (p.arriba != ArribaPunta.automatico) {
      final esq = p.arriba == ArribaPunta.esquinero || p.arriba == ArribaPunta.esquinaOtroMuro;
      return esq && esquineroArriba(m) == null ? ArribaPunta.libre : p.arriba;
    }
    if (p.tipo == TipoPunta.nada) return ArribaPunta.corrido;
    if (!esquineroSuperior || esquineroArriba(m) == null) return ArribaPunta.libre;
    return p.tipo == TipoPunta.esquinero ? ArribaPunta.esquinero : ArribaPunta.esquinaOtroMuro;
  }

  double _anchoLibre(Punta p) => switch (p.arriba) {
    ArribaPunta.libre => p.libreArriba,
    ArribaPunta.automatico => p.tipo == TipoPunta.esquinero ? p.anchoEsquinero : esquina,
    _ => esquinaSuperior,
  };

  double anchoPunta(Modelo m, Punta p, {required bool abajo}) => switch (p.tipo) {
    TipoPunta.nada || TipoPunta.esquinero || TipoPunta.esquinaOtroMuro when !abajo => switch (arribaDe(m, p)) {
      ArribaPunta.esquinero || ArribaPunta.esquinaOtroMuro => esquinaSuperior,
      ArribaPunta.libre => _anchoLibre(p),
      _ => 0,
    },
    TipoPunta.nada || TipoPunta.libre => 0,
    TipoPunta.esquinero => p.anchoEsquinero,
    TipoPunta.esquinaOtroMuro => esquina,
    TipoPunta.torre => p.clave > 0 ? (m.porClave[p.clave]?.ancho ?? 36) : p.ancho,
    TipoPunta.hueco => abajo ? p.ancho : (p.refri && costadosAuto && superiores ? p.ancho : 0),
  };

  /// Largo de cubierta sobre este muro: de pared a pared, sin refri, torres ni estufa de piso.
  /// En la esquina que se cobra en otro muro solo resta el fondo de la cubierta (25.5″).
  double largoCubierta(Modelo m) {
    if (!inferiores) return 0;
    var l = largo - huecoEstufa - huecoInferior;
    // La cubierta de la barra se mide aparte, desde la pared.
    final b = barra;
    if (b != null) l -= b.forma == FormaBarra.pegada ? b.largo : (b.saleDelMuro ? b.fondo : 0);
    for (final p in puntas) {
      l -= switch (p.tipo) {
        TipoPunta.torre || TipoPunta.hueco => anchoPunta(m, p, abajo: true),
        TipoPunta.esquinaOtroMuro => 25.5,
        _ => 0,
      };
    }
    return l > 0 ? l : 0;
  }

  double get _barraAbajo => barra?.ocupaAbajo ?? 0;
  double get _barraArriba => barra?.ocupaArriba ?? 0;

  /// La barra está en esta punta (0 = izquierda, 1 = derecha).
  bool _barraEn(int i) => barra != null && barra!.derecha == (i == 1);

  /// Hueco de estufa de piso (sin mueble).
  double get huecoEstufa => estufa == 'piso' ? anchoEstufa : 0;

  /// Pulgadas de gabinetes inferiores normales (sin esquinero).
  double netoInferior(Modelo m) =>
      inferiores ? largo - anchoPunta(m, izquierda, abajo: true) - anchoPunta(m, derecha, abajo: true) - huecoInferior - huecoEstufa - _barraAbajo : 0;

  /// Pulgadas del muro donde van ménsulas o repisas en lugar de superiores.
  double get anchoRepisas => repisas.where((x) => x.enLugarDeSuperiores && x.cant > 0).fold(0.0, (a, x) => a + x.ancho);

  /// Lo que queda arriba entre las dos puntas.
  double libreArriba(Modelo m) => largo - anchoPunta(m, izquierda, abajo: false) - anchoPunta(m, derecha, abajo: false) - _barraArriba;

  double netoSuperior(Modelo m) => superiores ? libreArriba(m) - sinSuperior - anchoRepisas : 0;

  /// Tramos que la app costea con el motor del Excel.
  List<Tramo> tramos(Modelo m) {
    final out = <Tramo>[];
    final ni = netoInferior(m);
    if (inferiores && (ni > 0 || esquineros > 0)) {
      out.add(
        Tramo(
          tipo: TipoTramo.inferior,
          nombre: '$nombre · inferiores',
          largoPulg: (ni > 0 ? ni : 0) + puntas.where((p) => p.tipo == TipoPunta.esquinero).fold(0.0, (a, p) => a + p.anchoEsquinero),
          fondo: fondoInferior,
          tarja: tarja,
          cajoneras: cajoneras,
          esquineros: esquineros,
          cierre: cierre,
          anchoCajonera: anchoCajonera,
          cajones: cajones,
          puertaAlta: puertaAlta,
          tarjaAntifugas: tarjaAntifugas,
          esquineroCodigo: puntas.firstWhere((p) => p.tipo == TipoPunta.esquinero, orElse: () => Punta()).codigo,
          parrilla: estufa == 'parrilla' ? anchoEstufa.round() : 0,
        ),
      );
    }
    final ns = netoSuperior(m);
    if (superiores && ns > 0) {
      out.add(
        Tramo(
          tipo: TipoTramo.superior,
          nombre: '$nombre · superiores',
          largoPulg: ns,
          alto: altoSuperior,
          fondo: fondoSuperior,
          cierre: cierre,
          acabado: acabadoSuperior?.copia(),
        ),
      );
    }
    final ew = esquineroArriba(m);
    final esqArriba = puntas.where((p) => arribaDe(m, p) == ArribaPunta.esquinero).length;
    if (ew != null && esqArriba > 0) {
      out.add(
        Tramo(
          tipo: TipoTramo.pieza,
          nombre: '$nombre · esquinero superior',
          clave: ew.clave,
          cant: esqArriba.toDouble(),
          cierre: cierre,
          acabado: acabadoSuperior?.copia(),
        ),
      );
    }
    // Complementos que el Excel casi siempre lleva.
    // Donde la barra sigue derecho no hay pared.
    bool sinPared(int i) => _barraEn(i) && barra!.forma == FormaBarra.recta;
    final ajAbajo = puntas.indexed.where((e) => (e.$2.tipo == TipoPunta.nada || e.$2.tipo == TipoPunta.hueco) && !sinPared(e.$1)).length;
    final ajArriba = puntas.indexed
        .where((e) => (e.$2.tipo == TipoPunta.hueco || arribaDe(m, e.$2) == ArribaPunta.corrido) && !sinPared(e.$1) && !(_barraEn(e.$1) && _barraArriba > 0))
        .length;
    if (ajustesAuto) {
      if (inferiores && ni > 0 && ajAbajo > 0) {
        out.add(Tramo(tipo: TipoTramo.complemento, nombre: '$nombre · ajustes abajo', clave: claveAjuste, cant: ajAbajo.toDouble(), largoPulg: 3, alto: 30.5));
      }
      if (superiores && ns > 0 && ajArriba > 0) {
        out.add(
          Tramo(
            tipo: TipoTramo.complemento,
            nombre: '$nombre · ajustes arriba',
            clave: claveAjuste,
            cant: ajArriba.toDouble(),
            largoPulg: 3,
            alto: altoSuperior,
            acabado: acabadoSuperior?.copia(),
          ),
        );
      }
    }
    if (vistaTecho && superiores && ns > 0) {
      out.add(
        Tramo(
          tipo: TipoTramo.complemento,
          nombre: '$nombre · vista al techo',
          clave: claveVista,
          cant: (ns / 96).ceilToDouble(),
          largoPulg: 96,
          alto: 4,
          acabado: acabadoSuperior?.copia(),
        ),
      );
    }
    if (barra != null && barra!.largo > 0) out.add(barra!.tramo('$nombre · barra', cierre));
    for (final (i, x) in repisas.indexed) {
      if (x.cant <= 0 || x.ancho <= 0) continue;
      out.add(
        Tramo(
          tipo: TipoTramo.repisa,
          nombre: '$nombre · ${x.esMensula ? 'ménsulas' : 'repisas'}${repisas.length > 1 ? ' ${i + 1}' : ''}',
          clave: x.esMensula ? claveMensula : claveRepisa,
          cant: x.cant.toDouble(),
          largoPulg: x.ancho,
          fondo: x.fondo,
          espesorMensula: x.espesor,
          soportes: x.soportes,
          acabado: x.acabado?.copia(),
        ),
      );
    }
    for (final (i, p) in puntas.indexed) {
      final lado = i == 0 ? 'izquierda' : 'derecha';
      if (p.tipo == TipoPunta.torre && p.clave > 0) {
        out.add(Tramo(tipo: TipoTramo.torre, nombre: '$nombre · torre $lado', clave: p.clave, cierre: cierre));
      } else if (p.tipo == TipoPunta.torre && p.ancho > 0) {
        // Torre a medida (como en los proyectos reales): 2 puertas y entrepaños cada ~16″.
        out.add(
          Tramo(
            tipo: TipoTramo.especial,
            nombre: '$nombre · torre $lado',
            tipoGab: 'T',
            largoPulg: p.ancho,
            alto: p.alto,
            fondo: p.fondo,
            puertas: p.ancho > 24 ? 2 : 1,
            entrepanos: ((p.alto - 4) / 16).floor().clamp(1, 8),
            cierre: cierre,
          ),
        );
      }
      if (!costadosAuto) continue;
      final pa = m.catalogo.where((x) => x.codigo.trim() == 'PA2C').firstOrNull;
      if (pa == null) continue;
      if (p.tipo == TipoPunta.hueco && p.refri) {
        // Refri: un costado a cada lado, del piso hasta arriba de los superiores, y un superior encima.
        final altoCostado = superiores ? 54 + altoSuperior : 84.0;
        out.add(Tramo(tipo: TipoTramo.panel, nombre: '$nombre · costados de refri', clave: pa.clave, cant: 2, largoPulg: 25, alto: altoCostado));
        if (superiores) {
          final w = m.catalogo.where((x) => x.codigo.trim() == 'W${p.ancho.round()}x18D24').firstOrNull;
          if (w != null) {
            out.add(Tramo(tipo: TipoTramo.pieza, nombre: '$nombre · superior de refri', clave: w.clave, cierre: cierre, acabado: acabadoSuperior?.copia()));
          } else if (p.superiorMedida && p.ancho > 0) {
            out.add(
              Tramo(
                tipo: TipoTramo.refri,
                nombre: '$nombre · superior de refri',
                largoPulg: p.ancho,
                alto: altoCostado,
                costados: 0,
                cierre: cierre,
                acabado: acabadoSuperior?.copia(),
              ),
            );
          }
        }
      }
      // Lado de arriba que queda a la vista: punta sin pared, espacio libre junto a la esquina o encima de la barra.
      final vistaArriba =
          p.tipo == TipoPunta.libre ||
          p.arriba == ArribaPunta.libre && eligeArriba(p) ||
          sinPared(i) ||
          (_barraEn(i) && _barraArriba > 0 && p.tipo == TipoPunta.nada);
      if (p.tipo == TipoPunta.libre || vistaArriba) {
        // Abajo, la barra tapa ese lado.
        if (p.tipo == TipoPunta.libre && !_barraEn(i) && inferiores && ni > 0) {
          out.add(Tramo(tipo: TipoTramo.panel, nombre: '$nombre · costado $lado abajo', clave: pa.clave, largoPulg: fondoInferior + 1, alto: 34.5));
        }
        if (vistaArriba && superiores && ns > 0) {
          out.add(
            Tramo(
              tipo: TipoTramo.panel,
              nombre: '$nombre · costado $lado arriba',
              clave: pa.clave,
              largoPulg: fondoSuperior + 1,
              alto: altoSuperior,
              acabado: acabadoSuperior?.copia(),
            ),
          );
        }
      }
    }
    return out;
  }

  /// Estándares que se usaron en este muro, en palabras simples (para el resumen y el PDF interno).
  List<String> estandares(Modelo m) => [
    for (final p in puntas.where((p) => p.tipo == TipoPunta.esquinero)) esquinerosEstandar[p.codigo] ?? p.codigo,
    if (puntas.any((p) => arribaDe(m, p) == ArribaPunta.esquinero)) 'esquinero superior de 24″',
    if (inferiores && tarja > 0) 'tarja de $tarja″${tarjaAntifugas ? ' con antifugas' : ''}',
    if (inferiores && cajoneras > 0) '$cajoneras cajonera${cajoneras > 1 ? 's' : ''} de ${_n(anchoCajonera)}″ con $cajones cajones',
    if (estufa == 'parrilla') 'base de parrilla de ${_n(anchoEstufa)}″',
    if (estufa == 'piso') 'hueco de estufa de ${_n(anchoEstufa)}″',
    if (inferiores && puertaAlta) 'bases de puerta alta',
    if (superiores && netoSuperior(m) > 0) 'superiores de ${_n(altoSuperior)}″',
    if (barra != null) barra!.texto,
    for (final x in repisas.where((x) => x.cant > 0)) x.texto,
    for (final p in puntas.where((p) => p.tipo == TipoPunta.torre && p.clave == 0)) 'torre de ${_n(p.ancho)}″ × ${_n(p.alto)}″ × ${_n(p.fondo)}″',
    for (final p in puntas.where((p) => p.tipo == TipoPunta.hueco && p.refri && costadosAuto)) 'refri de ${_n(p.ancho)}″ con costados',
  ];

  /// Lo que ocupa una punta, abajo o arriba.
  Segmento segmentoPunta(Modelo m, Punta p, {required bool abajo}) {
    final a = anchoPunta(m, p, abajo: abajo);
    if (!abajo && eligeArriba(p)) {
      return switch (arribaDe(m, p)) {
        ArribaPunta.esquinero => Segmento('Esquinero', a, 'esquinero'),
        ArribaPunta.esquinaOtroMuro => Segmento('Esquina', a, 'esquina'),
        ArribaPunta.libre =>
          p.arriba == ArribaPunta.automatico && p.tipo == TipoPunta.esquinaOtroMuro ? Segmento('Esquina', a, 'esquina') : Segmento('Sin superior', a, 'libre'),
        _ => const Segmento('', 0, 'libre'),
      };
    }
    return switch (p.tipo) {
      TipoPunta.nada || TipoPunta.libre => const Segmento('', 0, 'libre'),
      TipoPunta.esquinero => Segmento(p.codigo == 'BC45PA' ? 'Esquinero ciego' : 'Esquinero en L', a, 'esquinero'),
      TipoPunta.esquinaOtroMuro => Segmento('Esquina', a, 'esquina'),
      TipoPunta.torre => Segmento(p.clave > 0 ? (m.porClave[p.clave]?.codigo ?? 'Torre') : 'Torre', a, 'torre'),
      TipoPunta.hueco =>
        abajo ? Segmento(p.refri ? 'Refri' : 'Hueco', a, 'hueco') : (a > 0 ? Segmento('Sobre refri', a, 'superior') : const Segmento('', 0, 'libre')),
    };
  }

  List<Segmento> cinta(Modelo m, {required bool abajo}) {
    final out = <Segmento>[segmentoPunta(m, izquierda, abajo: abajo)];
    final b = barra;
    final segBarra = b == null
        ? null
        : abajo
        ? Segmento(b.conEsquinero ? 'Barra con esquinero' : 'Barra', b.ocupaAbajo, 'barra')
        : Segmento('Sobre la barra', b.ocupaArriba, 'libre');
    if (segBarra != null && !b!.derecha) out.add(segBarra);
    if (abajo) {
      if (inferiores) {
        final partes = [if (tarja > 0) 'tarja', if (estufa == 'parrilla') 'parrilla', if (cajoneras > 0) '$cajoneras cajonera${cajoneras > 1 ? 's' : ''}'];
        out.add(Segmento(partes.isEmpty ? 'Inferiores' : 'Inferiores · ${partes.join(' · ')}', netoInferior(m), 'inferior'));
        if (huecoEstufa > 0) out.add(Segmento('Estufa', huecoEstufa, 'hueco'));
        if (huecoInferior > 0) out.add(Segmento('Hueco', huecoInferior, 'hueco'));
      } else {
        out.add(Segmento('Sin inferiores', largo - anchoPunta(m, izquierda, abajo: true) - anchoPunta(m, derecha, abajo: true) - _barraAbajo, 'libre'));
      }
    } else {
      if (superiores) {
        out.add(Segmento(acabadoSuperior?.linea == 'Melam. Blanca' ? 'Superiores blancos' : 'Superiores', netoSuperior(m), 'superior'));
        if (sinSuperior > 0) out.add(Segmento('Sin superior', sinSuperior, 'libre'));
      } else {
        out.add(Segmento('Sin superiores', libreArriba(m) - anchoRepisas, 'libre'));
      }
      for (final x in repisas.where((x) => x.enLugarDeSuperiores && x.cant > 0)) {
        out.add(Segmento('${x.cant} ${x.esMensula ? 'ménsula' : 'repisa'}${x.cant == 1 ? '' : 's'}', x.ancho, 'repisa'));
      }
    }
    if (segBarra != null && b!.derecha) out.add(segBarra);
    out.add(segmentoPunta(m, derecha, abajo: abajo));
    return out.where((s) => s.ancho.abs() > 0.001).toList();
  }

  List<String> avisos(Modelo m) => [
    if (largo <= 0) '$nombre: falta la medida total.',
    if (inferiores && netoInferior(m) < 0) '$nombre: las puntas y huecos miden más que el muro (abajo).',
    if (superiores && netoSuperior(m) < 0) '$nombre: las puntas, las ménsulas y el espacio sin superiores miden más que el muro (arriba).',
    if (!superiores && anchoRepisas > libreArriba(m)) '$nombre: las ménsulas o repisas miden más que el muro.',
    if (superiores &&
        esquineroArriba(m) == null &&
        puntas.any((p) => eligeArriba(p) && (p.arriba == ArribaPunta.esquinero || p.arriba == ArribaPunta.esquinaOtroMuro)))
      '$nombre: no hay esquinero de arriba de ${_n(altoSuperior)}″ de alto con ese fondo; ese espacio quedó sin gabinete.',
    for (final p in puntas)
      if (p.tipo == TipoPunta.hueco && p.refri && costadosAuto && superiores && !p.superiorMedida && !_refriCatalogo(m, p.ancho))
        '$nombre: el refri de ${_n(p.ancho)}″ no lleva gabinete encima; abre el muro y vuelve a escribir el ancho para agregarlo.',
    if (barra != null) ...[
      if (barra!.largo <= 0) '$nombre: falta el largo de la barra.',
      if (barra!.largoTotal < barra!.largoEsquinas) '$nombre: los esquineros de la barra miden más que la barra.',
      if (barra!.daVuelta && barra!.largoVuelta <= barra!.fondo) '$nombre: la vuelta de la barra debe medir más que su fondo.',
      if (barra!.forma != FormaBarra.pegada && !{TipoPunta.nada, TipoPunta.libre}.contains(puntas[barra!.derecha ? 1 : 0].tipo))
        '$nombre: en la punta de la barra ya hay otro mueble; pon la barra en la otra punta o marca esa punta como "Pared".',
    ],
  ];

  static bool _refriCatalogo(Modelo m, double ancho) => m.catalogo.any((x) => x.codigo.trim() == 'W${ancho.round()}x18D24');
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
