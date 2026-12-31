// Textos del PDF del cliente, como los de las cotizaciones de HomeStyle: colores,
// jaladeras, cierre, lo que incluye y lo que no. Sin medidas ni códigos.

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/closet.dart';
import '../motor/muros.dart';
import '../motor/tramos.dart';
import 'proyecto.dart';

/// "a, b y c".
String enLista(List<String> x, [String y = 'y']) {
  if (x.length < 2) return x.join();
  // "e isla", no "y isla".
  final con = y == 'y' && RegExp('^h?i', caseSensitive: false).hasMatch(x.last) ? 'e' : y;
  return '${x.sublist(0, x.length - 1).join(', ')} $con ${x.last}';
}

final _espesor = RegExp(r'\s+de\s+([\d/]+)"\s*$');

/// 'Monarca de 3/4"' → 'Monarca'; '6010 White de 3/4"' → 'White'.
String colorCliente(Acabado a) =>
    a.color.replaceFirst(_espesor, '').replaceFirst(RegExp(r'^[A-Z]?\d{3,4}\s+(?=\D)'), '').replaceAll(RegExp(r'\s+'), ' ').trim();

String _grueso(Acabado a) {
  final e = _espesor.firstMatch(a.color)?.group(1) ?? '3/4';
  return '${e == '3/4' ? '¾' : e}” de espesor';
}

String materialCliente(Acabado a) => a.linea.startsWith('Melam')
    ? 'Melamina'
    : a.linea.startsWith('MDF')
    ? 'MDF'
    : a.linea;

String acabadoCliente(Acabado a) => a.linea == 'MDF HG'
    ? ' en alto brillo'
    : a.linea == 'MDF SM'
    ? ' en acabado mate'
    : '';

bool _mismoColor(Acabado a, Acabado b) => a.linea == b.linea && colorCliente(a) == colorCliente(b);

/// Cómo se le dice al producto en el PDF.
String productoCliente(Proyecto p) => switch (p.producto) {
  'C. Entretenimiento' => 'Mueble de TV',
  'Otros' => 'Muebles a la medida',
  _ => p.producto,
};

/// "Muebles de cocina en “L” con barra e isla".
String _queEs(Proyecto p) {
  final esquinas = p.muros.fold(0, (a, x) => a + x.esquineros);
  final forma = esquinas == 1 ? ' en “L”' : (esquinas == 2 ? ' en “U”' : '');
  final formasCloset = {
    for (final x in p.closets)
      if (x.forma != 'lineal') x.forma,
  };
  final base = switch (p.producto) {
    'Cocina' => 'Muebles de cocina$forma',
    'Closet' =>
      '${p.closets.length > 1 ? 'Closets' : 'Closet'}${formasCloset.length != 1 ? '' : (formasCloset.first == '4' ? ' de cuatro paredes' : ' en “${formasCloset.first}”')}',
    'Mueble' => 'Mueble a la medida',
    _ => productoCliente(p),
  };
  final con = [
    if (p.muros.any((x) => x.barra != null && x.barra!.largo > 0)) 'barra',
    if (p.muros.any((x) => x.puntas.any((y) => y.tipo == TipoPunta.torre))) 'torre de alacena',
    ..._piezasSueltas(p),
  ];
  return con.isEmpty ? base : '$base con ${enLista(con)}';
}

/// Islas, torres y cajas a medida, contadas por nombre: "isla", "2 cajoneras".
List<String> _piezasSueltas(Proyecto p) {
  final cuenta = <String, double>{};
  for (final t in p.tramos) {
    final n = switch (t.tipo) {
      TipoTramo.isla => 'isla',
      TipoTramo.refri => 'torre de refrigerador',
      TipoTramo.especial || TipoTramo.torre =>
        (t.nombre.isEmpty ? t.tipo.titulo : t.nombre)
            .replaceAll('(copia)', '')
            .replaceAll(RegExp(r'\s*\(.*?\)'), '')
            .replaceFirst(RegExp(r'\s+\d+\s*$'), '')
            .trim(),
      _ => '',
    };
    if (n.isEmpty) continue;
    final k = n[0].toLowerCase() + n.substring(1);
    cuenta[k] = (cuenta[k] ?? 0) + (t.tipo == TipoTramo.isla ? 1 : t.cant);
  }
  return [for (final e in cuenta.entries) e.value > 1 ? '${e.value.round()} ${_plural(e.key)}' : e.key];
}

/// Plural de "torre de alacena" o "mueble bajo": cambia hasta el primer "de" o "a".
String _plural(String s) {
  var fin = false;
  return s
      .split(' ')
      .map((x) {
        if (fin || const {'de', 'a', 'para', 'con'}.contains(x)) {
          fin = true;
          return x;
        }
        if (x.endsWith('s')) return x;
        return RegExp(r'[aeiouáéó]$').hasMatch(x) ? '${x}s' : '${x}es';
      })
      .join(' ');
}

