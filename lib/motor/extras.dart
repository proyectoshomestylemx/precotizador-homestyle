// Partidas que el Cotizador 6.68 no calcula: cubierta, backsplash, lambrín,
// iluminación, zoclo, ménsulas y repisas. Reglas y tarifas tomadas del
// precotizador anterior (Modelo 1.2.5); las tarifas viven en modelo.json → extras.

import '../modelo/modelo.dart';

class TramoCubierta {
  String nombre;
  double largo; // ft
  double fondo; // ft
  double nariz; // ft
  double cascada; // ft (altura)
  TramoCubierta({this.nombre = '', this.largo = 0, this.fondo = 2.125, this.nariz = 0, this.cascada = 0});
  Map<String, dynamic> toJson() => {'nombre': nombre, 'largo': largo, 'fondo': fondo, 'nariz': nariz, 'cascada': cascada};
  factory TramoCubierta.fromJson(Map<String, dynamic> j) => TramoCubierta(
    nombre: j['nombre'] ?? '',
    largo: (j['largo'] as num?)?.toDouble() ?? 0,
    fondo: (j['fondo'] as num?)?.toDouble() ?? 2.125,
    nariz: (j['nariz'] as num?)?.toDouble() ?? 0,
    cascada: (j['cascada'] as num?)?.toDouble() ?? 0,
  );
}

/// modo: automatico (costo calculado), proveedorCosto (importe = costo), proveedorVenta (importe = precio final).
class Cubierta {
  String tipo; // id en extras.cubiertas, o 'ninguna'
  String modo;
  List<TramoCubierta> tramos;
  double manoObra;
  double otros;
  double importeProveedor;
  String monedaProveedor; // MXN | USD
  double? tipoCambio;

  /// Margen extra sobre el costo calculado (0.30 = 30 %). null = el estándar del modelo.
  double? margen;

  /// Largo tomado de los muros y la isla (modo rápido).
  bool automatica;
  Cubierta({
    this.tipo = 'ninguna',
    this.modo = 'automatico',
    List<TramoCubierta>? tramos,
    this.manoObra = 0,
    this.otros = 0,
    this.importeProveedor = 0,
    this.monedaProveedor = 'MXN',
    this.tipoCambio,
    this.margen,
    this.automatica = false,
  }) : tramos = tramos ?? [];

  /// Superficie sólida, cuarzo y granito llevan margen extra; formaica y Kober no.
  static bool llevaMargen(String tipo) => tipo.startsWith('solida') || tipo.startsWith('cuarzo') || tipo.startsWith('granito');
  static double margenEstandar(Modelo m) => m.extra('margenCubierta', 0.30);

  /// El importe del proveedor es el precio real: no lleva margen extra.
  bool get usaProveedor => modo != 'automatico' && importeProveedor > 0;
  double margenAplicado(Modelo m) => llevaMargen(tipo) && !usaProveedor ? margen ?? margenEstandar(m) : 0;

  Map<String, dynamic> toJson() => {
    'tipo': tipo,
    'modo': modo,
    'tramos': tramos.map((t) => t.toJson()).toList(),
    'manoObra': manoObra,
    'otros': otros,
    'importeProveedor': importeProveedor,
    'monedaProveedor': monedaProveedor,
    'tipoCambio': tipoCambio,
    'margen': margen,
    'automatica': automatica,
  };
  factory Cubierta.fromJson(Map<String, dynamic>? j) => j == null
      ? Cubierta()
      : Cubierta(
          tipo: j['tipo'] ?? 'ninguna',
          modo: j['modo'] ?? 'automatico',
          tramos: ((j['tramos'] ?? []) as List).map((e) => TramoCubierta.fromJson(e)).toList(),
          manoObra: (j['manoObra'] as num?)?.toDouble() ?? 0,
          otros: (j['otros'] as num?)?.toDouble() ?? 0,
          importeProveedor: (j['importeProveedor'] as num?)?.toDouble() ?? 0,
          monedaProveedor: j['monedaProveedor'] ?? 'MXN',
          tipoCambio: (j['tipoCambio'] as num?)?.toDouble(),
          // Lo guardado antes de que existiera el margen conserva su precio.
          margen: j.containsKey('margen') ? (j['margen'] as num?)?.toDouble() : (llevaMargen(j['tipo'] ?? '') ? 0 : null),
          automatica: j['automatica'] ?? false,
        );
}

