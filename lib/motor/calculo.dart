// Motor de cálculo: réplica de las hojas DCG (costo por gabinete) y RDC
// (resumen de costos) del Cotizador 6.68.
//
// Se replica el Excel tal cual, incluidas sus reglas actuales (por ejemplo, usa
// siempre el precio de proveedor más bajo, columna S). Las pruebas en
// test/motor_test.dart comparan contra resultados recalculados del Excel.

import 'dart:math' as math;

import '../modelo/modelo.dart';

class Acabado {
  String linea;
  String marca;
  String color;
  String jaladera; // Ninguna | HandyHome | Integrada
  String modeloJaladera;
  Acabado({
    required this.linea,
    required this.marca,
    required this.color,
    this.jaladera = 'Ninguna',
    this.modeloJaladera = '',
  });
  Acabado copia() => Acabado(
      linea: linea, marca: marca, color: color, jaladera: jaladera, modeloJaladera: modeloJaladera);
  Map<String, dynamic> toJson() => {
        'linea': linea,
        'marca': marca,
        'color': color,
        'jaladera': jaladera,
        'modeloJaladera': modeloJaladera,
      };
  factory Acabado.fromJson(Map<String, dynamic> j) => Acabado(
        linea: j['linea'] ?? '',
        marca: j['marca'] ?? '',
        color: j['color'] ?? '',
        jaladera: j['jaladera'] ?? 'Ninguna',
        modeloJaladera: j['modeloJaladera'] ?? '',
      );
}

String etiquetaAcabado(Acabado a) =>
    [a.color.replaceAll(' de 3/4"', ''), a.linea, if (a.jaladera != 'Ninguna') 'jaladera ${a.jaladera}' else 'push / sin jaladera'].join(' · ');

/// Un renglón de gabinete como en la hoja COT.
class LineaGabinete {
  final int clave;
  final double cant;
  final String cierre; // Estándar | Lento | Ninguno
  final bool interiorColor;
  final String frente; // Estándar | Sobrada | Ninguna
  final bool aventos;
  final Acabado acabado;
  final String origen;

  /// Pieza calculada (especial con medidas libres o variante del catálogo).
  /// Si es null se usa la pieza del catálogo con [clave].
  final Pieza? pieza;
  LineaGabinete({
    required this.clave,
    this.pieza,
    this.cant = 1,
    this.cierre = 'Estándar',
    this.interiorColor = false,
    this.frente = 'Estándar',
    this.aventos = false,
    required this.acabado,
    this.origen = '',
  });
}

/// Panel, mampara, costado o ménsula (bloque PANELES de COT).
class LineaPanel {
  final int clave;
  final double cant;
  final double ancho; // pulgadas
  final double alto; // pulgadas
  final double espesorMensula; // pulgadas, solo ménsula
  final Acabado acabado;
  final String origen;
  LineaPanel({
    required this.clave,
    this.cant = 1,
    required this.ancho,
    required this.alto,
    this.espesorMensula = 0,
    required this.acabado,
    this.origen = '',
  });
}

/// Zoclo, ajuste o vista (bloque COMPLEM. de COT).
class LineaComplemento {
  final int clave; // 338 zoclo aluminio, 340 ajuste, 341 vista
  final double cant;
  final double ancho; // pulgadas
  final double alto; // pulgadas
  final Acabado acabado;
  final String origen;
  LineaComplemento({
    required this.clave,
    this.cant = 1,
    required this.ancho,
    required this.alto,
    required this.acabado,
    this.origen = '',
  });
}

class Ajustes {
  String ciudad;
  String unidad;
  String sistemaBisagras; // Ninguna | Estándar | BLUM
  double? horasDiseno;
  double? horasInstalacion;
  double? diasInstalacion;
  double? km;
  double? gastosViaje;
  bool incluirInstalacion;
  Ajustes({
    required this.ciudad,
    required this.unidad,
    this.sistemaBisagras = 'Estándar',
    this.horasDiseno,
    this.horasInstalacion,
    this.diasInstalacion,
    this.km,
    this.gastosViaje,
    this.incluirInstalacion = true,
  });
}

class CostoPartida {
  final String codigo;
  final String descripcion;
  final String origen;
  final double cant;
  double estructura = 0, frentes = 0, insumos = 0, herrajes = 0, consumibles = 0, merma = 0, horas = 0;

  /// Línea de acabado (color · jaladera), como las líneas de la hoja COT.
  String acabado = '';
  CostoPartida(this.codigo, this.descripcion, this.origen, this.cant);
  double get materiales => estructura + frentes + insumos + herrajes + consumibles + merma;
}

