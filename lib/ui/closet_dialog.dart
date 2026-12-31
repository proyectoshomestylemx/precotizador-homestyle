import 'package:material_ui/material_ui.dart';

import '../motor/closet.dart';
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
  final f = c.fondo;
  final x0 = c.forma == 'lineal' ? 0.0 : f;
  final anchoFondo = c.centro.largo;
  c.lados.forEach((p, l) {
    var pos = 0.0;
    for (final (i, m) in l.muebles.indexed) {
      if (m.ancho <= 0) continue;
      final r = switch (p) {
        PosicionLado.fondo => Rect.fromLTWH(x0 + pos, 0, m.ancho, f),
        PosicionLado.izquierdo => Rect.fromLTWH(0, pos, f, m.ancho),
        PosicionLado.derecho => Rect.fromLTWH(x0 + anchoFondo, pos, f, m.ancho),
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
                          '${x.indice + 1}\n${numero(closet.lados[x.lado]!.muebles[x.indice].ancho)}″',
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

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Widget _mueble(PosicionLado p, int i) {
    final l = x.lados[p]!;
    final b = l.muebles[i];
    final esquina = Closet.esLateral(p) && i == 0;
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
              child: filaCampos([
                desplegable<TipoMuebleCloset>('Qué lleva', b.tipo, {for (final t in TipoMuebleCloset.values) t: t.titulo}, (v) => _c(() => b.cambiarTipo(v))),
                CampoNum('Ancho', b.ancho, (v) => _c(() => b.ancho = v), sufijo: 'in'),
              ]),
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
            if (esquina && x.anchoVista(p, i) > 0)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 8),
                child: Text(
                  'Llega hasta la pared del fondo: ${numero(x.fondo)}″ quedan tapadas y ${numero(x.anchoVista(p, i))}″ a la vista.',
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
    final espejo = p == PosicionLado.izquierdo && x.forma == 'U' && x.simetrico;
    final s = x.sobra(p);
    final esq = p == PosicionLado.fondo ? x.esquinas : 0.0;
    final n = l.muebles.length;
    return _seccion(
      p.name,
      espejo ? 'Lados izquierdo y derecho' : x.tituloLado(p),
      inicial: p == x.lados.keys.first,
      resumen: '$n ${n == 1 ? 'mueble' : 'muebles'} · ocupa ${pulgadas(x.ocupado(p))} de pared${s < -0.01 ? ' · se pasa ${numero(-s)}″' : ''}',
      ayuda: switch (p) {
        PosicionLado.fondo when x.forma == 'lineal' => 'De izquierda a derecha.',
        PosicionLado.fondo => 'De izquierda a derecha, solo lo que va entre las esquinas. No captures la esquina aquí.',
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
          'Ocupa ${pulgadas(x.ocupado(p))} de pared${esq > 0 ? ': ${numero(l.largo)}″ de muebles y ${numero(esq)}″ de ${x.forma == 'U' ? 'las dos esquinas' : 'la esquina'}' : ''}.'
          '${l.pared <= 0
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
        if (!(p == PosicionLado.fondo && x.forma == 'U'))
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
      filaCampos([
        desplegable<String>('Forma', x.forma, const {'lineal': 'Lineal', 'L': 'En L', 'U': 'En U'}, (v) => _c(() => x.forma = v)),
        CampoNum('Alto', x.alto, (v) => _c(() => x.alto = v), sufijo: 'in'),
        CampoNum('Fondo', x.fondo, (v) => _c(() => x.fondo = v), sufijo: 'in'),
      ]),
      if (x.forma == 'U')
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Los dos lados son iguales'),
          value: x.simetrico,
          onChanged: (v) => _c(() {
            if (!v) x.derecho = x.izquierdo.copia();
            x.simetrico = v;
          }),
        ),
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
          x.conFondo ? 'con tablero de atrás' : 'sin tablero de atrás',
          x.remate ? 'con remate' : 'sin remate',
        ].join(' · '),
        hijos: [
          desplegable<String>('Cierre', x.cierre, const {
            'Estándar': 'Sencillo (estándar)',
            'Lento': 'Lento',
            'Ninguno': 'Ninguno',
          }, (v) => _c(() => x.cierre = v)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tablero de atrás'),
            subtitle: const Text('Apágalo si los muebles van directo contra la pared.'),
            value: x.conFondo,
            onChanged: (v) => _c(() => x.conFondo = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Remate arriba de las torres'),
            value: x.remate,
            onChanged: (v) => _c(() => x.remate = v),
          ),
          if (x.remate) CampoNum('Alto del remate', x.altoRemate, (v) => _c(() => x.altoRemate = v), sufijo: 'in'),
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
              if (x.remate) 'remate',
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
