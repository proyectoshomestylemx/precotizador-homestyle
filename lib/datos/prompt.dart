// Texto para pedirle una imagen del proyecto a un generador (ChatGPT, Gemini, etc.).
// Lleva distribución, medidas y acabados. No lleva precios ni datos del cliente.

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/closet.dart';
import '../motor/muros.dart';
import '../motor/planta.dart';
import '../motor/tramos.dart';
import 'descripcion.dart';
import 'proyecto.dart';

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
String _may(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _color(Acabado a) => '${materialCliente(a).toLowerCase()} color ${colorCliente(a)} (${a.marca})${acabadoCliente(a)}';

String _jaladera(Acabado a) => switch (a.jaladera) {
  'Ninguna' => 'sin jaladeras a la vista, frentes lisos que abren con un empujón (push to open)',
  'Integrada' when a.modeloJaladera == Modelo.golaMelamina => 'sin jaladeras; canal horizontal corrido (gola) del mismo material entre los frentes',
  'Integrada' when a.modeloJaladera.startsWith('Gola') =>
    'sin jaladeras; canal horizontal corrido (gola) ${a.modeloJaladera.toLowerCase().contains('negr') ? 'negro' : 'de aluminio'} entre los frentes',
  'Integrada' => 'jaladera integrada en el canto del frente, modelo ${a.modeloJaladera}',
  _ => 'jaladera ${a.modeloJaladera}'.trim(),
};

/// Dónde queda un muro para quien mira de frente al del fondo.
String lugarMuro(MuroPlanta x) => !x.unido && x.grupo > 0
    ? 'aparte'
    : const ['al fondo, de frente a la cámara', 'a la derecha', 'de frente al muro del fondo, detrás de la cámara', 'a la izquierda'][x.rumbo];

String _fila(List<Colocada> xs, String Function(Colocada) texto) => xs.map(texto).join('; ');

String _barra(Barra b) {
  final forma = switch (b.forma) {
    FormaBarra.peninsula => 'sale de la pared hacia el cuarto como península',
    FormaBarra.vuelta => 'sale de la pared y da vuelta frente al muro (la vuelta mide ${_n(b.largoVuelta)}″)',
    FormaBarra.recta => 'sigue derecho donde termina la pared',
    FormaBarra.pegada => 'va pegada a lo largo de la pared',
  };
  return 'Barra en la punta ${b.derecha ? 'derecha' : 'izquierda'}: $forma, mide ${_n(b.largo)}″ de largo y ${_n(b.fondo)}″ de fondo'
      '${_equipo(b.cabeEquipo ? b.tarja : 0, b.cabeEquipo ? b.parrilla : 0, b.cabeEquipo ? b.cajoneras : 0)}'
      '${_bancos(b.segundoNivel, b.altoNivel, b.fondoNivel, b.forma == FormaBarra.pegada ? 0 : b.vuelo)}'
      '${b.acabado == null ? '' : '; en ${_color(b.acabado!)}'}';
}

String _equipo(int tarja, int parrilla, int cajoneras) => [
  if (tarja > 0) ', con tarja',
  if (parrilla > 0) ', con parrilla de $parrilla″',
  if (cajoneras > 0) ', con $cajoneras cajonera${cajoneras > 1 ? 's' : ''}',
].join();

String _bancos(bool nivel, double alto, double fondo, double vuelo) => nivel
    ? '; desayunador ${_n(alto)}″ más alto que la cubierta, de ${_n(fondo)}″ de fondo, con bancos altos'
    : (vuelo >= 8 ? '; la cubierta vuela ${_n(vuelo)}″ del lado de los bancos' : '');

List<String> _muro(Modelo m, MuroPlanta y) {
  final x = y.muro;
  String torre(Punta p) {
    final z = m.porClave[p.clave];
    return z == null ? ' de ${_n(p.alto)}″ de alto y ${_n(p.fondo)}″ de fondo' : ' de ${_n(z.alto)}″ de alto y ${_n(z.fondo)}″ de fondo';
  }

  String abajo(Colocada c) {
    final w = '${_n(c.ancho)}″';
    if (c.dePunta) {
      final p = c.ini < 1 ? x.izquierda : x.derecha;
      return switch (c.clase) {
        'esquinero' => 'esquinero de $w',
        'esquina' => 'esquina con el otro muro',
        'torre' => 'torre alta de $w de ancho,${torre(p)}',
        'barra' => 'la barra',
        _ => p.refri ? 'refrigerador en un hueco de $w' : 'hueco libre de $w',
      };
    }
    return switch (c.clave) {
      'tarja' => 'gabinete con tarja y llave de $w',
      'cajoneras' =>
        '${x.cajoneras > 1 ? '${x.cajoneras} cajoneras, $w en total,' : 'cajonera de $w'} con ${x.cajones} cajones${x.cajoneras > 1 ? ' cada una' : ''}',
      'estufa' => x.estufa == 'parrilla' ? 'parrilla empotrada en la cubierta, de $w' : 'estufa de piso de $w',
      'hueco' => 'hueco sin mueble de $w',
      _ when c.clase == 'inferior' && c.ancho <= 3 => 'tira de ajuste lisa de $w',
      _ => c.clase == 'inferior' ? 'gabinetes con puertas, $w' : 'pared libre, sin gabinetes, $w',
    };
  }

  String arriba(Colocada c) {
    final w = '${_n(c.ancho)}″';
    return switch (c.clase) {
      'superior' when c.dePunta => 'gabinete sobre el refrigerador, $w',
      'superior' when c.ancho <= 3 => 'tira de ajuste lisa de $w',
      'superior' => 'gabinetes con puertas, $w',
      'esquinero' => 'esquinero de $w',
      'esquina' => 'esquina con el otro muro',
      'torre' => 'la misma torre, que llega hasta arriba',
      'repisa' => 'en lugar de gabinetes, ${x.repisas[int.parse(c.clave.substring(6))].texto}',
      _ =>
        c.clave == 'sinSuperior' && (y.geo.abajo.any((z) => z.clave == 'estufa' && z.ini < c.fin && z.fin > c.ini))
            ? 'espacio libre para campana, $w'
            : 'pared libre, $w',
    };
  }

  final hayArriba = y.geo.arriba.any((c) => const {'superior', 'esquinero', 'repisa'}.contains(c.clase));
  final otras = [
    for (final r in x.repisas)
      if (!r.enLugarDeSuperiores && r.cant > 0 && r.ancho > 0) r.texto,
  ];
  return [
    '${x.nombre} (${lugarMuro(y)}), ${_n(x.largo)}″ de largo:',
    '- Abajo: ${_fila(y.geo.abajo, abajo)}.${x.inferiores ? ' Fondo de ${_n(x.fondoInferior)}″.' : ''}',
    if (hayArriba)
      '- Arriba: ${_fila(y.geo.arriba, arriba)}.${x.superiores ? ' Gabinetes de ${_n(x.altoSuperior)}″ de alto y ${_n(x.fondoSuperior)}″ de fondo, desde 54″ del piso${x.vistaTecho ? ', con una vista arriba que los remata hasta el techo' : ''}.' : ''}'
    else
      '- Arriba: sin gabinetes.',
    if (otras.isNotEmpty) '- Además: ${enLista(otras)}.',
    if (x.barra != null && x.barra!.largo > 0) '- ${_barra(x.barra!)}.',
  ];
}

List<String> _closet(Closet x) => [
  '${x.nombre}, ${x.tituloForma}: ${x.textoAlturas}, de ${_n(x.fondo)}″ de fondo.',
  if (x.porPared)
    '- De piso a techo, ${_n(x.altoPared)}″: zoclo de ${_n(Closet.zoclo)}″, torre de ${_n(x.altoMueble)}″${x.conMaletero ? ', maletero de ${_n(x.altoMaleteroReal)}″ ${x.puertasMaletero ? 'con puertas' : 'abierto'}, dividido igual que los muebles de abajo' : ''}${x.conDivision ? '; la parte de arriba de cada torre, desde ${_n(x.altoTorre)}″ del piso, es un maletero de ${_n(x.altoDivision)}″ ${x.puertasMaletero ? 'con dos puertas propias' : 'abierto'}, separado por una división gruesa de 1½″' : ''}'
        '${x.conVista ? ' y vista lisa de ${_n(x.altoVista)}″ pegada al techo' : ' y ${_n(x.espacioArriba)}″ libres hasta el techo, sin muebles arriba'}.',
  x.conFondo ? '- Con respaldo: tablero atrás de los muebles.' : '- Sin respaldo: en lo abierto se ve la pared.',
  if (x.forma == '4') '- Cámara: desde la puerta de entrada hacia la pared del fondo.',
  for (final e in x.lados.entries)
    '- ${x.tituloLado(e.key)}, ${Closet.esLateral(e.key) ? 'desde la pared del fondo hacia la entrada' : 'de izquierda a derecha visto desde arriba'}: ${[for (final y in e.value.muebles)
      if (y.ancho > 0) '${y.tipo.titulo.toLowerCase()} ${_n(y.ancho)}″${y.cajones > 0 ? ' con ${y.cajones} cajones' : ''}${y.tipo.esMueble && x.fondoDe(y) != x.fondo ? ', de ${_n(x.fondoDe(y))}″ de fondo' : ''}${x.tieneMaletero && (x.conMaletero || y.tipo.esTorre) && y.llevaMaletero != y.tipo.esMueble ? (y.llevaMaletero ? ' con maletero arriba' : ' sin maletero') : ''}'].join('; ')}.',
];