class Resumen {
  final Map<String, double> conceptos; // en el orden del Excel (RDC)
  Resumen(this.conceptos);
  double get totalCostos => conceptos.values.fold(0.0, (a, b) => a + b);
}

class ResultadoCalculo {
  final List<CostoPartida> partidas;
  final Resumen resumen;
  final double horasProduccion;
  final double horasInstalacion;
  final double diasInstalacion;
  final double kmRecorrido;
  final double accesoriosVenta;
  final List<String> avisos;
  ResultadoCalculo(this.partidas, this.resumen, this.horasProduccion, this.horasInstalacion,
      this.diasInstalacion, this.kmRecorrido, this.accesoriosVenta, this.avisos);

  /// Costo total del proyecto (margen 0 %): costos del Excel + accesorios de venta.
  double get costoTotal => resumen.totalCostos + accesoriosVenta;
}

/// REDONDEAR.MAS de Excel.
double roundUp(double x, [int d = 0]) {
  final f = math.pow(10, d).toDouble();
  final v = x * f;
  final r = v >= 0 ? (v - 1e-9).ceilToDouble() : -((-v - 1e-9).ceilToDouble());
  return r / f;
}

class Motor {
  final Modelo m;
  Motor(this.m);

  double _op(String k) => m.op[k] ?? 0;