class Complemento {
  String tipo; // mensula | repisa
  double ancho; // pulgadas
  double fondo; // pulgadas
  double cant;
  Complemento({this.tipo = 'repisa', this.ancho = 30, this.fondo = 10, this.cant = 1});
  Map<String, dynamic> toJson() => {'tipo': tipo, 'ancho': ancho, 'fondo': fondo, 'cant': cant};
  factory Complemento.fromJson(Map<String, dynamic> j) => Complemento(
    tipo: j['tipo'] ?? 'repisa',
    ancho: (j['ancho'] as num?)?.toDouble() ?? 30,
    fondo: (j['fondo'] as num?)?.toDouble() ?? 10,
    cant: (j['cant'] as num?)?.toDouble() ?? 1,
  );
}

/// Extra cobrado a precio de lista (PVC, acero, lambrín, iluminación...).
class ExtraLista {
  String id; // id en extras.lista, o 'otro'
  String nombre; // solo para 'otro'
  double cant;
  double? precio; // null = precio de lista del modelo
  ExtraLista({required this.id, this.nombre = '', this.cant = 1, this.precio});
  Map<String, dynamic> toJson() => {'id': id, 'nombre': nombre, 'cant': cant, 'precio': precio};
  factory ExtraLista.fromJson(Map<String, dynamic> j) =>
      ExtraLista(id: j['id'] ?? 'otro', nombre: j['nombre'] ?? '', cant: (j['cant'] as num?)?.toDouble() ?? 1, precio: (j['precio'] as num?)?.toDouble());
}

class Extras {
  /// Extras a precio de lista: no pasan por el margen.
  List<ExtraLista> lista;

  /// Barrotes de 2×4×10 (solo en proyectos que los necesitan). Costo × margen.
  double barrotes;
  String backsplash; // id o 'ninguno'
  double backsplashPie2;
  double lambrinPie2;
  double iluminacionM;
  String zoclo; // id
  List<Complemento> complementos;
  Extras({
    this.backsplash = 'ninguno',
    this.backsplashPie2 = 0,
    this.lambrinPie2 = 0,
    this.iluminacionM = 0,
    this.zoclo = 'ninguno',
    List<Complemento>? complementos,
    List<ExtraLista>? lista,
    this.barrotes = 0,
  }) : complementos = complementos ?? [],
       lista = lista ?? [];
  Map<String, dynamic> toJson() => {
    'backsplash': backsplash,
    'backsplashPie2': backsplashPie2,
    'lambrinPie2': lambrinPie2,
    'iluminacionM': iluminacionM,
    'zoclo': zoclo,
    'complementos': complementos.map((c) => c.toJson()).toList(),
    'lista': lista.map((x) => x.toJson()).toList(),
    'barrotes': barrotes,
  };
  factory Extras.fromJson(Map<String, dynamic>? j) => j == null
      ? Extras()
      : Extras(
          backsplash: j['backsplash'] ?? 'ninguno',
          backsplashPie2: (j['backsplashPie2'] as num?)?.toDouble() ?? 0,
          lambrinPie2: (j['lambrinPie2'] as num?)?.toDouble() ?? 0,
          iluminacionM: (j['iluminacionM'] as num?)?.toDouble() ?? 0,
          zoclo: j['zoclo'] ?? 'ninguno',
          complementos: ((j['complementos'] ?? []) as List).map((e) => Complemento.fromJson(e)).toList(),
          lista: ((j['lista'] ?? []) as List).map((e) => ExtraLista.fromJson(e)).toList(),
          barrotes: (j['barrotes'] as num?)?.toDouble() ?? 0,
        );
}

class PartidaExtra {
  final String clave;
  final String concepto;
  final double cantidad;
  final String unidad;
  final double tarifa;
  final double importe;
  final String formula;

  /// true = precio de lista (precio final, no pasa por el margen).
  final bool lista;
  final bool provisional;
  PartidaExtra(this.clave, this.concepto, this.cantidad, this.unidad, this.tarifa, this.importe, this.formula, {this.lista = false, this.provisional = false});
}