String _suelto(Modelo m, Tramo t, MueblePlanta? en, bool conMuros) {
  final n = t.nombre.isEmpty ? t.tipo.titulo : t.nombre;
  final cant = t.cant > 1 ? '${_n(t.cant)} piezas, ' : '';
  final medidas = '${_n(t.largoPulg)}″ de ancho × ${_n(t.alto)}″ de alto × ${_n(t.fondo)}″ de fondo';
  final z = m.porClave[t.clave];
  final texto = switch (t.tipo) {
    TipoTramo.isla =>
      '${_n(t.largoPulg)}″ de largo × ${_n(t.fondo)}″ de fondo${conMuros && en != null && en.dentro ? ', al centro del cuarto${en.r.top > 0 ? ', a ${_n(en.r.top)}″ de la pared del fondo' : ''}${t.plantaGirado ? ', a lo largo hacia la cámara' : ', paralela al muro del fondo'}' : ''}'
          '${_equipo(t.tarja, t.parrilla, t.cajoneras)}${_bancos(t.segundoNivel, t.altoNivel, t.fondoNivel, t.vuelo)}',
    TipoTramo.inferior => 'gabinetes bajos de ${_n(t.largoPulg)}″ de largo × ${_n(t.fondo)}″ de fondo${_equipo(t.tarja, t.parrilla, t.cajoneras)}',
    TipoTramo.superior => 'gabinetes de pared de ${_n(t.largoPulg)}″ de largo × ${_n(t.alto)}″ de alto × ${_n(t.fondo)}″ de fondo',
    TipoTramo.repisa => textoRepisa(mensula: t.esMensula, cant: t.cant, largo: t.largoPulg, fondo: t.fondo, grosor: t.espesorMensula),
    TipoTramo.refri =>
      '${cant}mueble alrededor de un refrigerador de ${_n(t.largoPulg)}″, ${_n(t.alto)}″ de alto total${t.altoSuperiorRefri > 0 ? ', con gabinete encima' : ''}',
    TipoTramo.especial =>
      '$cant$medidas, ${t.puertas == 0 ? 'sin puertas' : '${t.puertas} puerta${t.puertas > 1 ? 's' : ''}'}${t.cajoneras > 0 ? ', ${t.cajoneras} cajones' : ''}',
    _ =>
      '$cant${z == null ? medidas : '${_n(z.ancho)}″ de ancho × ${_n(z.alto)}″ de alto × ${_n(z.fondo)}″ de fondo'}${t.frente == 'Ninguna' ? ', abierto, sin puertas' : ''}',
  };
  return '- $n: $texto${t.acabado == null ? '' : '; en ${_color(t.acabado!)}'}.';
}