  ResultadoCalculo calcular({
    required List<LineaGabinete> gabinetes,
    List<LineaPanel> paneles = const [],
    List<LineaComplemento> complementos = const [],
    double accesoriosVenta = 0,
    required Ajustes ajustes,
  }) {
    final avisos = <String>[];
    final partidas = <CostoPartida>[];
    final fc = _op('factorCubrecanto');
    final mermaF = _op('merma');

    for (final it in gabinetes) {
      final g = it.pieza ?? m.porClave[it.clave];
      if (g == null) {
        avisos.add('Clave ${it.clave} no existe en el catálogo.');
        continue;
      }
      final q = it.cant;
      final ln = it.acabado;
      final linea = m.linea(ln.linea);
      final colorP = linea == null ? null : m.precios['${linea.tipoPrecio} ${ln.color}'];
      if (colorP == null) avisos.add('Sin precio para el color "${ln.color}" (${ln.linea}).');
      final cprice = colorP?.min ?? 0;
      final cft = colorP?.pie2 ?? 0;
      final chapP = m.precio(m.chapacintas[ln.color]);
      final cierre = it.cierre;
      final frente = it.frente;
      final sistema = ajustes.sistemaBisagras;

      final p = CostoPartida(g.codigo, g.descripcion, it.origen, q)..acabado = etiquetaAcabado(ln);
      // C: estructura
      if (!it.interiorColor) {
        p.estructura = (roundUp(g.n('hBlanca58'), 2) * m.ref('blanca58') +
                roundUp(g.n('hBlanca12'), 2) * m.ref('blanca12') +
                roundUp(g.n('hMdf14'), 2) * m.ref('mdf14') +
                roundUp(g.n('hTriplay'), 2) * m.ref('triplay')) *
            q;
      } else {
        p.estructura = ((cft > 0 ? roundUp(g.n('blancaPie2'), 2) / cft * cprice : 0) +
                roundUp(g.n('hBlanca12'), 2) * m.ref('blanca12') +
                roundUp(g.n('hMdf14'), 2) * m.ref('mdf14') +
                roundUp(g.n('hTriplay'), 2) * m.ref('triplay')) *
            q;
      }
      // D: frentes y puertas
      if (frente != 'Ninguna') {
        final extra = (frente == 'Sobrada' && cft > 0) ? (g.ancho / 144) / cft : 0.0;
        p.frentes = roundUp(g.n('hColor') + extra, 4) * cprice * q;
      }
      // E: insumos
      double e = (it.interiorColor ? g.n('ccCajon') : g.n('ccBlanco')) * fc * m.ref('cubrecantoBlanco') +
          g.n('hFormaica') * m.ref('formaicaBlanca') +
          g.n('hAluminio') * m.ref('formaicaAluminio');
      for (final k in ['clavos', 'chilillo2', 'chilillo15', 'chilillo1', 'taquete', 'pija', 'tapas', 'topes', 'soportes']) {
        e += g.n(k) * m.ref(k);
      }
      e += g.n('chilillo58') * m.ref('chilillo58') / (m.item('chilillo58')?.cant ?? 1);
      e += ((it.interiorColor ? g.n('ccGab') + g.n('ccEntre') : 0) * fc + g.n('ccColor') * fc) * chapP;
      p.insumos = e * q;

      // Cantidades de herraje (columnas P..Y de COT)
      double bp = 0, bq = 0, br = 0, bs = 0;
      if (sistema != 'Ninguna') {
        bp = (cierre == 'Lento' || cierre == 'Ninguno' || frente == 'Ninguna') ? 0 : g.n('bisagras') * q;
        bq = (cierre == 'Estándar' || cierre == 'Ninguno' || frente == 'Ninguna') ? 0 : g.n('bisagras') * q;
        br = g.n('bisEasy') * q;
        bs = (cierre == 'Ninguno' || frente == 'Ninguna') ? 0 : g.n('bisDiag') * q;
      }
      final double t = (cierre == 'Estándar' || cierre.isEmpty)
          ? g.n('rielesSimples') * q + g.n('rieles') * q
          : g.n('rielesSimples') * q;
      final double u = (cierre == 'Lento' || cierre.isEmpty) ? g.n('rieles') * q : 0;
      final v = g.n('piston') * q;
      final jt = ln.jaladera;
      final pref = g.codigo.length >= 2 ? g.codigo.substring(0, 2) : g.codigo;
      double w = 0, x = 0, y = 0;
      final esEspecial = g.n('especial') == 1;
      if (esEspecial) {
        // GAB. ESP.: el Excel no cobra jaladera; cobra los push capturados.
        y = g.n('push') * q;
      } else if (frente != 'Sobrada' && frente != 'Si') {
        if (jt == 'HandyHome' || jt == 'IGRA') {
          w = br / 2 + bp / 2 + bq / 2 + bs + ((pref == 'ES' || pref == 'CE') ? 1 : t) + u;
        }
        if (jt == 'Integrada') {
          x = ((g.ancho / 12) / 10) *
              (bp / 2 + bq / 2 + br / 2 + bs / 2 + (pref == 'ES' ? (t + u) / 2 : (t + u)));
        }
        if (jt == 'Ninguna') y = br / 2 + bp / 2 + bq / 2 + bs + t + u;
      }
      double f = m.precio('Jaladera $jt ${ln.modeloJaladera}') * (jt == 'Integrada' ? x : w);
      if (sistema == 'BLUM') {
        f += (bp + bq) * m.ref('bisagraBlum') + m.ref('bisagraEasy') * br + m.ref('bisagraDiagonal') * bs;
      }
      if (sistema == 'Estándar') {
        f += m.ref('bisagraSencilla') * bp +
            m.ref('bisagraLenta') * bq +
            m.ref('bisagraEasy') * br +
            m.ref('bisagraDiagonal') * bs;
      }
      final p24 = g.fondo == 24;
      f += (p24 ? m.ref('rielLento20') : m.ref('rielLento16')) * (it.aventos ? 0 : u);
      f += (p24 ? m.ref('rielSencillo20') : m.ref('rielSencillo16')) * (it.aventos ? 0 : t);
      f += m.ref('piston') * v + m.ref('push') * y;
      p.herrajes = f;

      // G: consumibles
      double gc = 0;
      for (final k in ['estopa', 'unirapid', 'thinner', 'siliconB', 'siliconT', 'plaster', 'resanador', 'lacaN', 'lacaB', 'lacaA', 'lacaR']) {
        gc += g.n(k) * m.ref(k) / 1000 / (m.item(k)?.cant ?? 1);
      }
      for (final k in ['spray', 'discoSierra', 'discoPanel', 'pegCantos']) {
        gc += g.n(k) * m.ref(k) / (m.item(k)?.cant ?? 1);
      }
      p.consumibles = gc * q;
      p.merma = (p.estructura + p.frentes + p.insumos + p.consumibles) * mermaF;
      final fh = g.n('factorHoras') == 0 ? 1.0 : g.n('factorHoras');
      p.horas = g.n('horas') * fh * (jt == 'Integrada' ? _op('factorJaladeraIntegrada') : 1) * q;
      partidas.add(p);
    }

    for (final it in paneles) {
      final g = m.porClave[it.clave];
      if (g == null) continue;
      final q = it.cant;
      final ln = it.acabado;
      final linea = m.linea(ln.linea);
      final colorP = linea == null ? null : m.precios['${linea.tipoPrecio} ${ln.color}'];
      final cprice = colorP?.min ?? 0;
      final cft = (colorP?.pie2 ?? 0) == 0 ? 1.0 : colorP!.pie2;
      final chapP = m.precio(m.chapacintas[ln.color]);
      final b = it.ancho, h = it.alto, gp = it.espesorMensula;
      final p = CostoPartida(g.codigo, g.descripcion, it.origen, q)..acabado = etiquetaAcabado(ln);
      p.estructura = (roundUp(g.n('hBlanca58'), 4) * m.ref('blanca58') +
              roundUp(g.n('hBlanca12'), 4) * m.ref('blanca12') +
              roundUp(g.n('hMdf14'), 4) * m.ref('mdf14') +
              roundUp(g.n('hTriplay'), 4) * m.ref('triplay')) *
          q;
      final area = g.codigo == 'ME'
          ? (b * h) * 2 / 144 + (gp * h) * 2 / 144 + (b * gp) / 144
          : b * h / 144;
      p.frentes = area * (cprice / cft) * q;
      final per = (b * 2 + h * 2) / 12;
      p.insumos = (ln.linea == 'Form. Text.' ? per / 48 : per) * fc * chapP * q;
      // El Excel usa aquí el precio alto (columna T) del pegamento de cantos.
      final peg = m.item('pegCantos');
      final refPeg = m.porClave[308]?.n('pegCantos') ?? 0;
      p.consumibles = (peg?.max ?? 0) * refPeg * q + (0.3 * q / (m.item('thinner')?.cant ?? 1)) * m.ref('thinner');
      p.merma = (p.estructura + p.frentes + p.insumos + p.consumibles) * mermaF;
      p.horas = (g.codigo == 'ME' ? 2.5 : 0.5) * q;
      partidas.add(p);
    }

    for (final it in complementos) {
      final g = m.porClave[it.clave];
      if (g == null || it.cant <= 0) continue;
      final q = it.cant;
      final ln = it.acabado;
      final linea = m.linea(ln.linea);
      final colorP = linea == null ? null : m.precios['${linea.tipoPrecio} ${ln.color}'];
      final b = it.ancho, h = it.alto;
      final p = CostoPartida(g.codigo, '${g.descripcion} ${_n(b)}″ × ${_n(h)}″', it.origen, q)..acabado = etiquetaAcabado(ln);
      if (g.codigo == 'ZN') {
        // Zoclo de aluminio: triplay + formaica aluminio + pegamento en spray.
        final tri = m.item('triplay');
        final alu = m.item('formaicaAluminio');
        p.estructura = roundUp(b * h / 144, 4) * m.ref('triplay') / (tri?.pie2 == 0 ? 32 : tri!.pie2) * q;
        p.insumos = (b * h / 144) * m.ref('formaicaAluminio') / (alu?.pie2 == 0 ? 32 : alu!.pie2) * q;
        p.consumibles = 0.03 * b * q * m.ref('spray') / (m.item('spray')?.cant ?? 1);
      } else {
        // Ajuste o vista: panel del color + cubrecanto del color + thinner.
        final cft = (colorP?.pie2 ?? 0) == 0 ? 1.0 : colorP!.pie2;
        p.frentes = (b * h / 144) * ((colorP?.min ?? 0) / cft) * q;
        p.insumos = ((b * 2 + h * 2) / 12) * m.precio(m.chapacintas[ln.color]) * q;
        p.consumibles = (0.3 * q / (m.item('thinner')?.cant ?? 1)) * m.ref('thinner');
      }
      p.merma = (p.estructura + p.frentes + p.insumos + p.consumibles) * mermaF;
      p.horas = g.n('horas') * q;
      partidas.add(p);
    }

    // ---- Resumen de costos (hoja RDC)
    double prom(String dep) {
      final v = m.sueldos.where((s) => s.departamento == dep).map((s) => s.porHora).toList();
      return v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
    }

    final nProd = m.sueldos.where((s) => s.departamento == 'Producción').length;
    final nInst = m.sueldos.where((s) => s.departamento == 'Instalación').length;
    double sum(double Function(CostoPartida) f) => partidas.fold(0.0, (a, p) => a + f(p));
    final horas = sum((p) => p.horas);
    final e9 = roundUp(horas, 0) * _op('factorHorasProduccion');
    final inst = ajustes.incluirInstalacion;
    final hInst = !inst ? 0.0 : (ajustes.horasInstalacion ?? roundUp(nInst * horas, 0));
    final dias = !inst ? 0.0 : (ajustes.diasInstalacion ?? (nProd == 0 ? 0 : hInst / (_op('horasDia') * nProd)));
    final ciudad = m.ciudad(ajustes.ciudad);
    final unidad = m.unidad(ajustes.unidad);
    final km = !inst ? 0.0 : (ajustes.km ?? dias * ciudad.km);
    final viaje = !inst ? 0.0 : (ajustes.gastosViaje ?? (ciudad.viaticos + ciudad.hospedaje) * dias + ciudad.casetas);
    final maq = _op('maquinariaInversion') / _op('maquinariaHorasVida');
    final c = <String, double>{
      'Mano de obra directa': prom('Producción') * e9,
      'Mano de obra indirecta':
          prom('Ventas') * _op('horasVentas') + prom('Diseño') * (ajustes.horasDiseno ?? _op('horasDiseno')),
      'Materia prima': sum((p) => p.estructura + p.frentes),
      'Insumos': sum((p) => p.insumos),
      'Herrajes': sum((p) => p.herrajes),
      'Consumibles': sum((p) => p.consumibles),
      'Accesorios': 0,
      'Merma / desperdicio': sum((p) => p.merma),
      'Combustible': unidad.rendimiento == 0 ? 0 : km / unidad.rendimiento * _op('precioCombustible'),
      'Instalación': prom('Instalación') * hInst,
      'Maquinaria': nProd == 0 ? 0 : maq * e9 / nProd,
      'Renta': _op('rentaMensual') / _op('horasMes') * e9,
      'Servicios': nProd == 0 ? 0 : _op('serviciosMensuales') / _op('horasMes') * e9 / nProd,
      'Gastos de viaje': viaje,
    };
    final baseAdmin = c.entries.where((e) => e.key != 'Gastos de viaje').fold(0.0, (a, e) => a + e.value);
    c['Gastos administrativos'] = baseAdmin * _op('gastosAdmin');
    return ResultadoCalculo(partidas, Resumen(c), e9, hInst, dias, km, accesoriosVenta, avisos);
  }
}

