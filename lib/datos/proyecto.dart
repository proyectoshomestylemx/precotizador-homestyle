import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/tramos.dart';

class AccesorioElegido {
  String tipo;
  String modelo;
  double precio;
  double cant;
  AccesorioElegido(this.tipo, this.modelo, this.precio, [this.cant = 1]);
  Map<String, dynamic> toJson() => {'tipo': tipo, 'modelo': modelo, 'precio': precio, 'cant': cant};
  factory AccesorioElegido.fromJson(Map<String, dynamic> j) => AccesorioElegido(
      j['tipo'], j['modelo'], (j['precio'] as num).toDouble(), (j['cant'] as num? ?? 1).toDouble());
}

class Proyecto {
  String id;
  String nombre;
  String cliente;
  String producto;
  DateTime fecha;
  Acabado acabado;
  String ciudad;
  String unidad;
  String sistemaBisagras;
  bool incluirInstalacion;
  double? horasDiseno;
  List<Tramo> tramos;
  List<AccesorioElegido> accesorios;
  double margen; // 0.0 = 0 %
  double descuento;
  double tasaIva;

  Proyecto({
    required this.id,
    this.nombre = '',
    this.cliente = '',
    this.producto = 'Cocina',
    DateTime? fecha,
    required this.acabado,
    required this.ciudad,
    required this.unidad,
    this.sistemaBisagras = 'Estándar',
    this.incluirInstalacion = true,
    this.horasDiseno,
    List<Tramo>? tramos,
    List<AccesorioElegido>? accesorios,
    this.margen = 0,
    this.descuento = 0,
    this.tasaIva = 0.08,
  })  : fecha = fecha ?? DateTime.now(),
        tramos = tramos ?? [],
        accesorios = accesorios ?? [];

  factory Proyecto.nuevo(Modelo m) {
    final l = m.linea('Melam. Text.') ?? m.lineasCotizables.first;
    final mk = l.marcas.firstWhere((x) => x.colores.isNotEmpty);
    return Proyecto(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      acabado: Acabado(linea: l.nombre, marca: mk.nombre, color: mk.colores.first),
      ciudad: m.ciudades.first.nombre,
      unidad: m.unidades.length > 2 ? m.unidades[2].nombre : m.unidades.first.nombre,
      tasaIva: m.ivaDefault,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'cliente': cliente,
        'producto': producto,
        'fecha': fecha.toIso8601String(),
        'acabado': acabado.toJson(),
        'ciudad': ciudad,
        'unidad': unidad,
        'sistemaBisagras': sistemaBisagras,
        'incluirInstalacion': incluirInstalacion,
        'horasDiseno': horasDiseno,
        'tramos': tramos.map((t) => t.toJson()).toList(),
        'accesorios': accesorios.map((a) => a.toJson()).toList(),
        'margen': margen,
        'descuento': descuento,
        'tasaIva': tasaIva,
      };

  factory Proyecto.fromJson(Map<String, dynamic> j) => Proyecto(
        id: j['id'],
        nombre: j['nombre'] ?? '',
        cliente: j['cliente'] ?? '',
        producto: j['producto'] ?? 'Cocina',
        fecha: DateTime.tryParse(j['fecha'] ?? '') ?? DateTime.now(),
        acabado: Acabado.fromJson(j['acabado']),
        ciudad: j['ciudad'],
        unidad: j['unidad'],
        sistemaBisagras: j['sistemaBisagras'] ?? 'Estándar',
        incluirInstalacion: j['incluirInstalacion'] ?? true,
        horasDiseno: (j['horasDiseno'] as num?)?.toDouble(),
        tramos: ((j['tramos'] ?? []) as List).map((e) => Tramo.fromJson(e)).toList(),
        accesorios: ((j['accesorios'] ?? []) as List).map((e) => AccesorioElegido.fromJson(e)).toList(),
        margen: (j['margen'] as num?)?.toDouble() ?? 0,
        descuento: (j['descuento'] as num?)?.toDouble() ?? 0,
        tasaIva: (j['tasaIva'] as num?)?.toDouble() ?? 0.08,
      );

  /// Pies lineales de referencia: el mayor entre inferiores+isla y superiores.
  double get piesLineales {
    double inf = 0, sup = 0;
    for (final t in tramos) {
      if (t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.isla) inf += t.largoPies;
      if (t.tipo == TipoTramo.superior) sup += t.largoPies;
    }
    return inf > sup ? inf : sup;
  }
}

class Cotizacion {
  final Proyecto proyecto;
  final Desglose desglose;
  final ResultadoCalculo resultado;
  final Precio precio;
  Cotizacion(this.proyecto, this.desglose, this.resultado, this.precio);

  factory Cotizacion.calcular(Modelo m, Proyecto p) {
    final d = Despiece(m).desglosar(p.tramos, p.acabado);
    final acc = p.accesorios.fold(0.0, (a, x) => a + x.precio * x.cant);
    final r = Motor(m).calcular(
      gabinetes: d.gabinetes,
      paneles: d.paneles,
      accesoriosVenta: acc,
      ajustes: Ajustes(
        ciudad: p.ciudad,
        unidad: p.unidad,
        sistemaBisagras: p.sistemaBisagras,
        horasDiseno: p.horasDiseno,
        incluirInstalacion: p.incluirInstalacion,
      ),
    );
    final hayPiezas = d.gabinetes.isNotEmpty || d.paneles.isNotEmpty || acc > 0;
    final costo = hayPiezas ? r.costoTotal : 0.0;
    return Cotizacion(
      p,
      d,
      r,
      Precio(costo: costo, margen: p.margen, descuento: p.descuento, tasaIva: p.tasaIva, pagos: m.pagos),
    );
  }

  bool get vacia => desglose.gabinetes.isEmpty && desglose.paneles.isEmpty && proyecto.accesorios.isEmpty;
  double get costo => precio.costo;
  double? get costoPorPie => proyecto.piesLineales > 0 ? costo / proyecto.piesLineales : null;
}
