import 'dart:convert';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/closet.dart';
import '../motor/extras.dart';
import '../motor/muros.dart';
import '../motor/tramos.dart';

class AccesorioElegido {
  String tipo;
  String modelo;
  double precio;
  double cant;
  AccesorioElegido(this.tipo, this.modelo, this.precio, [this.cant = 1]);
  Map<String, dynamic> toJson() => {'tipo': tipo, 'modelo': modelo, 'precio': precio, 'cant': cant};
  factory AccesorioElegido.fromJson(Map<String, dynamic> j) =>
      AccesorioElegido(j['tipo'], j['modelo'], (j['precio'] as num).toDouble(), (j['cant'] as num? ?? 1).toDouble());
}

class Proyecto {
  String id;
  String nombre;
  String cliente;
  String producto;
  String paquete;
  DateTime fecha;
  Acabado acabado;

  /// Acabado de los superiores (null = el mismo de abajo); lo toman los muros nuevos.
  Acabado? acabadoSuperiores;
  String ciudad;
  String unidad;
  String sistemaBisagras;
  bool incluirInstalacion;
  double? horasDiseno;

  /// Zoclo de aluminio del Excel (tramos de 96″) bajo inferiores e islas.
  bool zocloAuto;
  List<Muro> muros;
  List<Closet> closets;
  List<Tramo> tramos;
  List<AccesorioElegido> accesorios;
  Cubierta cubierta;
  Extras extras;
  CadenaComercial cadena;

  /// Importe manual por concepto del desglose (sustituye el automático).
  Map<String, double> ajustesManuales;
  double descuento;
  double tasaIva;

  /// 'rapido' (ventas en sitio, estándares) o 'detallado' (diseño, todo a la vista).
  String modo;

  // Lo que sale en el PDF del cliente.
  String telefono;
  String direccion;
  String folio; // No. de proyecto
  String metodoPago;
  bool requiereFactura;
  bool esCotizacion; // encabezado: COTIZACIÓN o PRECOTIZACIÓN

  /// Textos escritos a mano; null = los arma la app (ver descripcion.dart).
  String? descripcion;
  String? noIncluye;

  Proyecto({
    required this.id,
    this.nombre = '',
    this.cliente = '',
    this.producto = 'Cocina',
    this.paquete = '',
    DateTime? fecha,
    required this.acabado,
    this.acabadoSuperiores,
    required this.ciudad,
    required this.unidad,
    this.sistemaBisagras = 'Estándar',
    this.incluirInstalacion = true,
    this.horasDiseno,
    this.zocloAuto = true,
    List<Muro>? muros,
    List<Closet>? closets,
    List<Tramo>? tramos,
    List<AccesorioElegido>? accesorios,
    Cubierta? cubierta,
    Extras? extras,
    CadenaComercial? cadena,
    Map<String, double>? ajustesManuales,
    this.descuento = 0,
    this.tasaIva = 0.08,
    this.modo = 'detallado',
    this.telefono = '',
    this.direccion = '',
    this.folio = '',
    this.metodoPago = 'Por definir',
    this.requiereFactura = false,
    this.esCotizacion = false,
    this.descripcion,
    this.noIncluye,
  }) : fecha = fecha ?? DateTime.now(),
       muros = muros ?? [],
       closets = closets ?? [],
       tramos = tramos ?? [],
       accesorios = accesorios ?? [],
       cubierta = cubierta ?? Cubierta(),
       extras = extras ?? Extras(),
       cadena = cadena ?? CadenaComercial(),
       ajustesManuales = ajustesManuales ?? {};

