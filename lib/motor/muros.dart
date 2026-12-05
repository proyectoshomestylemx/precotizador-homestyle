import '../modelo/modelo.dart';
import 'calculo.dart';
import 'tramos.dart';

/// Qué hay en una punta del muro.
enum TipoPunta { nada, esquinero, esquinaOtroMuro, torre, hueco }

extension TipoPuntaTexto on TipoPunta {
  String get titulo => switch (this) {
        TipoPunta.nada => 'Nada (pared)',
        TipoPunta.esquinero => 'Esquinero 36″ × 36″ (se cobra aquí)',
        TipoPunta.esquinaOtroMuro => 'Esquina ya cobrada en otro muro',
        TipoPunta.torre => 'Torre',
        TipoPunta.hueco => 'Hueco (refri, estufa libre)',
      };
}

class Punta {
  TipoPunta tipo;
  int clave; // torre del catálogo
  double ancho; // hueco, pulgadas
  Punta({this.tipo = TipoPunta.nada, this.clave = 0, this.ancho = 36});
  Map<String, dynamic> toJson() => {'tipo': tipo.name, 'clave': clave, 'ancho': ancho};
  factory Punta.fromJson(Map<String, dynamic>? j) => j == null
      ? Punta()
      : Punta(
          tipo: TipoPunta.values.firstWhere((x) => x.name == j['tipo'], orElse: () => TipoPunta.nada),
          clave: (j['clave'] as num?)?.toInt() ?? 0,
          ancho: (j['ancho'] as num?)?.toDouble() ?? 36,
        );
}

/// Un tramo de color en la cinta del muro.
class Segmento {
  final String nombre;
  final double ancho;
  final String clase; // inferior, superior, esquinero, esquina, torre, hueco, libre
  const Segmento(this.nombre, this.ancho, this.clase);
}

/// Muro capturado con su medida total; la app resta esquinas, torres y huecos.
class Muro {
  String nombre;
  double largo; // pulgadas, de pared a pared
  Punta izquierda;
  Punta derecha;
  bool inferiores;
  int tarja;
  int cajoneras;
  double huecoInferior; // estufa u otro hueco en medio, solo abajo
  bool superiores;
  double altoSuperior;
  double fondoSuperior;
  double sinSuperior; // pulgadas sin superiores (repisa, campana, ventana)
  String cierre;
  Acabado? acabadoSuperior; // null = acabado del proyecto

