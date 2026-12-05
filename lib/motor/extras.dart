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
  Cubierta({
    this.tipo = 'ninguna',
    this.modo = 'automatico',
    List<TramoCubierta>? tramos,
    this.manoObra = 0,
    this.otros = 0,
    this.importeProveedor = 0,
    this.monedaProveedor = 'MXN',
    this.tipoCambio,
  }) : tramos = tramos ?? [];
  Map<String, dynamic> toJson() => {
        'tipo': tipo,
        'modo': modo,
        'tramos': tramos.map((t) => t.toJson()).toList(),
        'manoObra': manoObra,
        'otros': otros,
        'importeProveedor': importeProveedor,
        'monedaProveedor': monedaProveedor,
        'tipoCambio': tipoCambio,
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

class Extras {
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
  }) : complementos = complementos ?? [];
  Map<String, dynamic> toJson() => {
        'backsplash': backsplash,
        'backsplashPie2': backsplashPie2,
        'lambrinPie2': lambrinPie2,
        'iluminacionM': iluminacionM,
        'zoclo': zoclo,
        'complementos': complementos.map((c) => c.toJson()).toList(),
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
  PartidaExtra(this.clave, this.concepto, this.cantidad, this.unidad, this.tarifa, this.importe, this.formula);
}

class ResultadoExtras {
  final List<PartidaExtra> partidas; // costo, entran a la cadena comercial
  final List<PartidaExtra> cubierta; // desglose de cubierta
  final double costoCubierta; // costo de cubierta sujeto a cadena comercial
  final double ventaDirectaCubierta; // precio final de proveedor (sin cadena)
  final List<String> notas;
  ResultadoExtras(this.partidas, this.cubierta, this.costoCubierta, this.ventaDirectaCubierta, this.notas);
  double get costoExtras => partidas.fold(0.0, (a, p) => a + p.importe);
  double get costoTotal => costoExtras + costoCubierta;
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
  ResultadoExtras calcular(Extras e, Cubierta c, {required double piesInferiores, required double precioHoja, required double pie2Hoja}) {
    final partidas = <PartidaExtra>[];
    final notas = <String>[];

    final bs = _buscar('backsplash', e.backsplash);
    if (bs != null && e.backsplashPie2 > 0) {
      final t = _n(bs, 'tarifa');
      partidas.add(PartidaExtra('backsplash', 'Backsplash · ${bs['nombre']}', e.backsplashPie2, 'ft²', t, e.backsplashPie2 * t,
          '${_f(e.backsplashPie2)} ft² × \$${_f(t)}'));
    }
    if (e.lambrinPie2 > 0) {
      final t = m.extra('lambrin.tarifa');
      partidas.add(PartidaExtra('lambrin', 'Lambrín', e.lambrinPie2, 'ft²', t, e.lambrinPie2 * t, '${_f(e.lambrinPie2)} ft² × \$${_f(t)}'));
    }
    if (e.iluminacionM > 0) {
      final pm = m.extra('iluminacion.porMetro');
      final fijo = m.extra('iluminacion.perfil') + m.extra('iluminacion.control');
      partidas.add(PartidaExtra('iluminacion', 'Iluminación LED', e.iluminacionM, 'm', pm, e.iluminacionM * pm + fijo,
          '${_f(e.iluminacionM)} m × \$${_f(pm)} + \$${_f(fijo)} perfil y control'));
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
      partidas.add(PartidaExtra('complemento$i', '${esMensula ? 'Ménsula' : 'Repisa'} ${_f(x.ancho)}″ × ${_f(x.fondo)}″',
          x.cant, 'pz', 0, material + herraje, '${_f(area)} ft² ÷ ${_f(hojaFt)} × \$${_f(precioHoja)} × ${_f(m.extra('$cfg.factorMaterial', 1))} + $hTxt'));
    }
    final baseMerma = partidas.fold(0.0, (a, p) => a + p.importe);
    final mermaF = m.extra('mermaExtras', 0.03);
    if (baseMerma > 0 && mermaF > 0) {
      partidas.add(PartidaExtra('mermaExtras', 'Merma de extras', baseMerma, 'MXN', mermaF, baseMerma * mermaF, '${_f(mermaF * 100)} % de extras'));
    }

    // ---- Cubierta
    final cub = <PartidaExtra>[];
    double costoCub = 0, ventaDirecta = 0;
    final spec = _buscar('cubiertas', c.tipo);
    final tc = c.tipoCambio ?? m.extra('tipoCambio', 22);
    if (spec != null) {
      final proveedor = c.modo != 'automatico' && c.importeProveedor > 0;
      if (proveedor) {
        final mxn = c.importeProveedor * (c.monedaProveedor == 'USD' ? tc : 1);
        cub.add(PartidaExtra('cubiertaProveedor', '${spec['nombre']} · importe de proveedor', 1, 'servicio', mxn, mxn,
            c.monedaProveedor == 'USD' ? '${_f(c.importeProveedor)} USD × \$${_f(tc)}' : '\$${_f(c.importeProveedor)} MXN'));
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
        if (modo == 'hoja') {
          final t = _n(spec, 'costoHoja');
          cub.add(PartidaExtra('cubiertaMaterial', '${spec['nombre']} · hojas 4×8', hojas.toDouble(), 'hojas', t, hojas * t, '$hojas hojas × \$${_f(t)}'));
        } else if (modo == 'fabricada') {
          final fx = spec['moneda'] == 'USD' ? tc : 1.0;
          final q = fab * _n(spec, 'factorCompra');
          final t = _n(spec, 'tarifaArea') * fx;
          cub.add(PartidaExtra('cubiertaMaterial', '${spec['nombre']} · material', q, 'ft²', t, q * t,
              '${_f(fab)} ft² × ${_f(_n(spec, 'factorCompra'))} × \$${_f(t)}'));
          final qc = area * _n(spec, 'coberturaCama');
          final tcama = _n(spec, 'tarifaCama') * fx;
          if (qc > 0) cub.add(PartidaExtra('cubiertaCama', 'Cama de triplay 3/4″', qc, 'ft²', tcama, qc * tcama, '${_f(area)} ft² × ${_f(_n(spec, 'coberturaCama') * 100)} % × \$${_f(tcama)}'));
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
        costoCub = cub.fold(0.0, (a, p) => a + p.importe);
        if (spec['nota'] != null && costoCub > 0) notas.add('Cubierta: ${spec['nota']}');
      }
    }
    return ResultadoExtras(partidas, cub, costoCub, ventaDirecta, notas);
  }
}

String _f(double v) {
  final r = (v * 100).roundToDouble() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}
