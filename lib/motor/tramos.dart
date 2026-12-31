// Captura rápida por pies lineales.
//
// Cada tramo (inferior, superior, isla, torre, panel, pieza) se convierte
// automáticamente en piezas reales del catálogo del Excel. Luego el motor
// calcula el costo exacto de esas piezas, igual que la hoja COT.

import 'dart:math' as math;

import '../modelo/modelo.dart';
import 'calculo.dart';
import 'especial.dart';

enum TipoTramo { inferior, superior, isla, torre, panel, pieza, especial, complemento, repisa, refri }

/// Claves del Excel para lo que va sobre la pared.
const int claveMensula = 317; // ME: repisa flotante gruesa, hueca, forrada por todos lados
const int claveRepisa = 310; // PA2C: tablero de ¾″ con dos caras

extension TipoTramoTexto on TipoTramo {
  String get titulo => switch (this) {
    TipoTramo.inferior => 'Muebles inferiores',
    TipoTramo.superior => 'Muebles superiores',
    TipoTramo.isla => 'Isla',
    TipoTramo.torre => 'Torre / alacena',
    TipoTramo.panel => 'Panel o costado',
    TipoTramo.pieza => 'Pieza del catálogo',
    TipoTramo.especial => 'Pieza especial (medidas libres)',
    TipoTramo.complemento => 'Zoclo, ajuste o vista',
    TipoTramo.repisa => 'Ménsula o repisa',
    TipoTramo.refri => 'Torre de refrigerador',
  };
}

class Tramo {
  TipoTramo tipo;
  String nombre;
  double largoPulg; // longitud neta en pulgadas
  double fondo; // pulgadas
  double alto; // pulgadas (superiores, paneles)
  int cajoneras; // inferiores / isla
  int tarja; // ancho de tarja en pulgadas (0 = sin tarja)
  int esquineros; // inferiores
  bool panelTrasero; // isla
  int costados; // isla: costados de panel
  int clave; // torre / panel / pieza
  double cant;
  double espesorMensula;
  bool soportes; // repisa: con soportes L a la vista
  String cierre;
  String frente;
  bool interiorColor;
  Acabado? acabado; // null = usa el acabado del proyecto
  // Pieza especial: tipo de gabinete (B, W, T, BP), puertas y entrepaños.
  String tipoGab;
  int puertas;
  int entrepanos;
  double? anchoFrente; // parte que se ve, si a un mueble de esquina lo tapa otro (null = todo el ancho)
  int tubos; // tubos para colgar
  bool sinFondo; // superior sin tablero de atrás (maletero)
  double altoDivision; // maletero dentro de la torre: lo que queda libre arriba de los dos entrepaños (0 = no lleva)
  int puertasDivision;
  // Estándares de inferiores (censo de proyectos). Los valores por defecto de
  // aquí son los anteriores, para que los proyectos guardados no cambien.
  double anchoCajonera; // ancho de cada cajonera
  int cajones; // cajones por cajonera
  bool puertaAlta; // bases BA..PA (puerta alta) en lugar de cajón y puerta
  bool tarjaAntifugas; // SBA en lugar de SB
  String esquineroCodigo; // ER36 (en L) o BC45PA (ciego)
  int parrilla; // base de parrilla BP24 / BP30 (0 = sin parrilla)
  // Islas y barras.
  List<String> esquinas; // esquineros de la barra (códigos del catálogo)
  double largoEsquinas; // pulgadas del largo que ocupan esos esquineros
  double vuelo; // cubierta que sale del gabinete, para los bancos
  bool segundoNivel; // desayunador más alto que la cubierta
  double altoNivel; // pulgadas arriba de la cubierta
  double fondoNivel;
  // Torre de refrigerador: largoPulg = ancho del refri, alto = altura total.
  double altoSuperiorRefri;
  // Vista de planta: esquina del mueble medida desde la punta izquierda del muro principal (null = automático).
  double? plantaX;
  double? plantaY;
  bool plantaGirado;

