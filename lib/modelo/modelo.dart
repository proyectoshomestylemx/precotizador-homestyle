// Modelo de datos del precotizador.
//
// Todo lo que cambia con el tiempo (precios, catálogo, sueldos, ciudades,
// reglas de operación) vive en un archivo JSON versionado (assets/modelo.json).
// Ese archivo se genera desde el Excel con herramientas/extraer_modelo.py y se
// puede importar en la app sin reinstalarla.

class PrecioMaterial {
  final String nombre;
  final double pie2;
  final String um;
  final double cant;
  final double min;
  final double max;

  PrecioMaterial.fromJson(Map<String, dynamic> j)
    : nombre = j['nombre'] as String,
      pie2 = _d(j['pie2']),
      um = (j['um'] ?? '').toString(),
      cant = _d(j['cant']) == 0 ? 1 : _d(j['cant']),
      min = _d(j['min']),
      max = _d(j['max']);

  /// Otro material que comparte el precio de [p].
  PrecioMaterial.comparte(PrecioMaterial p, this.nombre) : pie2 = p.pie2, um = p.um, cant = p.cant, min = p.min, max = p.max;
}

class Marca {
  final String nombre;
  final List<String> colores;
  Marca(this.nombre, this.colores);
}

class Linea {
  final String codigo;
  final String nombre;
  final String tipoPrecio;
  final List<Marca> marcas;
  Linea(this.codigo, this.nombre, this.tipoPrecio, this.marcas);
}

class Ciudad {
  final String nombre;
  final double km, viaticos, hospedaje, casetas;
  Ciudad.fromJson(Map<String, dynamic> j)
    : nombre = j['nombre'] as String,
      km = _d(j['km']),
      viaticos = _d(j['viaticos']),
      hospedaje = _d(j['hospedaje']),
      casetas = _d(j['casetas']);
}

class Unidad {
  final String nombre;
  final double rendimiento;
  Unidad.fromJson(Map<String, dynamic> j) : nombre = j['nombre'] as String, rendimiento = _d(j['rendimiento']);
}

class Empleado {
  final String nombre, departamento;
  final double semanal;
  Empleado.fromJson(Map<String, dynamic> j)
    : nombre = (j['nombre'] ?? '') as String,
      departamento = (j['departamento'] ?? '') as String,
      semanal = _d(j['semanal']);
  double get porHora => semanal / 48;
}

class AccesorioVenta {
  final String tipo, modelo;
  final double precio;
  AccesorioVenta.fromJson(Map<String, dynamic> j) : tipo = j['tipo'] as String, modelo = j['modelo'] as String, precio = _d(j['precio']);
}

class TipoPrecio {
  final String nombre;
  final double markup;
  TipoPrecio(this.nombre, this.markup);
}

/// Una pieza del catálogo (hoja BDD del Excel): gabinete, panel, complemento o accesorio.
class Pieza {
  final Map<String, dynamic> _j;
  Pieza(this._j);
  Map<String, dynamic> toJson() => Map<String, dynamic>.from(_j);
  int get clave => (_j['clave'] as num).toInt();
  String get codigo => _j['codigo'] as String;
  String get descripcion => _j['descripcion'] as String;
  String get tipo => _j['tipo'] as String;
  String get grupo => _j['grupo'] as String;
  double get ancho => n('B');
  double get alto => n('H');
  double get fondo => n('P');
  double n(String k) => _d(_j[k]);
}

class Modelo {
  final Map<String, dynamic> raw;
  final String version;
  final String fecha;
  final Map<String, dynamic> fuente;
  final Map<String, double> op;
  final Map<String, String> refs;
  final Map<String, PrecioMaterial> precios;
  final List<Linea> lineas;
  final Map<String, String> chapacintas;
  final List<String> jaladerasIntegradas;
  final List<String> jaladerasHandyHome;
  final List<Ciudad> ciudades;
  final List<Unidad> unidades;
  final List<Empleado> sueldos;
  final List<AccesorioVenta> accesoriosVenta;
  final List<Pieza> catalogo;
  final Map<int, Pieza> porClave;
  final List<TipoPrecio> tiposPrecio;
  final List<double> iva;
  final double ivaDefault;
  final double comision;
  final List<double> pagos;
  final int vigenciaDias;

  /// Tarifas de partidas que el Excel no calcula (cubierta, backsplash, etc.).
  Map<String, dynamic> get extras => (raw['extras'] as Map?)?.cast<String, dynamic>() ?? const {};
  double extra(String ruta, [double def = 0]) {
    dynamic v = extras;
    for (final k in ruta.split('.')) {
      if (v is Map && v.containsKey(k)) {
        v = v[k];
      } else {
        return def;
      }
    }
    return _d(v);
  }

