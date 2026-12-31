import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../motor/closet.dart';
import '../motor/tramos.dart' show gruesoDivision;
import 'acabado_editor.dart';
import 'estilo.dart';
import 'extras_editor.dart';
import 'formato.dart';

const _colores = {
  TipoMuebleCloset.colgar: Color(0xFFBFE3B0),
  TipoMuebleCloset.colgarDoble: Color(0xFF9FD3A8),
  TipoMuebleCloset.entrepanos: Color(0xFFF6DC8A),
  TipoMuebleCloset.cajones: Color(0xFFA9D8EE),
  TipoMuebleCloset.tocador: Color(0xFFF4B99A),
  TipoMuebleCloset.hueco: Color(0xFFE9ECEF),
  TipoMuebleCloset.puerta: Color(0xFFFFFFFF),
};
const _tinta = Color(0xFF1B2530);

/// Un mueble en el dibujo: dónde va, en pulgadas, visto desde arriba.
class CajaPlanta {
  final PosicionLado lado;
  final int indice;
  final Rect rect;
  final TipoMuebleCloset tipo;
  const CajaPlanta(this.lado, this.indice, this.rect, this.tipo);
}

/// Acomoda los muebles vistos desde arriba, con la pared del fondo hasta arriba.
List<CajaPlanta> plantaCloset(Closet c) {
  final out = <CajaPlanta>[];
  final x0 = c.forma == 'lineal' ? 0.0 : c.fondoDe(c.izquierdo.muebles.firstOrNull);
  // Cuatro paredes: el ancho y el largo del cuarto salen de las paredes, o de lo que ocupan los muebles.
  double mayor(PosicionLado a, PosicionLado b) => [c.ocupado(a), c.ocupado(b), c.paredDe(a), c.paredDe(b)].reduce(math.max);
  final cuatro = c.forma == '4';
  final ancho = cuatro ? mayor(PosicionLado.fondo, PosicionLado.frente) : c.ocupado(PosicionLado.fondo);
  final largo = cuatro ? mayor(PosicionLado.izquierdo, PosicionLado.derecho) : 0.0;
  final xEntrada = cuatro ? c.fondoDe(c.izquierdo.muebles.lastOrNull) : 0.0;
  c.lados.forEach((p, l) {
    var pos = 0.0;
    for (final (i, m) in l.muebles.indexed) {
      if (m.ancho <= 0) continue;
      final f = c.fondoDe(m);
      final r = switch (p) {
        PosicionLado.fondo => Rect.fromLTWH(x0 + pos, 0, m.ancho, f),
        PosicionLado.izquierdo => Rect.fromLTWH(0, pos, f, m.ancho),
        PosicionLado.derecho => Rect.fromLTWH(ancho - f, pos, f, m.ancho),
        PosicionLado.frente => Rect.fromLTWH(xEntrada + pos, largo - f, m.ancho, f),
      };
      out.add(CajaPlanta(p, i, r, m.tipo));
      pos += m.ancho;
    }
  });
  return out;
}

/// Planta del clóset a escala, con el ancho de cada mueble.
class PlantaCloset extends StatelessWidget {
  final Closet closet;
  final double altoMaximo;
  const PlantaCloset({super.key, required this.closet, this.altoMaximo = 260});