  Tramo({
    required this.tipo,
    this.nombre = '',
    this.largoPulg = 0,
    this.fondo = 24,
    this.alto = 30,
    this.cajoneras = 0,
    this.tarja = 0,
    this.esquineros = 0,
    this.panelTrasero = true,
    this.costados = 2,
    this.clave = 0,
    this.cant = 1,
    this.espesorMensula = 2,
    this.soportes = false,
    this.cierre = 'Estándar',
    this.frente = 'Estándar',
    this.interiorColor = false,
    this.acabado,
    this.tipoGab = 'B',
    this.puertas = 2,
    this.entrepanos = 1,
    this.anchoFrente,
    this.tubos = 0,
    this.sinFondo = false,
    this.altoDivision = 0,
    this.puertasDivision = 0,
    this.anchoCajonera = 18,
    this.cajones = 3,
    this.puertaAlta = false,
    this.tarjaAntifugas = false,
    this.esquineroCodigo = 'ER36',
    this.parrilla = 0,
    List<String>? esquinas,
    this.largoEsquinas = 0,
    this.vuelo = 12,
    this.segundoNivel = false,
    this.altoNivel = 3,
    this.fondoNivel = 12,
    this.altoSuperiorRefri = 18,
    this.plantaX,
    this.plantaY,
    this.plantaGirado = false,
  }) : esquinas = esquinas ?? [];

  /// Aplica los estándares del censo (para tramos nuevos).
  Tramo estandar() {
    anchoCajonera = 21;
    cajones = 3;
    puertaAlta = true;
    tarjaAntifugas = true;
    return this;
  }

  double get largoPies => largoPulg / 12;

  /// Lo que queda para el refri debajo del gabinete.
  double get huecoRefri => alto - altoSuperiorRefri;
  bool get esMensula => tipo == TipoTramo.repisa && clave == claveMensula;

  Map<String, dynamic> toJson() => {
    'tipo': tipo.name,
    'nombre': nombre,
    'largoPulg': largoPulg,
    'fondo': fondo,
    'alto': alto,
    'cajoneras': cajoneras,
    'tarja': tarja,
    'esquineros': esquineros,
    'panelTrasero': panelTrasero,
    'costados': costados,
    'clave': clave,
    'cant': cant,
    'espesorMensula': espesorMensula,
    'soportes': soportes,
    'cierre': cierre,
    'frente': frente,
    'interiorColor': interiorColor,
    'acabado': acabado?.toJson(),
    'tipoGab': tipoGab,
    'puertas': puertas,
    'entrepanos': entrepanos,
    'anchoFrente': anchoFrente,
    'tubos': tubos,
    'sinFondo': sinFondo,
    'altoDivision': altoDivision,
    'puertasDivision': puertasDivision,
    'anchoCajonera': anchoCajonera,
    'cajones': cajones,
    'puertaAlta': puertaAlta,
    'tarjaAntifugas': tarjaAntifugas,
    'esquineroCodigo': esquineroCodigo,
    'parrilla': parrilla,
    'esquinas': esquinas,
    'largoEsquinas': largoEsquinas,
    'vuelo': vuelo,
    'segundoNivel': segundoNivel,
    'altoNivel': altoNivel,
    'fondoNivel': fondoNivel,
    'altoSuperiorRefri': altoSuperiorRefri,
    'plantaX': plantaX,
    'plantaY': plantaY,
    'plantaGirado': plantaGirado,
  };