  factory Proyecto.nuevo(Modelo m) {
    final l = m.linea('Melam. Text.') ?? m.lineasCotizables.first;
    final mk = l.marcas.firstWhere((x) => x.colores.isNotEmpty);
    return Proyecto(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      acabado: Acabado(linea: l.nombre, marca: mk.nombre, color: mk.colores.first),
      ciudad: m.ciudades.first.nombre,
      unidad: m.unidades.length > 2 ? m.unidades[2].nombre : m.unidades.first.nombre,
      tasaIva: m.ivaDefault,
      // Precio de lista del Excel 6.68: costo × 2.05.
      cadena: CadenaComercial(contribucion: 1.05),
      modo: 'rapido',
      cubierta: Cubierta(automatica: true),
    );
  }

  bool get rapido => modo == 'rapido';

  /// Copia independiente para hacer una cotización parecida: nuevo folio, fecha de hoy y "(copia)" en el nombre.
  Proyecto duplicado() {
    final c = Proyecto.fromJson(jsonDecode(jsonEncode(toJson())));
    return c
      ..id = DateTime.now().microsecondsSinceEpoch.toString()
      ..fecha = DateTime.now()
      ..nombre = '${nombre.isEmpty ? 'Sin nombre' : nombre} (copia)';
  }

  /// Muros que ya llevan su barra capturada.
  List<Muro> get murosConBarra => [
    for (final x in muros)
      if (x.barra != null) x,
  ];

  /// La barra de un muro ya se cobra ahí. Avisa si también está como mueble suelto.
  List<String> avisosBarra(Modelo m) {
    final con = murosConBarra;
    if (con.isEmpty) return const [];
    bool esBarra(Tramo t) =>
        t.nombre.toLowerCase().contains('barra') || (t.tipo == TipoTramo.pieza && (m.porClave[t.clave]?.codigo ?? '').trim().toUpperCase().startsWith('BARR'));
    return [
      for (final t in tramos.where(esBarra))
        '"${t.nombre}" está como mueble suelto y ${con.first.nombre} ya lleva barra. Si es la misma, borra la suelta para no cobrarla dos veces.',
    ];
  }

  /// Tramos de cubierta: los capturados, o los que salen de los muros y la isla.
  List<TramoCubierta> tramosCubierta(Modelo m) {
    if (!cubierta.automatica) return cubierta.tramos;
    return [
      for (final x in muros)
        if (x.largoCubierta(m) > 0) TramoCubierta(nombre: x.nombre, largo: x.largoCubierta(m) / 12),
      for (final x in muros)
        if (x.barra != null && x.barra!.largo > 0) ..._cubiertaIsla(x.barra!.tramo('${x.nombre} · barra', x.cierre)),
      for (final t in tramos.where((t) => t.tipo == TipoTramo.isla)) ..._cubiertaIsla(t),
    ];
  }

  /// Isla o barra: gabinete más el vuelo. Con desayunador, la cubierta de abajo no vuela y la de arriba va aparte.
  static List<TramoCubierta> _cubiertaIsla(Tramo t) {
    final n = t.nombre.isEmpty ? 'Isla' : t.nombre;
    return [
      TramoCubierta(nombre: n, largo: t.largoPulg / 12, fondo: (t.fondo + (t.segundoNivel ? 1.5 : t.vuelo)) / 12),
      if (t.segundoNivel && t.fondoNivel > 0) TramoCubierta(nombre: '$n, desayunador', largo: t.largoPulg / 12, fondo: t.fondoNivel / 12),
    ];
  }