/// "Melamina Exterior Teka Ártico ¾” de espesor", con los colores de arriba, barra e isla si cambian.
String _exterior(Proyecto p) {
  final a = p.acabado;
  final conInferiores = p.muros.any((x) => x.inferiores) || p.tramos.any((t) => t.tipo == TipoTramo.inferior);
  final superiores = [
    for (final x in p.muros.where((x) => x.superiores)) x.acabadoSuperior ?? a,
    for (final t in p.tramos.where((t) => t.tipo == TipoTramo.superior)) t.acabado ?? a,
  ];
  final sup = superiores.where((x) => !_mismoColor(x, a)).firstOrNull;
  // Todos los de arriba en otro color y nada abajo: ese es el color del proyecto.
  final base = !conInferiores && p.tramos.isEmpty && sup != null && superiores.every((x) => _mismoColor(x, sup)) ? sup : a;
  final otros = <(String, Acabado)>[
    if (sup != null && !identical(base, sup)) ('superiores', sup),
    for (final x in p.muros)
      if (x.barra?.acabado != null) ('barra', x.barra!.acabado!),
    for (final t in p.tramos.where((t) => t.tipo == TipoTramo.isla && t.acabado != null)) ('isla', t.acabado!),
  ].where((x) => !_mismoColor(x.$2, base)).toList();
  final vistos = <String>{};
  final cambios = [
    for (final (donde, x) in otros)
      if (vistos.add('$donde|${x.linea}|${colorCliente(x)}'))
        '$donde en ${materialCliente(x) == materialCliente(base) ? '' : '${materialCliente(x)} '}${colorCliente(x)}${x.linea == base.linea ? '' : acabadoCliente(x)}',
  ];
  return '${materialCliente(base)} Exterior ${colorCliente(base)}${acabadoCliente(base)} ${_grueso(base)}${cambios.isEmpty ? '' : ' (${enLista(cambios)})'}';
}

String _jaladera(Acabado a) => switch (a.jaladera) {
  'Ninguna' => 'sistema push to open',
  'Integrada' when a.modeloJaladera == Modelo.golaMelamina => 'gola de melamina',
  'Integrada' =>
    a.modeloJaladera.startsWith('Gola')
        ? 'sistema gola${a.modeloJaladera.toLowerCase().contains('negr') ? ' negro' : ''}'
        : 'jaladera integrada ${a.modeloJaladera.replaceFirst('Tipo', 'tipo').replaceFirst('Negra', 'negra').replaceFirst('Aluminio', 'aluminio').replaceFirst('Champagne', 'champagne')}'
              .trim(),
  _ => 'jaladera ${a.modeloJaladera}'.trim(),
};

/// Descripción de los muebles que arma la app. Se puede cambiar a mano en cada cotización.
String descripcionAutomatica(Modelo m, Cotizacion cot) {
  final p = cot.proyecto;
  final gabs = cot.desglose.gabinetes;
  final que = _queEs(p);
  final frases = <String>['$que${que.contains(' con ') ? ',' : ''} con ${_exterior(p)}'];
  Pieza? pieza(LineaGabinete g) => g.pieza ?? m.porClave[g.clave];

  if (gabs.isNotEmpty) {
    if (gabs.every((g) => !g.interiorColor)) {
      frases.add('Melamina Interior en color Blanco 5/8” de espesor');
    } else if (gabs.every((g) => g.interiorColor)) {
      frases.add('interior del mismo color');
    }
    final conFrente = gabs.where((g) => g.frente != 'Ninguna').toList();
    final bisagras = conFrente.where((g) => g.cierre != 'Ninguno' && const ['bisagras', 'bisEasy', 'bisDiag'].any((k) => (pieza(g)?.n(k) ?? 0) > 0)).toList();
    final hayInf = p.muros.any((x) => x.inferiores);
    final haySup = p.muros.any((x) => x.superiores);
    final cuales = hayInf && haySup ? 'muebles superiores e inferiores' : (hayInf ? 'muebles inferiores' : (haySup ? 'muebles superiores' : 'muebles'));
    final herrajes = [
      ...{for (final g in conFrente) _jaladera(g.acabado)}.toList()..sort(),
      if (bisagras.isNotEmpty)
        'bisagras${p.sistemaBisagras == 'BLUM' ? ' BLUM' : ''}${bisagras.any((g) => g.cierre == 'Lento') ? ' en cierre lento' : ' en cierre sencillo'}',
    ];
    if (herrajes.isNotEmpty) frases.add('$cuales con ${enLista(herrajes)}');
    if (p.muros.any((x) => x.superiores && x.vistaTecho) || p.closets.any((x) => x.conVista)) frases.add('con vista al techo');
    if (p.closets.isNotEmpty && p.closets.every((x) => !x.conFondo)) frases.add('sin fondo');
  }

  final incluye = _incluye(m, cot);
  return '${frases.join(', ')}.${incluye.isEmpty ? '' : ' Incluye ${enLista(incluye)}.'}';
}