  factory Tramo.fromJson(Map<String, dynamic> j) => Tramo(
    tipo: TipoTramo.values.byName(j['tipo']),
    nombre: j['nombre'] ?? '',
    largoPulg: (j['largoPulg'] as num?)?.toDouble() ?? 0,
    fondo: (j['fondo'] as num?)?.toDouble() ?? 24,
    alto: (j['alto'] as num?)?.toDouble() ?? 30,
    cajoneras: (j['cajoneras'] as num?)?.toInt() ?? 0,
    tarja: (j['tarja'] as num?)?.toInt() ?? 0,
    esquineros: (j['esquineros'] as num?)?.toInt() ?? 0,
    panelTrasero: j['panelTrasero'] ?? true,
    costados: (j['costados'] as num?)?.toInt() ?? 2,
    clave: (j['clave'] as num?)?.toInt() ?? 0,
    cant: (j['cant'] as num?)?.toDouble() ?? 1,
    espesorMensula: (j['espesorMensula'] as num?)?.toDouble() ?? 2,
    soportes: j['soportes'] ?? false,
    cierre: j['cierre'] ?? 'Estándar',
    frente: j['frente'] ?? 'Estándar',
    interiorColor: j['interiorColor'] ?? false,
    acabado: j['acabado'] == null ? null : Acabado.fromJson(j['acabado']),
    tipoGab: j['tipoGab'] ?? 'B',
    puertas: (j['puertas'] as num?)?.toInt() ?? 2,
    entrepanos: (j['entrepanos'] as num?)?.toInt() ?? 1,
    anchoFrente: (j['anchoFrente'] as num?)?.toDouble(),
    tubos: (j['tubos'] as num?)?.toInt() ?? 0,
    sinFondo: j['sinFondo'] ?? false,
    altoDivision: (j['altoDivision'] as num?)?.toDouble() ?? 0,
    puertasDivision: (j['puertasDivision'] as num?)?.toInt() ?? 0,
    anchoCajonera: (j['anchoCajonera'] as num?)?.toDouble() ?? 18,
    cajones: (j['cajones'] as num?)?.toInt() ?? 3,
    puertaAlta: j['puertaAlta'] ?? false,
    tarjaAntifugas: j['tarjaAntifugas'] ?? false,
    esquineroCodigo: j['esquineroCodigo'] ?? 'ER36',
    parrilla: (j['parrilla'] as num?)?.toInt() ?? 0,
    esquinas: ((j['esquinas'] ?? []) as List).cast<String>().toList(),
    largoEsquinas: (j['largoEsquinas'] as num?)?.toDouble() ?? 0,
    vuelo: (j['vuelo'] as num?)?.toDouble() ?? 12,
    segundoNivel: j['segundoNivel'] ?? false,
    altoNivel: (j['altoNivel'] as num?)?.toDouble() ?? 3,
    fondoNivel: (j['fondoNivel'] as num?)?.toDouble() ?? 12,
    altoSuperiorRefri: (j['altoSuperiorRefri'] as num?)?.toDouble() ?? 18,
    plantaX: (j['plantaX'] as num?)?.toDouble(),
    plantaY: (j['plantaY'] as num?)?.toDouble(),
    plantaGirado: j['plantaGirado'] ?? false,
  );
}

class Desglose {
  final List<LineaGabinete> gabinetes = [];
  final List<LineaPanel> paneles = [];
  final List<LineaComplemento> complementos = [];
  final List<String> notas = [];

  /// Soportes L de las repisas (piezas).
  double soportesL = 0;

  /// Tubos para colgar de los clósets: pulgadas y bridas (2 por tubo).
  double tuboPulg = 0;
  double bridas = 0;
}

/// Convierte tramos en piezas del catálogo.
class Despiece {
  final Modelo m;
  Despiece(this.m);

  static const double anchoMaximo = 36;

  Iterable<Pieza> get _gabs => m.catalogo.where((p) => p.grupo == 'gabinete');

  /// Bases estándar (BA..) por fondo: 24, 18 o 12.
  Map<double, Pieza> basesPorAncho(double fondo, {bool puertaAlta = false}) {
    final out = <double, Pieza>{};
    for (final p in _gabs) {
      if (!p.codigo.startsWith('BA')) continue;
      if (puertaAlta ? !p.codigo.trim().endsWith('PA') : p.codigo.contains('PA')) continue;
      if (puertaAlta && p.codigo.contains('x')) continue;
      if (p.fondo != fondo || p.alto != 30.5) continue;
      if (fondo == 24 && p.codigo.contains('x')) continue;
      out.putIfAbsent(p.ancho, () => p);
    }
    return out;
  }