  /// Aplica (o quita) un acabado propio a todos los superiores.
  void ponerSuperiores(Acabado? a) {
    acabadoSuperiores = a?.copia();
    for (final x in muros) {
      x.acabadoSuperior = a?.copia();
    }
    for (final t in tramos.where((t) => t.tipo == TipoTramo.superior)) {
      t.acabado = a?.copia();
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'cliente': cliente,
    'producto': producto,
    'paquete': paquete,
    'fecha': fecha.toIso8601String(),
    'acabado': acabado.toJson(),
    'acabadoSuperiores': acabadoSuperiores?.toJson(),
    'ciudad': ciudad,
    'unidad': unidad,
    'sistemaBisagras': sistemaBisagras,
    'incluirInstalacion': incluirInstalacion,
    'horasDiseno': horasDiseno,
    'zocloAuto': zocloAuto,
    'muros': muros.map((x) => x.toJson()).toList(),
    'closets': closets.map((x) => x.toJson()).toList(),
    'tramos': tramos.map((t) => t.toJson()).toList(),
    'accesorios': accesorios.map((a) => a.toJson()).toList(),
    'cubierta': cubierta.toJson(),
    'extras': extras.toJson(),
    'cadena': cadena.toJson(),
    'ajustesManuales': ajustesManuales,
    'descuento': descuento,
    'tasaIva': tasaIva,
    'modo': modo,
    'telefono': telefono,
    'direccion': direccion,
    'folio': folio,
    'metodoPago': metodoPago,
    'requiereFactura': requiereFactura,
    'esCotizacion': esCotizacion,
    'descripcion': descripcion,
    'noIncluye': noIncluye,
  };

  factory Proyecto.fromJson(Map<String, dynamic> j) {
    // Versión 1.0 guardaba un solo "margen": pasa a contribución.
    final cadena = j['cadena'] != null ? CadenaComercial.fromJson(j['cadena']) : CadenaComercial(contribucion: (j['margen'] as num?)?.toDouble() ?? 0);
    final muros = ((j['muros'] ?? []) as List).map((e) => Muro.fromJson(e)).toList();
    final tramos = ((j['tramos'] ?? []) as List).map((e) => Tramo.fromJson(e)).toList();
    return Proyecto(
      id: j['id'],
      nombre: j['nombre'] ?? '',
      cliente: j['cliente'] ?? '',
      producto: j['producto'] ?? 'Cocina',
      paquete: j['paquete'] ?? '',
      fecha: DateTime.tryParse(j['fecha'] ?? '') ?? DateTime.now(),
      acabado: Acabado.fromJson(j['acabado']),
      // Antes solo se guardaba en cada muro.
      acabadoSuperiores: j.containsKey('acabadoSuperiores')
          ? (j['acabadoSuperiores'] == null ? null : Acabado.fromJson(j['acabadoSuperiores']))
          : [
              for (final x in muros) x.acabadoSuperior,
              for (final t in tramos.where((t) => t.tipo == TipoTramo.superior)) t.acabado,
            ].whereType<Acabado>().firstOrNull?.copia(),
      ciudad: j['ciudad'],
      unidad: j['unidad'],
      sistemaBisagras: j['sistemaBisagras'] ?? 'Estándar',
      incluirInstalacion: j['incluirInstalacion'] ?? true,
      horasDiseno: (j['horasDiseno'] as num?)?.toDouble(),
      // Antes el zoclo se cobraba como extra: si ya traía uno, no se duplica.
      zocloAuto: j['zocloAuto'] ?? ((j['extras']?['zoclo'] ?? 'ninguno') == 'ninguno'),
      muros: muros,
      closets: ((j['closets'] ?? []) as List).map((e) => Closet.fromJson(e)).toList(),
      tramos: tramos,
      accesorios: ((j['accesorios'] ?? []) as List).map((e) => AccesorioElegido.fromJson(e)).toList(),
      cubierta: Cubierta.fromJson(j['cubierta']),
      extras: Extras.fromJson(j['extras']),
      cadena: cadena,
      ajustesManuales: ((j['ajustesManuales'] ?? {}) as Map).map((k, v) => MapEntry(k.toString(), (v as num).toDouble())),
      descuento: (j['descuento'] as num?)?.toDouble() ?? 0,
      tasaIva: (j['tasaIva'] as num?)?.toDouble() ?? 0.08,
      modo: j['modo'] ?? 'detallado',
      telefono: j['telefono'] ?? '',
      direccion: j['direccion'] ?? '',
      folio: j['folio'] ?? '',
      metodoPago: j['metodoPago'] ?? 'Por definir',
      requiereFactura: j['requiereFactura'] ?? false,
      esCotizacion: j['esCotizacion'] ?? false,
      descripcion: j['descripcion'],
      noIncluye: j['noIncluye'],
    );
  }

  /// Tramos de los muros (ya con las restas), los clósets y las piezas sueltas.
  List<Tramo> tramosEfectivos(Modelo m) => [for (final x in muros) ...x.tramos(m), for (final x in closets) ...x.tramos(), ...tramos];

  double piesInferiores(Modelo m) =>
      tramosEfectivos(m).where((t) => t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.isla).fold(0.0, (a, t) => a + t.largoPies);

  /// Pies lineales de referencia: el mayor entre inferiores+isla y superiores.
  double piesLineales(Modelo m) {
    final te = tramosEfectivos(m);
    final inf = te.where((t) => t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.isla).fold(0.0, (a, t) => a + t.largoPies);
    final sup = te.where((t) => t.tipo == TipoTramo.superior).fold(0.0, (a, t) => a + t.largoPies);
    return inf > sup ? inf : sup;
  }
}

/// Un concepto del costo, con su importe automático y el aplicado.
class Concepto {
  final String clave;
  final String nombre;
  final String grupo;
  final double automatico;
  final double aplicado;
  final String formula;
  Concepto(this.clave, this.nombre, this.grupo, this.automatico, this.aplicado, [this.formula = '']);
  bool get manual => (aplicado - automatico).abs() > 0.004;
}

class Cotizacion {
  final Proyecto proyecto;
  final Desglose desglose;
  final ResultadoCalculo resultado;
  final ResultadoExtras extras;
  final List<Concepto> conceptos;
  final Precio precio;
  final double piesLineales;
  final List<String> avisosMuros;
  Cotizacion(this.proyecto, this.desglose, this.resultado, this.extras, this.conceptos, this.precio, this.piesLineales, this.avisosMuros);