/// Cadena comercial configurable (misma estructura del precotizador anterior).
/// Con todo en 0 % el precio es igual al costo.
class CadenaComercial {
  double administracion, reserva, contribucion, ajusteComercial;
  CadenaComercial({this.administracion = 0, this.reserva = 0, this.contribucion = 0, this.ajusteComercial = 0});
  bool get esCosto => administracion == 0 && reserva == 0 && contribucion == 0 && ajusteComercial == 0;
  Map<String, dynamic> toJson() =>
      {'administracion': administracion, 'reserva': reserva, 'contribucion': contribucion, 'ajusteComercial': ajusteComercial};
  factory CadenaComercial.fromJson(Map<String, dynamic>? j) => CadenaComercial(
        administracion: (j?['administracion'] as num?)?.toDouble() ?? 0,
        reserva: (j?['reserva'] as num?)?.toDouble() ?? 0,
        contribucion: (j?['contribucion'] as num?)?.toDouble() ?? 0,
        ajusteComercial: (j?['ajusteComercial'] as num?)?.toDouble() ?? 0,
      );
}

/// Precio de venta a partir del costo.
class Precio {
  final double costo; // costo sujeto a la cadena comercial
  final CadenaComercial cadena;
  final double ventaDirecta; // importes que ya son precio final (cubierta de proveedor)
  final double descuento;
  final double tasaIva;
  final List<double> pagos;
  Precio({
    required this.costo,
    required this.cadena,
    this.ventaDirecta = 0,
    this.descuento = 0,
    required this.tasaIva,
    required this.pagos,
  });
  double get administracion => costo * cadena.administracion;
  double get reserva => (costo + administracion) * cadena.reserva;
  double get costoProtegido => costo + administracion + reserva;
  double get contribucion => costoProtegido * cadena.contribucion;
  double get subtotalAntesAjuste => costoProtegido + contribucion;
  double get ajusteComercial => subtotalAntesAjuste * cadena.ajusteComercial;
  double get precioCarpinteria => _r2(subtotalAntesAjuste + ajusteComercial);
  double get subtotal => _r2(precioCarpinteria + ventaDirecta - descuento);
  double get iva => _r2(subtotal * tasaIva);
  double get total => subtotal + iva;
  double get factor => costo > 0 ? precioCarpinteria / costo : 1;
  List<double> get montosPagos {
    final out = <double>[];
    double acum = 0;
    for (var i = 0; i < pagos.length; i++) {
      final v = i == pagos.length - 1 ? _r2(total - acum) : _r2(total * pagos[i]);
      out.add(v);
      acum += v;
    }
    return out;
  }
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

double _r2(double v) => (v * 100).roundToDouble() / 100;