  /// Superiores W por alto y fondo (12 o 24).
  Map<double, Pieza> superioresPorAncho(double alto, double fondo) {
    final out = <double, Pieza>{};
    for (final p in _gabs) {
      if (p.tipo != 'W' || !p.codigo.startsWith('W')) continue;
      if (p.alto != alto || p.fondo != fondo) continue;
      out.putIfAbsent(p.ancho, () => p);
    }
    return out;
  }

  List<double> altosSuperiores(double fondo) {
    final s = <double>{};
    for (final p in _gabs) {
      if (p.tipo == 'W' && p.codigo.startsWith('W') && p.fondo == fondo) s.add(p.alto);
    }
    return s.toList()..sort();
  }

  List<Pieza> get torres => _gabs.where((p) => p.tipo == 'BP' || p.tipo == 'BJ').toList();
  List<Pieza> get esquineros => _gabs.where((p) => p.tipo == 'BL' || p.tipo == 'BD' || p.tipo == 'BE').toList();
  List<Pieza> get paneles => m.catalogo.where((p) => p.grupo == 'panel' && p.codigo.isNotEmpty).toList();
  List<Pieza> get piezas => _gabs.toList();

  /// Gabinete de encima del refri: el del catálogo si existe con esa medida; si no, a medida.
  Pieza superiorRefri(double ancho, double alto, double fondo) {
    for (final p in _gabs) {
      if (p.tipo == 'W' && p.codigo.startsWith('W') && p.ancho == ancho && p.alto == alto && p.fondo == fondo) return p;
    }
    return piezaParametrica(
      tipo: 'W',
      ancho: ancho,
      alto: alto,
      fondo: fondo,
      bisagras: 2.0 * bisagrasPorPuerta(alto),
      codigo: 'W${_f(ancho)}x${_f(alto)}·esp',
    );
  }

  Pieza? _porCodigo(String c) {
    for (final p in m.catalogo) {
      if (p.codigo.trim() == c) return p;
    }
    return null;
  }

  /// Reparte [ancho] pulgadas en módulos de los anchos disponibles (máx. 36").
  /// Devuelve los anchos elegidos y el relleno que sobra.
  static (List<double>, double) repartir(double ancho, List<double> disponibles, {double maximo = anchoMaximo}) {
    final disp = disponibles.where((a) => a <= maximo).toList()..sort();
    if (disp.isEmpty || ancho < disp.first) return (<double>[], ancho);
    var n = (ancho / maximo).ceil();
    n = math.max(n, 1);
    List<double> mejor = [];
    double sobra = ancho;
    for (var k = n; k <= n + 2; k++) {
      final base = ancho / k;
      final sel = <double>[];
      double usado = 0;
      for (var i = 0; i < k; i++) {
        final restante = ancho - usado;
        final objetivo = restante / (k - i);
        final cand = disp.where((a) => a <= objetivo + 1e-9).toList();
        final a = cand.isEmpty ? disp.first : cand.last;
        sel.add(a);
        usado += a;
      }
      // Sube módulos de 3 en 3 si cabe para reducir el relleno.
      bool cambio = true;
      while (cambio) {
        cambio = false;
        for (var i = 0; i < sel.length; i++) {
          final mayores = disp.where((a) => a > sel[i]).toList();
          if (mayores.isEmpty) continue;
          final sig = mayores.first;
          if (usado - sel[i] + sig <= ancho + 1e-9) {
            usado += sig - sel[i];
            sel[i] = sig;
            cambio = true;
          }
        }
      }
      final s = ancho - usado;
      if (s < sobra - 1e-9 && usado <= ancho + 1e-9) {
        sobra = s;
        mejor = sel;
      }
      if (base < disp.first) break;
    }
    mejor.sort((a, b) => b.compareTo(a));
    return (mejor, sobra);
  }