String promptImagen(Modelo m, Proyecto p) {
  final pl = PlantaCocina(m, p.muros, p.tramos);
  final inferiores = p.muros.any((x) => x.inferiores) || p.tramos.any((t) => t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.isla);
  final superiores = p.muros.any((x) => x.superiores) || p.tramos.any((t) => t.tipo == TipoTramo.superior);
  final sup = p.acabadoSuperiores;
  final a = p.acabado;
  final lineas = <String>[];
  void bloque(String titulo, Iterable<String> xs) {
    if (xs.isEmpty) return;
    lineas
      ..add('')
      ..add(titulo)
      ..addAll(xs);
  }

  // Paneles, ajustes y zoclos no se describen: no cambian la imagen.
  final sueltos = p.tramos.where((t) => t.tipo != TipoTramo.panel && t.tipo != TipoTramo.complemento).toList();
  final que = switch (p.producto) {
    'Cocina' => 'una cocina',
    'Closet' => 'un clóset',
    'C. Entretenimiento' => 'un centro de entretenimiento con TV',
    'Puerta' => 'una puerta',
    'Otros' => 'muebles',
    _ => 'un mueble',
  };
  lineas.add(
    'Crea una imagen fotorrealista de interiores de $que a la medida, tipo render de arquitectura. '
    'Respeta la distribución, el orden y las proporciones que siguen. Las medidas están en pulgadas (1″ = 2.54 cm).',
  );

  if (pl.muros.isNotEmpty) {
    final principal = pl.muros.where((x) => x.grupo == 0).toList();
    final fondo = principal.firstWhere((x) => x.rumbo == 0);
    final lados = [
      for (final x in principal)
        if (x.rumbo == 1 || x.rumbo == 3) '${x.muro.nombre} ${lugarMuro(x)}',
    ];
    bloque('CÁMARA', [
      'Desde adentro del cuarto, a la altura de los ojos, con lente gran angular y de frente a ${fondo.muro.nombre}'
          '${lados.isEmpty ? '' : '; ${enLista(lados)}'}. Que se vean completos.',
    ]);
    bloque('DISTRIBUCIÓN (cada muro visto de frente, de izquierda a derecha)', pl.muros.expand((x) => _muro(m, x)));
  }
  bloque('CLÓSET', p.closets.expand(_closet));
  bloque(p.muros.isEmpty && p.closets.isEmpty ? 'MUEBLES' : 'OTROS MUEBLES', [
    for (final t in sueltos) _suelto(m, t, pl.muebles.where((y) => identical(y.tramo, t)).firstOrNull, pl.muros.isNotEmpty),
  ]);

  final cubierta = m.extraLista('cubiertas').where((x) => x['id'] == p.cubierta.tipo).map((x) => x['nombre'] as String).firstOrNull;
  final backsplash = p.extras.backsplashPie2 <= 0
      ? null
      : m.extraLista('backsplash').where((x) => x['id'] == p.extras.backsplash).map((x) => x['nombre'] as String).firstOrNull;
  bloque('MATERIALES Y COLORES', [
    if (superiores) '- Gabinetes superiores: ${_color(sup ?? a)}; ${_jaladera(sup ?? a)}.',
    if (inferiores || !superiores) '- ${superiores ? 'Gabinetes inferiores, torres e isla' : 'Muebles'}: ${_color(a)}; ${_jaladera(a)}.',
    if (inferiores)
      cubierta == null
          ? '- Cubierta: lisa y clara, a 36″ del piso.'
          : '- Cubierta: ${nombreCubierta(cubierta)}, a 36″ del piso${p.cubierta.tramos.any((t) => t.cascada > 0) && !p.cubierta.automatica ? ', con cascada al costado' : ''}.',
    if (backsplash != null) '- Pared entre la cubierta y los superiores: $backsplash.',
    if (p.extras.lambrinPie2 > 0) '- Con lambrín en la pared.',
    if (inferiores && p.zocloAuto) '- Zoclo de aluminio de 4″ al piso.',
  ]);

  final catalogo = {for (final x in m.extraLista('lista')) x['id'] as String: x['nombre'] as String};
  bloque('DETALLES', {
    if (p.extras.iluminacionM > 0) '- Iluminación LED.',
    for (final x in p.extras.lista)
      if (x.cant > 0 && (catalogo[x.id] ?? x.nombre).isNotEmpty) '- ${_may(catalogo[x.id] ?? x.nombre)}.',
    for (final x in p.extras.complementos)
      if (x.cant > 0 && x.ancho > 0)
        '- ${_n(x.cant)} ${x.tipo == 'mensula' ? 'ménsula' : 'repisa'}${x.cant == 1 ? '' : 's'} de ${_n(x.ancho)}″ × ${_n(x.fondo)}″.',
    for (final x in p.accesorios) '- ${'${x.tipo} ${x.modelo}'.trim()}.',
  });

  bloque('ESTILO', [
    'Luz natural suave, paredes claras y lisas, piso neutro, acabados limpios y realistas, frentes alineados con separaciones parejas entre puertas.',
  ]);
  bloque('REGLAS', [
    '- No agregues, quites ni cambies de lugar los muebles.',
    '- No pongas ventanas, puertas ni electrodomésticos que no estén en la lista.',
    '- Sin personas, sin texto, sin medidas escritas y sin logotipos.',
    '- Si te adjunto el plano o una foto del color, tómalos como referencia principal.',
  ]);
  return lineas.join('\n');
}