  @override
  Widget build(BuildContext context) {
    final cajas = plantaCloset(closet);
    if (cajas.isEmpty) return const Text('Agrega los muebles para ver el dibujo.');
    final total = cajas.map((x) => x.rect).reduce((a, b) => a.expandToInclude(b));
    return LayoutBuilder(
      builder: (context, c) {
        final e = [c.maxWidth / total.right, altoMaximo / total.bottom, 3.6].reduce((a, b) => a < b ? a : b);
        return Center(
          child: SizedBox(
            width: total.right * e,
            height: total.bottom * e,
            child: Stack(
              children: [
                for (final x in cajas)
                  Positioned(
                    left: x.rect.left * e,
                    top: x.rect.top * e,
                    width: x.rect.width * e,
                    height: x.rect.height * e,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _colores[x.tipo],
                        border: Border.all(color: _tinta, width: 1),
                      ),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${x.tipo == TipoMuebleCloset.puerta ? 'Puerta' : x.indice + 1}\n${numero(closet.lados[x.lado]!.muebles[x.indice].ancho)}″',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _tinta, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Corte de piso a techo: zoclo, torre, maletero y vista a escala.
class CorteCloset extends StatelessWidget {
  final Closet closet;
  final double alto;
  const CorteCloset({super.key, required this.closet, this.alto = 210});

  @override
  Widget build(BuildContext context) {
    final c = closet;
    final m = c.conMaletero ? c.altoMaleteroReal : 0.0;
    final partes = [
      if (c.conVista) ('Vista', c.altoVista, const Color(0xFFF4B99A)) else if (c.espacioArriba > 0) ('Abierto', c.espacioArriba, Colors.white),
      if (m > 0) ('Maletero', m, const Color(0xFFA9D8EE)),
      if (c.conDivision) ...[
        ('Maletero', c.altoDivision, const Color(0xFFA9D8EE)),
        ('División', gruesoDivision, const Color(0xFFF6DC8A)),
        ('Torre', c.altoMueble - c.altoDivision - gruesoDivision, const Color(0xFFBFE3B0)),
      ] else
        ('Torre', c.altoMueble, const Color(0xFFBFE3B0)),
      ('Zoclo', Closet.zoclo, const Color(0xFFCFD4D9)),
    ].where((x) => x.$2 > 0).toList();
    // Las partes delgadas conservan alto para que se lea su medida.
    const minimo = 17.0;
    final total = partes.fold(0.0, (a, x) => a + x.$2);
    final altos = [for (final x in partes) math.max(minimo, alto * x.$2 / total)];
    final mayor = altos.indexOf(altos.reduce(math.max));
    altos[mayor] = math.max(minimo, altos[mayor] - (altos.fold(0.0, (a, x) => a + x) - alto));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, x) in partes.indexed)
          Container(
            height: altos[i],
            decoration: BoxDecoration(
              color: x.$3,
              border: Border.all(color: _tinta, width: 0.6),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              child: Text(
                '${x.$1} ${numero(x.$2)}″',
                style: const TextStyle(color: _tinta, fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.1),
              ),
            ),
          ),
      ],
    );
  }
}

Future<Closet?> editarCloset(BuildContext context, Closet x) {
  final ancho = MediaQuery.of(context).size.width;
  final pagina = _ClosetEditor(original: x);
  if (ancho < 700) {
    return Navigator.of(context).push<Closet>(MaterialPageRoute(builder: (_) => pagina, fullscreenDialog: true));
  }
  return showDialog<Closet>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720, maxHeight: 900), child: pagina),
    ),
  );
}

class _ClosetEditor extends StatefulWidget {
  final Closet original;
  const _ClosetEditor({required this.original});
  @override
  State<_ClosetEditor> createState() => _ClosetEditorState();
}

class _ClosetEditorState extends State<_ClosetEditor> {
  late Closet x = widget.original.copia();
  final _abiertas = Abiertas();

  Widget _seccion(String id, String titulo, {String? ayuda, String? resumen, bool inicial = false, required List<Widget> hijos}) => Seccion(
    key: ValueKey('sec-$id'),
    titulo: titulo,
    ayuda: ayuda,
    resumen: resumen,
    abierto: _abiertas.ver(id, inicial),
    onCambio: (v) => _c(() => _abiertas.poner(id, v)),
    hijos: hijos,
  );
  late final TextEditingController _nombre = TextEditingController(text: x.nombre);

  void _c(VoidCallback f) => setState(f);