  Desglose desglosar(List<Tramo> tramos, Acabado acabadoProyecto) {
    final d = Desglose();
    for (final t in tramos) {
      final ac = t.acabado ?? acabadoProyecto;
      final origen = t.nombre.isEmpty ? t.tipo.titulo : t.nombre;
      // Si el fondo no existe en el catálogo, la pieza se recalcula con las
      // fórmulas del Excel (misma pieza, otro fondo).
      Pieza ajustar(Pieza p, double fondo) {
        if ((p.fondo - fondo).abs() < 0.01) return p;
        return variante(p, fondo: fondo) ?? p;
      }

      void gab(Pieza p, double cant, {Pieza? calc, String? frente}) => d.gabinetes.add(
        LineaGabinete(
          clave: p.clave,
          pieza: calc ?? (identical(p, m.porClave[p.clave]) ? null : p),
          cant: cant,
          cierre: t.cierre,
          frente: frente ?? t.frente,
          interiorColor: t.interiorColor,
          acabado: ac,
          origen: origen,
        ),
      );
      switch (t.tipo) {
        case TipoTramo.inferior:
        case TipoTramo.isla:
          final fondo = t.fondo;
          final catalogoTieneFondo = basesPorAncho(fondo).isNotEmpty;
          var resto = t.largoPulg;
          if (t.tipo == TipoTramo.inferior && t.esquineros > 0) {
            // Esquinero de 36" × 36" (Easy Reach): ocupa 36" de este muro y 36" del otro.
            final esq = _porCodigo(t.esquineroCodigo) ?? _porCodigo('ER36') ?? esquineros.first;
            final nominal = double.tryParse(RegExp(r'\d+').firstMatch(esq.codigo)?.group(0) ?? '') ?? esq.ancho;
            gab(ajustar(esq, catalogoTieneFondo ? esq.fondo : fondo), t.esquineros.toDouble());
            resto -= nominal * t.esquineros;
          }
          for (final c in t.esquinas) {
            final esq = _porCodigo(c);
            if (esq != null) gab(esq, 1);
          }
          resto -= t.largoEsquinas;
          if (t.tarja > 0) {
            final sb = _porCodigo('${t.tarjaAntifugas ? 'SBA' : 'SB'}${t.tarja}') ?? _porCodigo('SB${t.tarja}');
            if (sb != null) {
              gab(ajustar(sb, catalogoTieneFondo ? sb.fondo : fondo), 1);
              resto -= sb.ancho;
            } else {
              d.notas.add('$origen: no hay tarja de ${t.tarja}" en el catálogo.');
            }
          }
          if (t.cajoneras > 0) {
            final dr = _porCodigo('DR${_f(t.anchoCajonera)}C${t.cajones}') ?? _porCodigo('DR18C3');
            if (dr != null) {
              gab(ajustar(dr, catalogoTieneFondo ? dr.fondo : fondo), t.cajoneras.toDouble());
              resto -= dr.ancho * t.cajoneras;
            }
          }
          if (t.parrilla > 0) {
            final bp = _porCodigo('BP${t.parrilla}');
            if (bp != null) {
              gab(ajustar(bp, catalogoTieneFondo ? bp.fondo : fondo), 1);
              resto -= bp.ancho;
            }
          }
          // En el catálogo, las bases de barra (12″) ya son de puerta alta.
          final alta = t.puertaAlta && !(t.tipo == TipoTramo.isla && fondo == 12);
          final bases = catalogoTieneFondo && basesPorAncho(fondo, puertaAlta: alta).isNotEmpty
              ? basesPorAncho(fondo, puertaAlta: alta)
              : basesPorAncho(24, puertaAlta: t.puertaAlta);
          if (!catalogoTieneFondo) d.notas.add('$origen: fondo de ${_f(fondo)}" fuera de catálogo, calculado con las fórmulas del Excel.');
          if (resto > 0) {
            final (anchos, sobra) = repartir(resto, bases.keys.toList());
            final cuenta = <double, int>{};
            for (final a in anchos) {
              cuenta[a] = (cuenta[a] ?? 0) + 1;
            }
            cuenta.forEach((a, n) => gab(ajustar(bases[a]!, fondo), n.toDouble()));
            if (sobra > 0.01) d.notas.add('$origen: quedan ${_f(sobra)}" de relleno sin costo.');
          } else if (resto < -0.01) {
            d.notas.add('$origen: tarja, cajoneras y esquineros miden más que el tramo.');
          }
          if (t.tipo == TipoTramo.isla) {
            final pa = _porCodigo('PA1C');
            if (pa != null) {
              if (t.panelTrasero && t.largoPulg > 0) {
                // Con desayunador, la vista de atrás sube hasta el segundo nivel.
                d.paneles.add(LineaPanel(clave: pa.clave, ancho: t.largoPulg, alto: 30.5 + (t.segundoNivel ? t.altoNivel : 0), acabado: ac, origen: origen));
              }
              if (t.segundoNivel && t.altoNivel > 0 && t.largoPulg > 0) {
                d.paneles.add(LineaPanel(clave: pa.clave, ancho: t.largoPulg, alto: t.altoNivel, acabado: ac, origen: origen));
              }
              if (t.costados > 0) {
                d.paneles.add(LineaPanel(clave: pa.clave, cant: t.costados.toDouble(), ancho: fondo, alto: 30.5, acabado: ac, origen: origen));
              }
            }
          }
        case TipoTramo.superior:
          var mods = superioresPorAncho(t.alto, t.fondo);
          if (mods.isEmpty && superioresPorAncho(t.alto, 12).isNotEmpty) {
            mods = {for (final e in superioresPorAncho(t.alto, 12).entries) e.key: ajustar(e.value, t.fondo)};
            d.notas.add('$origen: fondo de ${_f(t.fondo)}" fuera de catálogo, calculado con las fórmulas del Excel.');
          }
          if (mods.isEmpty) {
            d.notas.add('$origen: no hay superiores de ${_f(t.alto)}" de alto y ${_f(t.fondo)}" de fondo.');
            break;
          }
          final (anchos, sobra) = repartir(t.largoPulg, mods.keys.toList());
          final cuenta = <double, int>{};
          for (final a in anchos) {
            cuenta[a] = (cuenta[a] ?? 0) + 1;
          }
          cuenta.forEach((a, n) => gab(mods[a]!, n.toDouble()));
          if (sobra > 0.01) d.notas.add('$origen: quedan ${_f(sobra)}" de relleno sin costo.');
        case TipoTramo.torre:
        case TipoTramo.pieza:
          final p = m.porClave[t.clave];
          if (p == null) break;
          if (t.frente == 'Ninguna') {
            // Abierta: sin puertas ni bisagras, y con las horas de una pieza abierta.
            gab(p, t.cant, calc: variante(p, sinPuertas: true));
          } else {
            gab(p, t.cant);
          }
        case TipoTramo.especial:
          final esp = especialDe(t, ac);
          d.tuboPulg += t.tubos * t.largoPulg * t.cant;
          d.bridas += t.tubos * 2 * t.cant;
          gab(esp, t.cant, calc: esp, frente: (t.puertas == 0 && t.cajoneras == 0 && t.puertasDivision == 0) ? 'Ninguna' : t.frente);
        case TipoTramo.complemento:
          if (t.clave > 0 && t.largoPulg > 0 && t.alto > 0) {
            d.complementos.add(LineaComplemento(clave: t.clave, cant: t.cant, ancho: t.largoPulg, alto: t.alto, acabado: ac, origen: origen));
          }
        case TipoTramo.repisa:
          // Largo × fondo; la ménsula además cobra el grosor (dos caras, dos lados y el frente).
          if (m.porClave[t.clave] == null || t.largoPulg <= 0 || t.fondo <= 0 || t.cant <= 0) break;
          d.paneles.add(
            LineaPanel(
              clave: t.clave,
              cant: t.cant,
              ancho: t.largoPulg,
              alto: t.fondo,
              espesorMensula: t.esMensula ? t.espesorMensula : 0,
              acabado: ac,
              origen: origen,
            ),
          );
          if (t.soportes && !t.esMensula) d.soportesL += soportesPorRepisa(m, t.largoPulg) * t.cant;
          if (t.largoPulg > 96) d.notas.add('$origen: mide más de 96" (una hoja); conviene partirla en dos.');
        case TipoTramo.refri:
          // Costados de piso a techo (dos caras) y un gabinete encima del refri.
          if (t.largoPulg <= 0) break;
          if (t.altoSuperiorRefri > 0) {
            final w = superiorRefri(t.largoPulg, t.altoSuperiorRefri, t.fondo);
            gab(w, t.cant);
          }
          if (t.costados > 0) {
            d.paneles.add(LineaPanel(clave: claveRepisa, cant: t.costados * t.cant, ancho: t.fondo + 1, alto: t.alto, acabado: ac, origen: origen));
          }
          if (t.alto > 96) d.notas.add('$origen: los costados miden más de 96" (una hoja).');
        case TipoTramo.panel:
          final p = m.porClave[t.clave];
          if (p != null) {
            d.paneles.add(
              LineaPanel(clave: p.clave, cant: t.cant, ancho: t.largoPulg, alto: t.alto, espesorMensula: t.espesorMensula, acabado: ac, origen: origen),
            );
          }
      }
    }
    return d;
  }
}