List<String> _incluye(Modelo m, Cotizacion cot) {
  final p = cot.proyecto;
  final tipos = {
    for (final x in p.closets)
      for (final l in x.lados.values)
        for (final y in l.muebles)
          if (y.ancho > 0) y.tipo,
  };
  final cajones =
      p.muros.any((x) => (x.inferiores && x.cajoneras > 0) || (x.barra?.cajoneras ?? 0) > 0 && x.barra!.cabeEquipo) ||
      p.tramos.any((t) => t.cajoneras > 0 && (t.tipo == TipoTramo.isla || t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.especial)) ||
      tipos.contains(TipoMuebleCloset.cajones);
  double mensulas = 0, repisas = 0;
  // Las de los muros y las sueltas; las que la app pone dentro de un clóset no se cuentan.
  for (final t in [for (final x in p.muros) ...x.tramos(m), ...p.tramos].where((t) => t.tipo == TipoTramo.repisa)) {
    t.esMensula ? mensulas += t.cant : repisas += t.cant;
  }
  for (final x in p.extras.complementos.where((x) => x.ancho > 0 && x.fondo > 0)) {
    x.tipo == 'mensula' ? mensulas += x.cant : repisas += x.cant;
  }
  String n(double v, String uno) => '${v.round()} $uno${v.round() == 1 ? '' : 's'}';
  final claves = {for (final x in cot.extras.partidas) x.clave};
  final cubierta = m.extraLista('cubiertas').where((x) => x['id'] == p.cubierta.tipo).map((x) => x['nombre'] as String).firstOrNull;
  return [
    if (tipos.contains(TipoMuebleCloset.colgar) || tipos.contains(TipoMuebleCloset.colgarDoble)) 'tubos para colgar',
    if (tipos.contains(TipoMuebleCloset.entrepanos)) 'entrepaños',
    if (cajones) 'cajones',
    if (p.closets.any((x) => x.tieneMaletero)) 'maleteros',
    if (tipos.contains(TipoMuebleCloset.tocador)) 'área de tocador',
    if (mensulas > 0) n(mensulas, 'ménsula'),
    if (repisas > 0) n(repisas, 'repisa'),
    // La cubierta a costo de proveedor va dentro del precio de los muebles.
    if (cot.precioCubierta == 0 && cot.extras.costoCubierta > 0 && cubierta != null) 'cubierta de ${nombreCubierta(cubierta)}',
    if (claves.contains('backsplash')) 'backsplash',
    if (claves.contains('lambrin')) 'lambrín',
    if (claves.contains('iluminacion')) 'iluminación LED',
    for (final x in {for (final a in p.accesorios) a.tipo.toLowerCase()}) x,
  ];
}

/// 'Formaica blanca 25″' → 'Formaica blanca'.
String nombreCubierta(String s) => s.replaceFirst(RegExp(r'\s+\d+\s*[″"]$'), '');

/// Lo que el cliente podría esperar y no está cotizado.
String noIncluyeAutomatico(Modelo m, Cotizacion cot) {
  final p = cot.proyecto;
  final lista = [for (final x in cot.extras.lista) x.concepto.toLowerCase()];
  bool enExtras(String s) => lista.any((x) => x.contains(s));
  bool accesorio(String s) => p.accesorios.any((a) => a.tipo.toLowerCase().contains(s));
  final barras = [for (final x in p.muros) x.barra].whereType<Barra>();
  final islas = p.tramos.where((t) => t.tipo == TipoTramo.isla || t.tipo == TipoTramo.inferior);
  final bases = p.muros.any((x) => x.inferiores) || islas.isNotEmpty;
  final conTarja = p.muros.any((x) => x.inferiores && x.tarja > 0) || barras.any((b) => b.cabeEquipo && b.tarja > 0) || islas.any((t) => t.tarja > 0);
  final tocador = p.closets.any((x) => x.tieneTocador);
  final luz = p.extras.iluminacionM > 0 || enExtras('ilumina') || enExtras('led');
  final x = <String>[
    if (bases && cot.precioCubierta == 0 && cot.extras.costoCubierta == 0 && !enExtras('cubierta')) 'cubierta',
    if (conTarja && !accesorio('tarja') && !enExtras('tarja')) 'tarja',
    if (conTarja && !accesorio('llave') && !enExtras('llave')) 'llave',
    if (p.producto == 'Cocina' && p.muros.isNotEmpty)
      p.accesorios.any((a) => const {'Campana', 'Parrilla'}.contains(a.tipo)) ? 'otros electrodomésticos' : 'electrodomésticos',
    if (p.producto == 'C. Entretenimiento') 'TV',
    if (tocador && !enExtras('espejo')) 'espejo',
    if (tocador && !luz) 'iluminación',
    if (!p.incluirInstalacion) 'instalación',
  ];
  return x.isEmpty ? '' : 'No incluye ${enLista(x, 'ni')}.';
}

String descripcionPdf(Modelo m, Cotizacion cot) => cot.proyecto.descripcion ?? descripcionAutomatica(m, cot);
String noIncluyePdf(Modelo m, Cotizacion cot) => cot.proyecto.noIncluye ?? noIncluyeAutomatico(m, cot);