class ResultadoExtras {
  final List<PartidaExtra> partidas; // costo, entran a la cadena comercial
  final List<PartidaExtra> cubierta; // desglose de cubierta
  final double costoCubierta; // costo de cubierta sujeto a cadena comercial
  final double ventaDirectaCubierta; // precio final de la cubierta (lista o proveedor)
  final List<PartidaExtra> lista; // extras a precio de lista
  final List<String> notas;
  ResultadoExtras(this.partidas, this.cubierta, this.costoCubierta, this.ventaDirectaCubierta, this.notas, [this.lista = const []]);
  double get costoExtras => partidas.fold(0.0, (a, p) => a + p.importe);
  double get costoTotal => costoExtras + costoCubierta;
  double get ventaExtrasLista => lista.fold(0.0, (a, p) => a + p.importe);
  double get margenCubierta => cubierta.where((x) => x.clave == 'cubiertaMargen').fold(0.0, (a, p) => a + p.importe);
  bool get cubiertaEsLista => cubierta.any((x) => x.lista);
}

class MotorExtras {
  final Modelo m;
  MotorExtras(this.m);

  Map<String, dynamic>? _buscar(String lista, String id) {
    for (final x in m.extraLista(lista)) {
      if (x['id'] == id) return x;
    }
    return null;
  }

  double _n(Map<String, dynamic>? x, String k) => (x?[k] as num?)?.toDouble() ?? 0;