/// Soportes L por repisa: 2 hasta 30″ de largo y 3 si es más larga (regla del precotizador anterior).
int soportesPorRepisa(Modelo m, double largo) => largo > m.extra('repisa.anchoTresSoportes', 30) ? 3 : 2;

/// Los dos entrepaños juntos que separan el maletero dentro de una torre.
const double gruesoDivision = 1.5;

/// Pieza especial a partir de lo que se captura: puertas, cajones y entrepaños.
Pieza especialDe(Tramo t, Acabado ac) {
  final arriba = t.altoDivision;
  final abajo = arriba > 0 ? t.alto - arriba - gruesoDivision : t.alto;
  final bis = (t.puertas * bisagrasPorPuerta(abajo) + t.puertasDivision * bisagrasPorPuerta(arriba)).toDouble();
  final lento = t.cierre == 'Lento';
  final push = ac.jaladera == 'Ninguna' ? (t.puertas + t.cajoneras + t.puertasDivision).toDouble() : 0.0;
  final p = piezaParametrica(
    tipo: t.tipoGab,
    ancho: t.largoPulg,
    alto: t.alto,
    fondo: t.fondo,
    entrepanos: t.entrepanos + (arriba > 0 ? 2.0 : 0.0),
    bisagras: bis,
    rieles: lento ? t.cajoneras.toDouble() : 0,
    rielesSimples: lento ? 0 : t.cajoneras.toDouble(),
    push: push,
    trasero: !t.sinFondo,
    descripcion: t.nombre.isEmpty ? '' : t.nombre,
  );
  // Mueble de esquina: el frente de color solo se cobra en lo que se ve, como
  // las bases ciegas del Excel (BC45 se cobra con frente de 21″).
  final vista = t.anchoFrente;
  final tapado = vista != null && vista < t.largoPulg && t.largoPulg > 0;
  if (!tapado && arriba <= 0) return p;
  final j = p.toJson();
  if (arriba > 0) {
    // El frente se parte a la mitad de la división; solo se cobra la parte que lleva puertas o cajones.
    final conAbajo = t.puertas + t.cajoneras > 0, conArriba = t.puertasDivision > 0;
    final frente = (conAbajo ? abajo + gruesoDivision / 2 : 0.0) + (conArriba ? arriba + gruesoDivision / 2 : 0.0);
    j['hColor'] = t.largoPulg * frente / 144 / 48;
    j['ccColor'] = p.n('ccColor') + (2 * (frente - t.alto) + (conAbajo && conArriba ? 2 * t.largoPulg : 0)) / 12;
  }
  if (tapado) j['hColor'] = (j['hColor'] as num) * vista / t.largoPulg;
  return Pieza(j);
}

String _f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
