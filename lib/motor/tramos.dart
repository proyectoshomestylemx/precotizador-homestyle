// Captura rápida por pies lineales.
//
// Cada tramo (inferior, superior, isla, torre, panel, pieza) se convierte
// automáticamente en piezas reales del catálogo del Excel. Luego el motor
// calcula el costo exacto de esas piezas, igual que la hoja COT.

import 'dart:math' as math;

import '../modelo/modelo.dart';
import 'calculo.dart';

enum TipoTramo { inferior, superior, isla, torre, panel, pieza }

extension TipoTramoTexto on TipoTramo {
  String get titulo => switch (this) {
        TipoTramo.inferior => 'Muebles inferiores',
        TipoTramo.superior => 'Muebles superiores',
        TipoTramo.isla => 'Isla o barra',
        TipoTramo.torre => 'Torre / alacena',
        TipoTramo.panel => 'Panel, costado o ménsula',
        TipoTramo.pieza => 'Pieza del catálogo',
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
  String cierre;
  String frente;
  bool interiorColor;
  Acabado? acabado; // null = usa el acabado del proyecto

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
    this.cierre = 'Estándar',
    this.frente = 'Estándar',
    this.interiorColor = false,
    this.acabado,
  });

  double get largoPies => largoPulg / 12;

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
        'cierre': cierre,
        'frente': frente,
        'interiorColor': interiorColor,
        'acabado': acabado?.toJson(),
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
        cierre: j['cierre'] ?? 'Estándar',
        frente: j['frente'] ?? 'Estándar',
        interiorColor: j['interiorColor'] ?? false,
        acabado: j['acabado'] == null ? null : Acabado.fromJson(j['acabado']),
      );
}

class Desglose {
  final List<LineaGabinete> gabinetes = [];
  final List<LineaPanel> paneles = [];
  final List<String> notas = [];
}

/// Convierte tramos en piezas del catálogo.
class Despiece {
  final Modelo m;
  Despiece(this.m);

  static const double anchoMaximo = 36;

  Iterable<Pieza> get _gabs => m.catalogo.where((p) => p.grupo == 'gabinete');

  /// Bases estándar (BA..) por fondo: 24, 18 o 12.
  Map<double, Pieza> basesPorAncho(double fondo) {
    final out = <double, Pieza>{};
    for (final p in _gabs) {
      if (!p.codigo.startsWith('BA') || p.codigo.contains('PA')) continue;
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
      void gab(Pieza p, double cant) => d.gabinetes.add(LineaGabinete(
            clave: p.clave,
            cant: cant,
            cierre: t.cierre,
            frente: t.frente,
            interiorColor: t.interiorColor,
            acabado: ac,
            origen: origen,
          ));
      switch (t.tipo) {
        case TipoTramo.inferior:
        case TipoTramo.isla:
          final fondo = t.tipo == TipoTramo.isla ? 24.0 : t.fondo;
          var resto = t.largoPulg;
          if (t.tipo == TipoTramo.inferior && t.esquineros > 0) {
            // Esquinero de 36" × 36" (Easy Reach): ocupa 36" de este muro y 36" del otro.
            final esq = _porCodigo('ER36') ?? _porCodigo('BC45') ?? esquineros.first;
            final nominal = double.tryParse(RegExp(r'\d+').firstMatch(esq.codigo)?.group(0) ?? '') ?? esq.ancho;
            gab(esq, t.esquineros.toDouble());
            resto -= nominal * t.esquineros;
          }
          if (t.tarja > 0) {
            final sb = _porCodigo('SB${t.tarja}');
            if (sb != null) {
              gab(sb, 1);
              resto -= sb.ancho;
            } else {
              d.notas.add('$origen: no hay tarja de ${t.tarja}" en el catálogo.');
            }
          }
          if (t.cajoneras > 0) {
            final dr = _porCodigo('DR18C3');
            if (dr != null) {
              gab(dr, t.cajoneras.toDouble());
              resto -= dr.ancho * t.cajoneras;
            }
          }
          final bases = basesPorAncho(fondo);
          if (resto > 0) {
            final (anchos, sobra) = repartir(resto, bases.keys.toList());
            final cuenta = <double, int>{};
            for (final a in anchos) {
              cuenta[a] = (cuenta[a] ?? 0) + 1;
            }
            cuenta.forEach((a, n) => gab(bases[a]!, n.toDouble()));
            if (sobra > 0.01) d.notas.add('$origen: quedan ${_f(sobra)}" de relleno sin costo.');
          } else if (resto < -0.01) {
            d.notas.add('$origen: tarja, cajoneras y esquineros miden más que el tramo.');
          }
          if (t.tipo == TipoTramo.isla) {
            final pa = _porCodigo('PA1C');
            if (pa != null) {
              if (t.panelTrasero && t.largoPulg > 0) {
                d.paneles.add(LineaPanel(clave: pa.clave, ancho: t.largoPulg, alto: 30.5, acabado: ac, origen: origen));
              }
              if (t.costados > 0) {
                d.paneles.add(LineaPanel(
                    clave: pa.clave, cant: t.costados.toDouble(), ancho: fondo, alto: 30.5, acabado: ac, origen: origen));
              }
            }
          }
        case TipoTramo.superior:
          final mods = superioresPorAncho(t.alto, t.fondo);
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
          if (p != null) gab(p, t.cant);
        case TipoTramo.panel:
          final p = m.porClave[t.clave];
          if (p != null) {
            d.paneles.add(LineaPanel(
                clave: p.clave,
                cant: t.cant,
                ancho: t.largoPulg,
                alto: t.alto,
                espesorMensula: t.espesorMensula,
                acabado: ac,
                origen: origen));
          }
      }
    }
    return d;
  }
}

String _f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