  List<Map<String, dynamic>> extraLista(String k) => ((extras[k] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  Modelo._(
    this.raw,
    this.version,
    this.fecha,
    this.fuente,
    this.op,
    this.refs,
    this.precios,
    this.lineas,
    this.chapacintas,
    this.jaladerasIntegradas,
    this.jaladerasHandyHome,
    this.ciudades,
    this.unidades,
    this.sueldos,
    this.accesoriosVenta,
    this.catalogo,
    this.porClave,
    this.tiposPrecio,
    this.iva,
    this.ivaDefault,
    this.comision,
    this.pagos,
    this.vigenciaDias,
  );

  static const golaBase = 'Gola Tipo C Negra';

  /// Gola hecha de la misma melamina, sin perfil metálico.
  static const golaMelamina = 'Gola de melamina';

  factory Modelo.fromJson(Map<String, dynamic> j) {
    final precios = <String, PrecioMaterial>{};
    for (final p in (j['precios'] as List)) {
      final pm = PrecioMaterial.fromJson(p as Map<String, dynamic>);
      // Igual que BUSCARV/COINCIDIR en Excel: se queda la primera coincidencia.
      precios.putIfAbsent(pm.nombre, () => pm);
    }
    // La gola de melamina no viene en el Excel: comparte el precio de la Gola Tipo C Negra.
    final integradas = ((j['jaladeras'] as Map)['Integrada'] as List).map((e) => e.toString()).toList();
    final gola = precios['Jaladera Integrada $golaBase'];
    if (gola != null) precios['Jaladera Integrada $golaMelamina'] = PrecioMaterial.comparte(gola, 'Jaladera Integrada $golaMelamina');
    if (integradas.contains(golaBase) && !integradas.contains(golaMelamina)) integradas.insert(integradas.indexOf(golaBase) + 1, golaMelamina);
    final lineas = <Linea>[];
    for (final l in (j['lineas'] as List)) {
      final marcas = <Marca>[];
      final ms = (l['marcas'] as List);
      // En el Excel, la línea Formaica no tiene marcas: lista los colores directamente.
      if (ms.isNotEmpty && ms.every((m) => (m['colores'] as List).isEmpty)) {
        marcas.add(Marca('Formaica', ms.map((m) => m['nombre'].toString()).toSet().toList()));
      } else {
        for (final m in ms) {
          marcas.add(Marca(m['nombre'].toString(), (m['colores'] as List).map((e) => e.toString()).toSet().toList()));
        }
      }
      lineas.add(Linea(l['codigo'], l['nombre'], l['tipoPrecio'], marcas));
    }
    final cat = (j['catalogo'] as List).map((e) => Pieza(e as Map<String, dynamic>)).toList();
    final com = j['comercial'] as Map<String, dynamic>;
    return Modelo._(
      j,
      j['version'].toString(),
      j['fecha'].toString(),
      (j['fuente'] as Map).cast<String, dynamic>(),
      (j['operacion'] as Map).map((k, v) => MapEntry(k as String, _d(v))),
      (j['refs'] as Map).map((k, v) => MapEntry(k as String, v.toString())),
      precios,
      lineas,
      (j['chapacintas'] as Map).map((k, v) => MapEntry(k as String, v.toString())),
      integradas,
      ((j['jaladeras'] as Map)['HandyHome'] as List).map((e) => e.toString()).toList(),
      (j['ciudades'] as List).map((e) => Ciudad.fromJson(e)).toList(),
      (j['unidades'] as List).map((e) => Unidad.fromJson(e)).toList(),
      (j['sueldos'] as List).map((e) => Empleado.fromJson(e)).toList(),
      (j['accesoriosVenta'] as List).map((e) => AccesorioVenta.fromJson(e)).toList(),
      cat,
      {for (final p in cat) p.clave: p},
      (com['tiposPrecio'] as List).map((e) => TipoPrecio(e['nombre'], _d(e['markup']))).toList(),
      (com['iva'] as List).map(_d).toList(),
      _d(com['ivaDefault']),
      _d(com['comision']),
      (com['pagos'] as List).map(_d).toList(),
      (com['vigenciaDias'] as num).toInt(),
    );
  }

  /// Precio que usa el Excel: columna S de PPP (precio más bajo + fluctuación).
  double precio(String? nombre) => nombre == null ? 0 : (precios[nombre]?.min ?? 0);
  double ref(String k) => precio(refs[k]);
  PrecioMaterial? item(String k) => precios[refs[k]];
  Linea? linea(String nombre) {
    for (final l in lineas) {
      if (l.nombre == nombre) return l;
    }
    return null;
  }

  Ciudad ciudad(String n) => ciudades.firstWhere((c) => c.nombre == n, orElse: () => ciudades.first);
  Unidad unidad(String n) => unidades.firstWhere((u) => u.nombre == n, orElse: () => unidades.first);

  /// Líneas que tienen al menos un color con precio (las demás no se pueden cotizar).
  List<Linea> get lineasCotizables => lineas.where((l) => l.marcas.any((m) => m.colores.isNotEmpty)).toList();
}

double _d(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}