  /// Al pasar a cuatro paredes, la pared de la entrada empieza con su puerta.
  void _forma(String v) => _c(() {
    if (v == '4' && x.frente.muebles.isEmpty) x.frente = Closet.plantilla('4').frente;
    x.forma = v;
  });

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Widget _mueble(PosicionLado p, int i) {
    final l = x.lados[p]!;
    final b = l.muebles[i];
    final tapado = x.tapado(p, i);
    final esquina = tapado > 0;
    final auto = x.puertasAuto(x.anchoVista(p, i));
    return Card(
      key: ObjectKey(b),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(width: 12, height: 12, color: _colores[b.tipo]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Mueble ${i + 1}${esquina ? ' · esquina' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  tooltip: 'Subir',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  onPressed: i == 0 ? null : () => _c(() => l.muebles.insert(i - 1, l.muebles.removeAt(i))),
                ),
                IconButton(
                  tooltip: 'Quitar mueble',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => _c(() => l.muebles.removeAt(i)),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 4),
              child: _campos(
                desplegable<TipoMuebleCloset>('Qué lleva', b.tipo, {
                  for (final t in TipoMuebleCloset.values)
                    if (t != TipoMuebleCloset.puerta || x.forma == '4' || b.tipo == t) t: t.titulo,
                }, (v) => _c(() => b.cambiarTipo(v))),
                [
                  CampoNum('Ancho', b.ancho, (v) => _c(() => b.ancho = v), sufijo: 'in'),
                  if (b.tipo.esMueble) CampoNum('Profundidad', b.fondo ?? x.fondo, (v) => _c(() => b.fondo = v == x.fondo ? null : v), sufijo: 'in'),
                ],
              ),
            ),
            if (b.tipo.esTorre)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: filaCampos([
                  desplegable<int>('Puertas', b.puertas ?? -1, {
                    -1: 'Automático ($auto)',
                    0: 'Abierto',
                    for (var n = 1; n <= 4; n++) n: '$n',
                  }, (v) => _c(() => b.puertas = v < 0 ? null : v)),
                  if (b.tipo == TipoMuebleCloset.cajones)
                    desplegable<int>('Cajones', b.cajones, {for (var n = 1; n <= 6; n++) n: '$n'}, (v) => _c(() => b.cajones = v)),
                  desplegable<int>('Entrepaños', b.entrepanos, {for (var n = 0; n <= 10; n++) n: '$n'}, (v) => _c(() => b.entrepanos = v)),
                ]),
              )
            else if (b.tipo == TipoMuebleCloset.tocador)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: filaCampos([
                  desplegable<int>('Cajones', b.cajones, const {0: 'Solo la tapa', 1: '1', 2: '2', 3: '3'}, (v) => _c(() => b.cajones = v)),
                ]),
              ),
            if (x.altoMaleteroReal > 0 || (x.altoDivision > 0 && b.tipo.esTorre))
              SwitchListTile(
                contentPadding: const EdgeInsets.only(right: 8),
                dense: true,
                visualDensity: VisualDensity.compact,
                title: Text('Maletero arriba de ${numero(b.ancho)}″'),
                value: b.llevaMaletero,
                onChanged: (v) => _c(() => b.maletero = v == b.tipo.esMueble ? null : v),
              ),
            if (tapado > 0 && x.anchoVista(p, i) > 0)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 8),
                child: Text(
                  'Llega hasta la esquina: ${numero(tapado)}″ quedan tapadas y ${numero(x.anchoVista(p, i))}″ a la vista.',
                  style: const TextStyle(fontSize: 12.5, color: cTextoSuave),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _lado(PosicionLado p) {
    final l = x.lados[p]!;
    final espejo = p == PosicionLado.izquierdo && _iguales;
    final s = x.sobra(p);
    final esq = x.esquinas(p);
    final n = l.muebles.length;
    return _seccion(
      p.name,
      espejo ? 'Lados izquierdo y derecho' : x.tituloLado(p),
      inicial: p == x.lados.keys.first,
      resumen: '$n ${n == 1 ? 'mueble' : 'muebles'} · ocupa ${pulgadas(x.ocupado(p))} de pared${s < -0.01 ? ' · se pasa ${numero(-s)}″' : ''}',
      ayuda: switch (p) {
        PosicionLado.fondo when x.forma == 'lineal' => 'De izquierda a derecha.',
        PosicionLado.fondo => 'De izquierda a derecha, solo lo que va entre las esquinas. No captures la esquina aquí.',
        PosicionLado.frente => 'De izquierda a derecha como en el dibujo, solo lo que va entre las esquinas. La puerta también se captura.',
        _ when x.forma == '4' => 'Desde la pared del fondo hacia la entrada. El primero y el último incluyen su esquina.',
        _ => 'Desde la pared del fondo hacia afuera. El primero incluye la esquina.',
      },
      hijos: [
        for (var i = 0; i < l.muebles.length; i++) _mueble(p, i),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Agregar mueble'),
            onPressed: () => _c(() => l.muebles.add(MuebleCloset(TipoMuebleCloset.entrepanos, 24))),
          ),
        ),
        Text(
          'Ocupa ${pulgadas(x.ocupado(p))} de pared${esq > 0 ? ': ${numero(l.largo)}″ de muebles y ${numero(esq)}″ de ${x.forma == 'L' ? 'la esquina' : 'las dos esquinas'}' : ''}.'
          '${x.paredDe(p) <= 0
              ? ''
              : s < -0.01
              ? ' Se pasa ${numero(-s)}″.'
              : s > 0.01
              ? ' Sobran ${numero(s)}″${s <= Closet.ajusteMaximo ? ', se tapan con un ajuste' : ''}.'
              : ' Queda justo.'}',
          style: TextStyle(fontWeight: FontWeight.w700, color: s < -0.01 ? Theme.of(context).colorScheme.error : cCarbon),
        ),
        const SizedBox(height: 10),
        CampoNum('Medida de la pared (opcional, para revisar que quepa)', l.pared, (v) => _c(() => l.pared = v), sufijo: 'in', key: ValueKey('pared$p')),
        if (x.forma == 'lineal')
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('La punta izquierda queda a la vista'),
            value: l.libreInicio,
            onChanged: (v) => _c(() => l.libreInicio = v),
          ),
        if (x.forma == 'lineal' || x.forma == 'L' || (x.forma == 'U' && p != PosicionLado.fondo))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(p == PosicionLado.fondo ? 'La punta derecha queda a la vista' : 'La punta de afuera queda a la vista'),
            subtitle: const Text('Agrega el costado del color del mueble'),
            value: l.libreFin,
            onChanged: (v) => _c(() => l.libreFin = v),
          ),
      ],
    );
  }

  /// En el celular el desplegable va en su propio renglón para que se lea completo.
  Widget _campos(Widget lista, List<Widget> medidas) => MediaQuery.of(context).size.width < 700
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            filaCampos([lista]),
            filaCampos(medidas),
          ],
        )
      : filaCampos([lista, ...medidas]);

  bool get _iguales => (x.forma == 'U' || x.forma == '4') && x.simetrico;

  Widget _puertasMaletero() => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: const Text('Maletero con puertas'),
    value: x.puertasMaletero,
    onChanged: (v) => _c(() => x.puertasMaletero = v),
  );

  Widget _alturas() {
    final v = x.espacioArriba - x.altoMaleteroReal;
    return _seccion(
      'alturas',
      'Altura y maletero',
      inicial: true,
      resumen: x.textoAlturas,
      hijos: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (x.porPared) ...[SizedBox(width: 104, child: CorteCloset(closet: x)), const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!x.porPared) ...[
                    const Text('Escribe el alto de la pared y la app calcula la torre y el maletero. Sin ese dato usa el alto que pongas aquí.'),
                    const SizedBox(height: 10),
                    CampoNum('Alto de las torres', x.alto, (v) => _c(() => x.alto = v), sufijo: 'in'),
                  ] else ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Poner maletero'),
                      subtitle: Text(
                        !x.puedeMaletero
                            ? (x.division
                                  ? 'Va dentro de la torre: dos entrepaños juntos de 1½″ y dos puertas arriba.'
                                  : 'La torre llega completa hasta el techo.')
                            : x.maletero
                            ? 'Se divide igual que los muebles de abajo.'
                            : 'Arriba de la torre quedan ${numero(x.espacioArriba)}″ abiertos.',
                      ),
                      value: x.puedeMaletero ? x.maletero : x.division,
                      onChanged: (v) => _c(() => x.puedeMaletero ? x.maletero = v : x.division = v),
                    ),
                    if (x.hastaElTecho) ...[
                      CampoNum('Vista al techo (mínimo 1″)', x.vista, (v) => _c(() => x.vista = v), sufijo: 'in'),
                      if (x.division) ...[
                        const SizedBox(height: 10),
                        CampoNum('División, desde el piso', x.altoTorre, (v) => _c(() => x.altoTorre = v), sufijo: 'in'),
                        const SizedBox(height: 6),
                        Text(
                          x.altoDivision > 0 ? 'Quedan ${numero(x.altoDivision)}″ libres para el maletero.' : 'No cabe: baja la división.',
                          style: const TextStyle(fontSize: 12.5, color: cTextoSuave),
                        ),
                        _puertasMaletero(),
                      ],
                    ] else
                      CampoNum('Torre, desde el piso', x.altoTorre, (v) => _c(() => x.altoTorre = v), sufijo: 'in'),
                    if (x.puedeMaletero && x.maletero) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final h in Closet.maleterosEstandar)
                            ChoiceChip(
                              label: Text('${numero(h)}″'),
                              selected: x.altoMaleteroReal == h,
                              onSelected: h > x.maleteroMaximo ? null : (_) => _c(() => x.altoMaletero = h),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      CampoNum('Alto del maletero', x.altoMaletero ?? x.maleteroAuto, (v) => _c(() => x.altoMaletero = v), sufijo: 'in'),
                      const SizedBox(height: 6),
                      Text(
                        'Quedan ${numero(v)}″ de vista al techo.${v > 6 ? ' Para bajarla, sube el alto del maletero (hasta ${numero(x.maleteroMaximo)}″).' : ''}',
                        style: const TextStyle(fontSize: 12.5, color: cTextoSuave),
                      ),
                      _puertasMaletero(),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final avisos = x.avisos();
    final campos = <Widget>[
      TextField(
        controller: _nombre,
        decoration: const InputDecoration(labelText: 'Nombre'),
        onChanged: (v) => _c(() => x.nombre = v),
      ),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerRight,
        child: BotonesSecciones(onTodas: (v) => _c(() => _abiertas.todas(v))),
      ),
      PlantaCloset(closet: x),
      const SizedBox(height: 16),
      _campos(desplegable<String>('Forma', x.forma, const {'lineal': 'Lineal', 'L': 'En L', 'U': 'En U', '4': 'Cuatro paredes'}, _forma), [
        CampoNum('Alto de pared', x.altoPared, (v) => _c(() => x.altoPared = v), sufijo: 'in'),
        CampoNum('Profundidad', x.fondo, (v) => _c(() => x.fondo = v), sufijo: 'in', key: const ValueKey('fondo')),
      ]),
      if (x.forma == 'U' || x.forma == '4')
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Los dos lados son iguales'),
          value: x.simetrico,
          onChanged: (v) => _c(() {
            if (!v) x.derecho = x.izquierdo.copia();
            x.simetrico = v;
          }),
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Con respaldo (panel de atrás)'),
        subtitle: const Text('Apagado, los muebles van directo contra la pared. Encendido, es tipo pantry.'),
        value: x.conFondo,
        onChanged: (v) => _c(() => x.conFondo = v),
      ),
      _alturas(),
      for (final p in x.lados.keys)
        if (!(p == PosicionLado.derecho && x.simetrico)) _lado(p),
      _seccion(
        'terminados',
        'Terminados',
        resumen: [
          switch (x.cierre) {
            'Lento' => 'Cierre lento',
            'Ninguno' => 'Sin cierre',
            _ => 'Cierre sencillo',
          },
          if (!x.porPared) x.remate ? 'con remate' : 'sin remate',
        ].join(' · '),
        hijos: [
          desplegable<String>('Cierre', x.cierre, const {
            'Estándar': 'Sencillo (estándar)',
            'Lento': 'Lento',
            'Ninguno': 'Ninguno',
          }, (v) => _c(() => x.cierre = v)),
          if (!x.porPared)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Remate arriba de las torres'),
              value: x.remate,
              onChanged: (v) => _c(() => x.remate = v),
            ),
          if (!x.porPared && x.remate) CampoNum('Alto del remate', x.altoRemate, (v) => _c(() => x.altoRemate = v), sufijo: 'in'),
        ],
      ),
      _seccion(
        'solo',
        'Se agrega solo',
        resumen: 'Lo que la app pone por su cuenta',
        hijos: [
          Text(
            [
              if (x.costados > 0) '${x.costados} ${x.costados == 1 ? 'costado' : 'costados'} a la vista',
              if (x.lados.values.any((l) => l.muebles.any((b) => b.tipo.tubos > 0))) 'tubos para colgar con sus bridas',
              if (x.conVista) x.porPared ? 'vista al techo' : 'remate',
              'zoclo de aluminio',
            ].join(' · '),
          ),
        ],
      ),
      if (avisos.isNotEmpty) ...[const SizedBox(height: 12), const Subtitulo('Revisa'), for (final a in avisos) Text('• $a')],
      const SizedBox(height: 16),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(x.nombre.isEmpty ? 'Clóset' : x.nombre),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
              onPressed: () => Navigator.pop(context, x),
              child: const Text('Guardar'),
            ),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: campos),
    );
  }
}