  factory Cotizacion.calcular(Modelo m, Proyecto p) {
    final d = Despiece(m).desglosar(p.tramosEfectivos(m), p.acabado);
    final acc = p.accesorios.fold(0.0, (a, x) => a + x.precio * x.cant);
    final complementos = [...d.complementos];
    final pulgInf = p.piesInferiores(m) * 12;
    if (p.zocloAuto && pulgInf > 0) {
      complementos.add(
        LineaComplemento(clave: Muro.claveZoclo, cant: (pulgInf / 96).ceilToDouble(), ancho: 96, alto: 4, acabado: p.acabado, origen: 'Zoclo de aluminio'),
      );
    }
    final r = Motor(m).calcular(
      gabinetes: d.gabinetes,
      paneles: d.paneles,
      complementos: complementos,
      accesoriosVenta: acc,
      ajustes: Ajustes(
        ciudad: p.ciudad,
        unidad: p.unidad,
        sistemaBisagras: p.sistemaBisagras,
        horasDiseno: p.horasDiseno,
        incluirInstalacion: p.incluirInstalacion,
      ),
    );
    final linea = m.linea(p.acabado.linea);
    final hoja = linea == null ? null : m.precios['${linea.tipoPrecio} ${p.acabado.color}'];
    final cub = p.cubierta.automatica ? (Cubierta.fromJson(p.cubierta.toJson())..tramos = p.tramosCubierta(m)) : p.cubierta;
    final ex = MotorExtras(m).calcular(
      p.extras,
      cub,
      piesInferiores: p.piesInferiores(m),
      precioHoja: hoja?.min ?? 0,
      pie2Hoja: hoja?.pie2 ?? 32,
      soportesL: d.soportesL,
      tuboPulg: d.tuboPulg,
      bridas: d.bridas,
    );

    final hayGabinetes = d.gabinetes.isNotEmpty || d.paneles.isNotEmpty || complementos.isNotEmpty;
    final conceptos = <Concepto>[];
    double aplicar(String clave, double auto) => p.ajustesManuales[clave] ?? auto;

    // Gabinetería: conceptos del resumen del Excel (gastos administrativos se recalculan).
    if (hayGabinetes) {
      double baseAdmin = 0;
      for (final e in r.resumen.conceptos.entries) {
        if (e.key == 'Gastos administrativos') continue;
        final v = aplicar(e.key, e.value);
        conceptos.add(Concepto(e.key, e.key, 'Gabinetería (Excel)', e.value, v));
        if (e.key != 'Gastos de viaje') baseAdmin += v;
      }
      final adminAuto = baseAdmin * (m.op['gastosAdmin'] ?? 0);
      conceptos.add(
        Concepto(
          'Gastos administrativos',
          'Gastos administrativos',
          'Gabinetería (Excel)',
          adminAuto,
          aplicar('Gastos administrativos', adminAuto),
          '${((m.op['gastosAdmin'] ?? 0) * 100).toStringAsFixed(0)} % de los costos',
        ),
      );
    }
    if (acc > 0) conceptos.add(Concepto('accesorios', 'Accesorios (precio de lista)', 'Accesorios', acc, aplicar('accesorios', acc)));
    for (final x in ex.partidas) {
      conceptos.add(Concepto(x.clave, x.concepto, 'Extras', x.importe, aplicar(x.clave, x.importe), x.formula));
    }
    for (final x in ex.cubierta) {
      if (x.lista) continue; // precio de lista: va directo, sin margen
      conceptos.add(Concepto(x.clave, x.concepto, 'Cubierta', x.importe, aplicar(x.clave, x.importe), x.formula));
    }
    final costo = conceptos.fold(0.0, (a, c) => a + c.aplicado);
    return Cotizacion(
      p,
      d,
      r,
      ex,
      conceptos,
      Precio(
        costo: costo,
        cadena: p.cadena,
        ventaDirecta: ex.ventaDirectaCubierta + ex.ventaExtrasLista,
        descuento: p.descuento,
        tasaIva: p.tasaIva,
        pagos: m.pagos,
      ),
      p.piesLineales(m),
      [
        for (final x in p.muros) ...x.avisos(m),
        for (final x in p.closets) ...x.avisos(),
        ...p.avisosBarra(m),
        if (pulgInf > 0 && !p.zocloAuto && p.extras.zoclo == 'ninguno') 'No hay zoclo: activa el zoclo de aluminio en Extras.',
        if (p.muros.any((x) => x.puntas.any((pt) => pt.tipo == TipoPunta.hueco)) && d.paneles.isEmpty) 'Hay un hueco (refri) sin costados: agrega los paneles.',
      ],
    );
  }