  Muro({
    this.nombre = 'Muro',
    this.largo = 0,
    Punta? izquierda,
    Punta? derecha,
    this.inferiores = true,
    this.tarja = 0,
    this.cajoneras = 0,
    this.huecoInferior = 0,
    this.superiores = true,
    this.altoSuperior = 30,
    this.fondoSuperior = 12,
    this.sinSuperior = 0,
    this.cierre = 'Estándar',
    this.acabadoSuperior,
  })  : izquierda = izquierda ?? Punta(),
        derecha = derecha ?? Punta();

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'largo': largo,
        'izquierda': izquierda.toJson(),
        'derecha': derecha.toJson(),
        'inferiores': inferiores,
        'tarja': tarja,
        'cajoneras': cajoneras,
        'huecoInferior': huecoInferior,
        'superiores': superiores,
        'altoSuperior': altoSuperior,
        'fondoSuperior': fondoSuperior,
        'sinSuperior': sinSuperior,
        'cierre': cierre,
        'acabadoSuperior': acabadoSuperior?.toJson(),
      };

  factory Muro.fromJson(Map<String, dynamic> j) => Muro(
        nombre: j['nombre'] ?? 'Muro',
        largo: (j['largo'] as num?)?.toDouble() ?? 0,
        izquierda: Punta.fromJson(j['izquierda']),
        derecha: Punta.fromJson(j['derecha']),
        inferiores: j['inferiores'] ?? true,
        tarja: (j['tarja'] as num?)?.toInt() ?? 0,
        cajoneras: (j['cajoneras'] as num?)?.toInt() ?? 0,
        huecoInferior: (j['huecoInferior'] as num?)?.toDouble() ?? 0,
        superiores: j['superiores'] ?? true,
        altoSuperior: (j['altoSuperior'] as num?)?.toDouble() ?? 30,
        fondoSuperior: (j['fondoSuperior'] as num?)?.toDouble() ?? 12,
        sinSuperior: (j['sinSuperior'] as num?)?.toDouble() ?? 0,
        cierre: j['cierre'] ?? 'Estándar',
        acabadoSuperior: j['acabadoSuperior'] == null ? null : Acabado.fromJson(j['acabadoSuperior']),
      );

  static const double esquina = 36;

  List<Punta> get puntas => [izquierda, derecha];
  int get esquineros => puntas.where((p) => p.tipo == TipoPunta.esquinero).length;

  double anchoPunta(Modelo m, Punta p, {required bool abajo}) => switch (p.tipo) {
        TipoPunta.nada => 0,
        TipoPunta.esquinero || TipoPunta.esquinaOtroMuro => esquina,
        TipoPunta.torre => m.porClave[p.clave]?.ancho ?? 36,
        TipoPunta.hueco => abajo ? p.ancho : 0,
      };

  /// Pulgadas de gabinetes inferiores normales (sin esquinero).
  double netoInferior(Modelo m) => inferiores
      ? largo - anchoPunta(m, izquierda, abajo: true) - anchoPunta(m, derecha, abajo: true) - huecoInferior
      : 0;

  double netoSuperior(Modelo m) => superiores
      ? largo - anchoPunta(m, izquierda, abajo: false) - anchoPunta(m, derecha, abajo: false) - sinSuperior
      : 0;

  /// Tramos que la app costea con el motor del Excel.
  List<Tramo> tramos(Modelo m) {
    final out = <Tramo>[];
    final ni = netoInferior(m);
    if (inferiores && (ni > 0 || esquineros > 0)) {
      out.add(Tramo(
        tipo: TipoTramo.inferior,
        nombre: '$nombre · inferiores',
        largoPulg: (ni > 0 ? ni : 0) + esquineros * esquina,
        tarja: tarja,
        cajoneras: cajoneras,
        esquineros: esquineros,
        cierre: cierre,
      ));
    }
    final ns = netoSuperior(m);
    if (superiores && ns > 0) {
      out.add(Tramo(
        tipo: TipoTramo.superior,
        nombre: '$nombre · superiores',
        largoPulg: ns,
        alto: altoSuperior,
        fondo: fondoSuperior,
        cierre: cierre,
        acabado: acabadoSuperior?.copia(),
      ));
    }
    for (final (i, p) in puntas.indexed) {
      if (p.tipo == TipoPunta.torre && p.clave > 0) {
        out.add(Tramo(tipo: TipoTramo.torre, nombre: '$nombre · torre ${i == 0 ? 'izquierda' : 'derecha'}', clave: p.clave, cierre: cierre));
      }
    }
    return out;
  }

  Segmento _seg(Modelo m, Punta p, {required bool abajo}) {
    final a = anchoPunta(m, p, abajo: abajo);
    return switch (p.tipo) {
      TipoPunta.nada => const Segmento('', 0, 'libre'),
      TipoPunta.esquinero => Segmento(abajo ? 'Esquinero' : 'Sin superior', a, abajo ? 'esquinero' : 'libre'),
      TipoPunta.esquinaOtroMuro => Segmento('Esquina ya cobrada', a, 'esquina'),
      TipoPunta.torre => Segmento(m.porClave[p.clave]?.codigo ?? 'Torre', a, 'torre'),
      TipoPunta.hueco => abajo ? Segmento('Hueco', a, 'hueco') : const Segmento('', 0, 'libre'),
    };
  }

  List<Segmento> cinta(Modelo m, {required bool abajo}) {
    final out = <Segmento>[_seg(m, izquierda, abajo: abajo)];
    if (abajo) {
      if (inferiores) {
        out.add(Segmento('Inferiores', netoInferior(m), 'inferior'));
        if (huecoInferior > 0) out.add(Segmento('Hueco', huecoInferior, 'hueco'));
      } else {
        out.add(Segmento('Sin inferiores', largo - anchoPunta(m, izquierda, abajo: true) - anchoPunta(m, derecha, abajo: true), 'libre'));
      }
    } else {
      if (superiores) {
        out.add(Segmento('Superiores', netoSuperior(m), 'superior'));
        if (sinSuperior > 0) out.add(Segmento('Sin superior', sinSuperior, 'libre'));
      } else {
        out.add(Segmento('Sin superiores', largo - anchoPunta(m, izquierda, abajo: false) - anchoPunta(m, derecha, abajo: false), 'libre'));
      }
    }
    out.add(_seg(m, derecha, abajo: abajo));
    return out.where((s) => s.ancho.abs() > 0.001).toList();
  }

  List<String> avisos(Modelo m) => [
        if (largo <= 0) '$nombre: falta la medida total.',
        if (inferiores && netoInferior(m) < 0) '$nombre: las puntas y huecos miden más que el muro (abajo).',
        if (superiores && netoSuperior(m) < 0) '$nombre: las puntas y el espacio sin superiores miden más que el muro (arriba).',
      ];
}