  /// [piesInferiores]: pies de inferiores + isla (para el zoclo).
  /// [precioHoja] y [pie2Hoja]: hoja del color del proyecto (ménsulas y repisas).
  /// [soportesL]: soportes de las repisas capturadas en muros o sueltas.
  /// [tuboPulg] y [bridas]: tubos para colgar de los clósets.
  ResultadoExtras calcular(
    Extras e,
    Cubierta c, {
    required double piesInferiores,
    required double precioHoja,
    required double pie2Hoja,
    double soportesL = 0,
    double tuboPulg = 0,
    double bridas = 0,
  }) {
    final partidas = <PartidaExtra>[];
    final notas = <String>[];

    final bs = _buscar('backsplash', e.backsplash);
    if (bs != null && e.backsplashPie2 > 0) {
      final t = _n(bs, 'tarifa');
      partidas.add(
        PartidaExtra(
          'backsplash',
          'Backsplash · ${bs['nombre']}',
          e.backsplashPie2,
          'ft²',
          t,
          e.backsplashPie2 * t,
          '${_f(e.backsplashPie2)} ft² × \$${_f(t)}',
        ),
      );
    }
    if (e.lambrinPie2 > 0) {
      final t = m.extra('lambrin.tarifa');
      partidas.add(PartidaExtra('lambrin', 'Lambrín', e.lambrinPie2, 'ft²', t, e.lambrinPie2 * t, '${_f(e.lambrinPie2)} ft² × \$${_f(t)}'));
    }
    if (e.iluminacionM > 0) {
      final pm = m.extra('iluminacion.porMetro');
      final fijo = m.extra('iluminacion.perfil') + m.extra('iluminacion.control');
      partidas.add(
        PartidaExtra(
          'iluminacion',
          'Iluminación LED',
          e.iluminacionM,
          'm',
          pm,
          e.iluminacionM * pm + fijo,
          '${_f(e.iluminacionM)} m × \$${_f(pm)} + \$${_f(fijo)} perfil y control',
        ),
      );
    }
    final zo = _buscar('zoclo', e.zoclo);
    if (zo != null && _n(zo, 'tarifa') > 0 && piesInferiores > 0) {
      final f = m.extra('factorZoclo', 1);
      final q = piesInferiores * f;
      final t = _n(zo, 'tarifa');
      partidas.add(PartidaExtra('zoclo', 'Zoclo · ${zo['nombre']}', q, 'ft', t, q * t, '${_f(piesInferiores)} ft × ${_f(f)} × \$${_f(t)}'));
    }
    for (final (i, x) in e.complementos.indexed) {
      if (x.ancho <= 0 || x.fondo <= 0 || x.cant <= 0) continue;
      final esMensula = x.tipo == 'mensula';
      final cfg = esMensula ? 'mensula' : 'repisa';
      final area = (x.ancho / 12) * (x.fondo / 12) * x.cant;
      final hojaFt = pie2Hoja > 0 ? pie2Hoja : m.extra('$cfg.pie2Hoja', 32);
      final material = area / hojaFt * precioHoja * m.extra('$cfg.factorMaterial', 1);
      double herraje;
      String hTxt;
      if (esMensula) {
        herraje = x.cant * m.extra('mensula.herraje');
        hTxt = '${_f(x.cant)} × \$${_f(m.extra('mensula.herraje'))} herraje';
      } else {
        final soportes = (x.ancho > m.extra('repisa.anchoTresSoportes', 30) ? 3 : 2) * x.cant;
        herraje = soportes * m.extra('repisa.soporteL');
        hTxt = '${_f(soportes)} soportes L × \$${_f(m.extra('repisa.soporteL'))}';
      }
      partidas.add(
        PartidaExtra(
          'complemento$i',
          '${esMensula ? 'Ménsula' : 'Repisa'} ${_f(x.ancho)}″ × ${_f(x.fondo)}″',
          x.cant,
          'pz',
          0,
          material + herraje,
          '${_f(area)} ft² ÷ ${_f(hojaFt)} × \$${_f(precioHoja)} × ${_f(m.extra('$cfg.factorMaterial', 1))} + $hTxt',
        ),
      );
    }
    if (soportesL > 0) {
      final t = m.extra('repisa.soporteL');
      partidas.add(PartidaExtra('soportesL', 'Soportes L de repisas', soportesL, 'pz', t, soportesL * t, '${_f(soportesL)} pz × \$${_f(t)}'));
    }
    if (tuboPulg > 0) {
      final t = m.extra('closet.tuboPorPie');
      final b = m.extra('closet.brida');
      final pies = tuboPulg / 12;
      partidas.add(
        PartidaExtra(
          'tuboCloset',
          'Tubos para colgar',
          pies,
          'ft',
          t,
          pies * t + bridas * b,
          '${_f(pies)} ft × \$${_f(t)} + ${_f(bridas)} bridas × \$${_f(b)}',
        ),
      );
    }
    if (e.barrotes > 0) {
      final t = m.precio('Barrote de 2x4x10');
      partidas.add(PartidaExtra('barrote', 'Barrote 2×4×10', e.barrotes, 'pz', t, e.barrotes * t, '${_f(e.barrotes)} pz × \$${_f(t)}'));
    }
    final baseMerma = partidas.fold(0.0, (a, p) => a + p.importe);
    final mermaF = m.extra('mermaExtras', 0.03);
    if (baseMerma > 0 && mermaF > 0) {
      partidas.add(PartidaExtra('mermaExtras', 'Merma de extras', baseMerma, 'MXN', mermaF, baseMerma * mermaF, '${_f(mermaF * 100)} % de extras'));
    }

    // ---- Extras a precio de lista
    final lista = <PartidaExtra>[];
    for (final (i, x) in e.lista.indexed) {
      if (x.cant <= 0) continue;
      final spec = _buscar('lista', x.id);
      final precio = x.precio ?? _n(spec, 'precio');
      final nombre = spec?['nombre'] as String? ?? (x.nombre.isEmpty ? 'Otro' : x.nombre);
      final unidad = spec?['unidad'] as String? ?? 'pz';
      lista.add(
        PartidaExtra(
          'lista$i',
          nombre,
          x.cant,
          unidad,
          precio,
          x.cant * precio,
          '${_f(x.cant)} $unidad × \$${_f(precio)}',
          lista: true,
          provisional: x.precio == null && spec?['provisional'] == true,
        ),
      );
      if (x.precio == null && spec?['provisional'] == true && spec?['nota'] != null) notas.add('$nombre: ${spec!['nota']}');
    }

    // ---- Cubierta
    final cub = <PartidaExtra>[];
    double costoCub = 0, ventaDirecta = 0;
    final spec = _buscar('cubiertas', c.tipo);
    final tc = c.tipoCambio ?? m.extra('tipoCambio', 22);
    if (spec != null) {
      if (c.usaProveedor) {
        final mxn = c.importeProveedor * (c.monedaProveedor == 'USD' ? tc : 1);
        cub.add(
          PartidaExtra(
            'cubiertaProveedor',
            '${spec['nombre']} · importe de proveedor',
            1,
            'servicio',
            mxn,
            mxn,
            c.monedaProveedor == 'USD' ? '${_f(c.importeProveedor)} USD × \$${_f(tc)}' : '\$${_f(c.importeProveedor)} MXN',
            lista: c.modo == 'proveedorVenta',
          ),
        );
        if (c.modo == 'proveedorVenta') {
          ventaDirecta = mxn;
        } else {
          costoCub = mxn;
        }
      } else {
        double area = 0, cascada = 0, largo = 0, nariz = 0;
        int hojas = 0;
        for (final t in c.tramos) {
          if (t.largo <= 0 || t.fondo <= 0) continue;
          area += t.largo * t.fondo;
          cascada += t.fondo * t.cascada;
          largo += t.largo;
          nariz += t.nariz;
          hojas += (t.largo / _n(spec, 'largoHoja').clamp(1, 1e9)).ceil() * (t.fondo / _n(spec, 'fondoHoja').clamp(1, 1e9)).ceil();
        }
        final fab = area + cascada;
        final modo = spec['modo'];
        final prov = spec['provisional'] == true;
        if (modo == 'listaFtl' || modo == 'listaArea') {
          // Precio de lista, como la cotización de cubierta: no pasa por el margen.
          final fx = spec['moneda'] == 'USD' ? tc : 1.0;
          final usd = spec['moneda'] == 'USD';
          final t = _n(spec, 'precio') * fx;
          String cad(double v) => usd ? '${_f(v)} USD × \$${_f(tc)}' : '\$${_f(v)}';
          if (modo == 'listaFtl') {
            cub.add(
              PartidaExtra(
                'cubiertaMaterial',
                '${spec['nombre']}',
                largo,
                'ftl',
                t,
                largo * t,
                '${_f(largo)} ftl × ${cad(_n(spec, 'precio'))}',
                lista: true,
                provisional: prov,
              ),
            );
          } else {
            cub.add(
              PartidaExtra(
                'cubiertaMaterial',
                '${spec['nombre']}',
                fab,
                'ft²',
                t,
                fab * t,
                '${_f(fab)} ft² × ${cad(_n(spec, 'precio'))}',
                lista: true,
                provisional: prov,
              ),
            );
            final tcama = _n(spec, 'cama') * fx;
            if (tcama > 0 && area > 0) {
              cub.add(
                PartidaExtra('cubiertaCama', 'Cama de triplay', area, 'ft²', tcama, area * tcama, '${_f(area)} ft² × ${cad(_n(spec, 'cama'))}', lista: true),
              );
            }
            final tz = _n(spec, 'zocloHigienico') * fx;
            if (tz > 0 && largo > 0) {
              cub.add(
                PartidaExtra(
                  'cubiertaZoclo',
                  'Zoclo higiénico',
                  largo,
                  'ft',
                  tz,
                  largo * tz,
                  '${_f(largo)} ft × ${cad(_n(spec, 'zocloHigienico'))}',
                  lista: true,
                ),
              );
            }
          }
          for (final (i, fj) in ((spec['fijos'] ?? []) as List).indexed) {
            final v = ((fj['precio'] as num?)?.toDouble() ?? 0) * fx;
            cub.add(PartidaExtra('cubiertaFijo$i', '${fj['nombre']}', 1, 'pz', v, v, '\$${_f(v)}', lista: true, provisional: prov));
          }
          if (c.manoObra > 0) {
            cub.add(PartidaExtra('cubiertaManoObra', 'Mano de obra de cubierta', 1, 'partida', c.manoObra, c.manoObra, 'capturado', lista: true));
          }
          if (c.otros > 0) cub.add(PartidaExtra('cubiertaOtros', 'Otros cargos de cubierta', 1, 'partida', c.otros, c.otros, 'capturado', lista: true));
          _agregarMargen(cub, c, lista: true);
          ventaDirecta = cub.fold(0.0, (a, p) => a + p.importe);
          if (spec['nota'] != null && ventaDirecta > 0) notas.add('Cubierta: ${spec['nota']}');
          return ResultadoExtras(partidas, cub, 0, ventaDirecta, notas, lista);
        }
        if (modo == 'hoja') {
          final t = _n(spec, 'costoHoja');
          cub.add(PartidaExtra('cubiertaMaterial', '${spec['nombre']} · hojas 4×8', hojas.toDouble(), 'hojas', t, hojas * t, '$hojas hojas × \$${_f(t)}'));
        } else if (modo == 'fabricada') {
          final fx = spec['moneda'] == 'USD' ? tc : 1.0;
          final q = fab * _n(spec, 'factorCompra');
          final t = _n(spec, 'tarifaArea') * fx;
          cub.add(
            PartidaExtra(
              'cubiertaMaterial',
              '${spec['nombre']} · material',
              q,
              'ft²',
              t,
              q * t,
              '${_f(fab)} ft² × ${_f(_n(spec, 'factorCompra'))} × \$${_f(t)}',
            ),
          );
          final qc = area * _n(spec, 'coberturaCama');
          final tcama = _n(spec, 'tarifaCama') * fx;
          if (qc > 0) {
            cub.add(
              PartidaExtra(
                'cubiertaCama',
                'Cama de triplay 3/4″',
                qc,
                'ft²',
                tcama,
                qc * tcama,
                '${_f(area)} ft² × ${_f(_n(spec, 'coberturaCama') * 100)} % × \$${_f(tcama)}',
              ),
            );
          }
          final th = _n(spec, 'tarifaZocloHigienico') * fx;
          if (largo > 0) cub.add(PartidaExtra('cubiertaZoclo', 'Zoclo higiénico', largo, 'ft', th, largo * th, '${_f(largo)} ft × \$${_f(th)}'));
          final tn = _n(spec, 'tarifaNariz') * fx;
          if (nariz > 0) cub.add(PartidaExtra('cubiertaNariz', 'Nariz / canto', nariz, 'ft', tn, nariz * tn, '${_f(nariz)} ft × \$${_f(tn)}'));
        } else if (modo == 'area') {
          final t = _n(spec, 'tarifaArea');
          cub.add(PartidaExtra('cubiertaMaterial', '${spec['nombre']} · material', fab, 'ft²', t, fab * t, '${_f(fab)} ft² × \$${_f(t)}'));
        }
        final auto = cub.fold(0.0, (a, p) => a + p.importe);
        final mf = m.extra('mermaCubierta', 0.03);
        if (auto > 0) cub.add(PartidaExtra('cubiertaMerma', 'Merma de cubierta', auto, 'MXN', mf, auto * mf, '${_f(mf * 100)} % del material'));
        if (c.manoObra > 0) cub.add(PartidaExtra('cubiertaManoObra', 'Mano de obra de cubierta', 1, 'partida', c.manoObra, c.manoObra, 'capturado'));
        if (c.otros > 0) cub.add(PartidaExtra('cubiertaOtros', 'Otros cargos de cubierta', 1, 'partida', c.otros, c.otros, 'capturado'));
        _agregarMargen(cub, c, lista: false);
        costoCub = cub.fold(0.0, (a, p) => a + p.importe);
        if (spec['nota'] != null && costoCub > 0) notas.add('Cubierta: ${spec['nota']}');
      }
    }
    return ResultadoExtras(partidas, cub, costoCub, ventaDirecta, notas, lista);
  }

  /// Margen extra sobre todo lo calculado de la cubierta, mano de obra y otros cargos incluidos.
  void _agregarMargen(List<PartidaExtra> cub, Cubierta c, {required bool lista}) {
    final mg = c.margenAplicado(m);
    final base = cub.fold(0.0, (a, p) => a + p.importe);
    if (mg <= 0 || base <= 0) return;
    cub.add(PartidaExtra('cubiertaMargen', 'Margen extra de cubierta', base, 'MXN', mg, base * mg, '${_f(mg * 100)} % de \$${_f(base)}', lista: lista));
  }
}

String _f(double v) {
  final r = (v * 100).roundToDouble() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}