  bool get vacia => conceptos.isEmpty && precio.ventaDirecta == 0;

  // Las tres cotizaciones que se entregan: muebles, cubierta y extras.
  /// Muebles: gabinetería, accesorios y extras de carpintería (costo × margen).
  double get precioMuebles => precio.precioCarpinteria;
  double get precioCubierta => extras.ventaDirectaCubierta;
  double get precioExtrasLista => extras.ventaExtrasLista;
  double get costo => precio.costo;
  double? get costoPorPie => piesLineales > 0 ? costo / piesLineales : null;
}

/// Paquetes de inicio del precotizador anterior, traducidos a líneas del Excel.
class Paquete {
  final String id, nombre, descripcion;
  final Acabado acabado;
  final Acabado? superiores;
  final String cierre;
  final String cubierta;
  final String zoclo;
  const Paquete(this.id, this.nombre, this.descripcion, this.acabado, this.superiores, this.cierre, this.cubierta, this.zoclo);
}

bool esBlanco(Acabado a) => a.linea == 'Melam. Blanca' || RegExp(r'\b(Blanc[ao]|White)\b').hasMatch(a.color);

/// Blanco para gabinetes: melamina blanca o MDF, con el blanco más económico de cada línea.
List<(String, Acabado)> blancos(Modelo m) {
  final out = <(String, Acabado)>[];
  for (final (nombre, linea, marca, color) in const [
    ('Blanco melamina', 'Melam. Blanca', 'BestBoard', 'Blanca de 3/4"'),
    ('Blanco brillante', 'MDF HG', 'GIZIR', '6010 White de 3/4"'),
    ('Blanco mate', 'MDF SM', 'GIZIR', 'S010 Super Matte White de 3/4"'),
  ]) {
    final mk = m.linea(linea)?.marcas.where((x) => x.nombre == marca && x.colores.contains(color)).firstOrNull;
    if (mk != null) out.add((nombre, Acabado(linea: linea, marca: marca, color: color)));
  }
  return out;
}

List<Paquete> paquetes(Modelo m) {
  Acabado? ac(String linea, String marca, {String jal = 'Ninguna', String modelo = ''}) {
    final l = m.linea(linea);
    if (l == null) return null;
    final mk = l.marcas.where((x) => x.nombre == marca && x.colores.isNotEmpty);
    final marcaSel = mk.isNotEmpty ? mk.first : l.marcas.firstWhere((x) => x.colores.isNotEmpty);
    return Acabado(linea: l.nombre, marca: marcaSel.nombre, color: marcaSel.colores.first, jaladera: jal, modeloJaladera: modelo);
  }

  final hh = m.jaladerasHandyHome.isNotEmpty ? m.jaladerasHandyHome.first : '';
  final integ = m.jaladerasIntegradas.isNotEmpty ? m.jaladerasIntegradas.first : '';
  final out = <Paquete>[];
  final oro = ac('Melam. Text.', 'ARAUCO', jal: 'HandyHome', modelo: hh);
  final blanco = ac('Melam. Blanca', 'BestBoard', jal: 'HandyHome', modelo: hh);
  if (oro != null) out.add(Paquete('oro', 'Oro', 'Arauco abajo, blanco arriba, formaica, cierre sencillo', oro, blanco, 'Estándar', 'formaica', 'formaica'));
  final plat = ac('Melam. Text.', 'Vesto', jal: 'Integrada', modelo: integ);
  if (plat != null) {
    out.add(Paquete('platino', 'Platino', 'Vesto, jaladera integrada, superficie sólida, cierre lento', plat, null, 'Lento', 'solidaBlanca', 'aluminio'));
  }
  final diam = ac('MDF HG', 'GIZIR');
  if (diam != null) out.add(Paquete('diamante', 'Diamante', 'MDF Gizir, push, cuarzo de color, cierre lento', diam, null, 'Lento', 'cuarzoColor', 'aluminio'));
  return out;
}

void aplicarPaquete(Modelo m, Proyecto p, Paquete k) {
  p.paquete = k.id;
  p.acabado = k.acabado.copia();
  p.acabadoSuperiores = k.superiores?.copia();
  for (final t in p.tramos) {
    if (t.tipo != TipoTramo.panel) t.cierre = k.cierre;
    t.acabado = (t.tipo == TipoTramo.superior && k.superiores != null) ? k.superiores!.copia() : null;
  }
  for (final x in p.muros) {
    x.cierre = k.cierre;
    x.acabadoSuperior = k.superiores?.copia();
  }
  for (final x in p.closets) {
    x.cierre = k.cierre;
  }
  p.cubierta.tipo = k.cubierta;
  final pi = p.piesInferiores(m);
  if (p.cubierta.tramos.isEmpty && pi > 0) {
    p.cubierta.tramos.add(TramoCubierta(nombre: 'Principal', largo: double.parse(pi.toStringAsFixed(2))));
  }
  // El zoclo ahora es el de aluminio del Excel, dentro de la gabinetería.
  p.extras.zoclo = 'ninguno';
  p.zocloAuto = true;
}
