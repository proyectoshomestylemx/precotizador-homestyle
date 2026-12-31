import 'package:material_ui/material_ui.dart';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/muros.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'barra.dart';
import 'estilo.dart';
import 'extras_editor.dart';
import 'formato.dart';
import 'repisas.dart';

/// Cinta del muro: un renglón por altura, cada tramo de su color y ancho real.
class CintaMuro extends StatelessWidget {
  final Modelo modelo;
  final Muro muro;
  const CintaMuro({super.key, required this.modelo, required this.muro});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilaSegmentos('Arriba · ${numero(muro.largo)}″', muro.cinta(modelo, abajo: false)),
        FilaSegmentos('Abajo · ${numero(muro.largo)}″', muro.cinta(modelo, abajo: true)),
      ],
    );
  }
}

/// [barraEn]: nombre de otro muro que ya lleva barra, para no capturarla dos veces.
Future<Muro?> editarMuro(BuildContext context, Modelo m, Muro x, Acabado acabado, {bool rapido = false, String? barraEn}) {
  final ancho = MediaQuery.of(context).size.width;
  final pagina = _MuroEditor(m: m, original: x, acabado: acabado, rapido: rapido, barraEn: barraEn);
  if (ancho < 700) {
    return Navigator.of(context).push<Muro>(MaterialPageRoute(builder: (_) => pagina, fullscreenDialog: true));
  }
  return showDialog<Muro>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680, maxHeight: 860), child: pagina),
    ),
  );
}

class _MuroEditor extends StatefulWidget {
  final Modelo m;
  final Muro original;
  final Acabado acabado;
  final bool rapido;
  final String? barraEn; // otro muro que ya lleva barra
  const _MuroEditor({required this.m, required this.original, required this.acabado, this.rapido = false, this.barraEn});
  @override
  State<_MuroEditor> createState() => _MuroEditorState();
}

class _MuroEditorState extends State<_MuroEditor> {
  late Muro x = Muro.fromJson(widget.original.toJson());
  late final Despiece desp = Despiece(widget.m);
  final _abiertas = Abiertas();

  /// Altos de superiores del catálogo; con un fondo fuera de catálogo se usan los de 12″.
  List<double> _altos(double fondo) {
    final a = desp.altosSuperiores(fondo);
    return a.isNotEmpty ? a : desp.altosSuperiores(12);
  }

  late final TextEditingController _nombre = TextEditingController(text: x.nombre);

  void _c(VoidCallback f) => setState(f);

  @override
  void initState() {
    super.initState();
    final altos = _altos(x.fondoSuperior);
    if (!altos.contains(x.altoSuperior) && altos.isNotEmpty) x.altoSuperior = altos.contains(30) ? 30 : altos.first;
  }

  Widget _punta(String titulo, Punta p) {
    final rapido = widget.rapido;
    final torres = {0: 'Torre a medida (estándar)', for (final t in desp.torres) t.clave: '${t.codigo} · ${t.descripcion}'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        desplegable<TipoPunta>(
          titulo,
          p.tipo,
          {for (final t in TipoPunta.values) t: t.titulo},
          (v) => _c(() {
            p.tipo = v;
            p.arriba = ArribaPunta.automatico;
            if (v == TipoPunta.torre) {
              p
                ..clave = 0
                ..ancho = 24
                ..alto = 84
                ..fondo = 24;
            }
            if (v == TipoPunta.hueco) {
              p
                ..ancho = 36
                ..refri = true;
            }
          }),
        ),
        if (p.tipo == TipoPunta.esquinero) ...[
          const SizedBox(height: 8),
          desplegable<String>('Esquinero', p.codigo, {'ER36': 'En L de 36″ (estándar)', 'BC45PA': 'Ciego de 45″'}, (v) => _c(() => p.codigo = v)),
        ],
        if (p.tipo == TipoPunta.torre) ...[
          if (!rapido) ...[const SizedBox(height: 8), desplegable<int>('Torre', p.clave, torres, (v) => _c(() => p.clave = v))],
          if (p.clave == 0) ...[
            const SizedBox(height: 8),
            filaCampos([
              CampoNum('Ancho', p.ancho, (v) => _c(() => p.ancho = v), sufijo: 'in', key: ValueKey('ta${p.hashCode}')),
              CampoNum('Alto', p.alto, (v) => _c(() => p.alto = v), sufijo: 'in', key: ValueKey('th${p.hashCode}')),
              CampoNum('Fondo', p.fondo, (v) => _c(() => p.fondo = v), sufijo: 'in', key: ValueKey('tf${p.hashCode}')),
            ]),
          ],
        ],
        if (p.tipo == TipoPunta.hueco) ...[
          const SizedBox(height: 8),
          CampoNum(
            'Ancho del hueco',
            p.ancho,
            (v) => _c(() {
              p.ancho = v;
              p.superiorMedida = true;
            }),
            sufijo: 'in',
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Es refri: costados y superior encima'),
            value: p.refri,
            onChanged: (v) => _c(() => p.refri = v ?? false),
          ),
        ],
        if (x.superiores && Muro.eligeArriba(p)) ...[const SizedBox(height: 8), ..._arriba(p)],
      ],
    );
  }

  /// Lo de arriba en esa misma punta, aparte de lo de abajo.
  List<Widget> _arriba(Punta p) {
    final m = widget.m;
    final actual = x.arribaDe(m, p);
    final hay = x.esquineroArriba(m) != null;
    return [
      desplegable<ArribaPunta>(
        'Arriba en esa punta',
        actual,
        {
          if (hay) ArribaPunta.esquinero: 'Esquinero de arriba (24″)',
          if (hay) ArribaPunta.esquinaOtroMuro: 'Esquinero de arriba en el otro muro',
          ArribaPunta.corrido: p.tipo == TipoPunta.nada ? 'Gabinetes hasta la pared' : 'Sin esquinero: gabinetes hasta la pared',
          ArribaPunta.libre: p.tipo == TipoPunta.nada ? 'Espacio libre' : 'Sin esquinero: espacio libre',
        },
        (v) => _c(() {
          p.arriba = v;
          if (v == ArribaPunta.libre) p.libreArriba = 12;
        }),
      ),
      if (actual == ArribaPunta.libre) ...[
        const SizedBox(height: 8),
        CampoNum(
          'Espacio libre arriba',
          x.anchoPunta(m, p, abajo: false),
          (v) => _c(() {
            p.arriba = ArribaPunta.libre;
            p.libreArriba = v;
          }),
          sufijo: 'in',
        ),
      ],
      if (!hay)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('No hay esquinero de arriba de ${numero(x.altoSuperior)}″ de alto.', style: Theme.of(context).textTheme.bodySmall),
        ),
    ];
  }

  String _textoPunta(Punta p) => switch (p.tipo) {
    TipoPunta.esquinero => 'esquinero aquí',
    TipoPunta.esquinaOtroMuro => 'esquinero en el otro muro',
    TipoPunta.torre => p.clave == 0 ? 'torre de ${numero(p.ancho)}″' : 'torre',
    TipoPunta.hueco => '${p.refri ? 'refri' : 'hueco'} de ${numero(p.ancho)}″',
    TipoPunta.libre => 'termina sin pared',
    TipoPunta.nada => 'pared',
  };

  String _textoAbajo() => !x.inferiores
      ? 'Sin gabinetes inferiores'
      : [
          x.tarja > 0 ? 'Tarja de ${x.tarja}″' : 'Sin tarja',
          switch (x.estufa) {
            'piso' => 'estufa de piso de ${numero(x.anchoEstufa)}″',
            'parrilla' => 'parrilla de ${numero(x.anchoEstufa)}″',
            _ => 'sin estufa',
          },
          x.cajoneras > 0 ? '${x.cajoneras} cajonera${x.cajoneras > 1 ? 's' : ''} de ${numero(x.anchoCajonera)}″' : 'sin cajonera',
          if (x.huecoInferior > 0) 'hueco de ${numero(x.huecoInferior)}″',
        ].join(' · ');

  String _textoArriba() => !x.superiores
      ? 'Sin gabinetes superiores'
      : 'Superiores de ${numero(x.altoSuperior)}″ de alto${x.sinSuperior > 0 ? ' · ${numero(x.sinSuperior)}″ sin superiores' : ''}';

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final rapido = widget.rapido;
    final tt = Theme.of(context).textTheme;
    final tarjas = opcionesTarja(m);
    final previa = desp.desglosar(x.tramos(m), widget.acabado);
    Widget seccion(String id, String titulo, {String? ayuda, String? resumen, bool inicial = false, required List<Widget> hijos}) => Seccion(
      key: ValueKey('sec-$id'),
      titulo: titulo,
      ayuda: ayuda,
      resumen: resumen,
      abierto: _abiertas.ver(id, inicial),
      onCambio: (v) => _c(() => _abiertas.poner(id, v)),
      hijos: hijos,
    );
    final modulos = [
      ...previa.gabinetes.map((g) => '${numero(g.cant)} × ${(g.pieza ?? m.porClave[g.clave])?.codigo ?? '?'}'),
      ...previa.paneles
          .where((c) => !c.origen.contains('· ménsulas') && !c.origen.contains('· repisas'))
          .map((c) => '${numero(c.cant)} × costado ${numero(c.ancho)}″ × ${numero(c.alto)}″'),
      ...x.repisas.where((r) => r.cant > 0).map((r) => r.texto),
      ...previa.complementos.map((c) => '${numero(c.cant)} × ${m.porClave[c.clave]?.descripcion ?? '?'}'),
    ].join(' · ');
    final campos = <Widget>[
      TextField(
        controller: _nombre,
        decoration: const InputDecoration(labelText: 'Nombre (ej. Muro tarja, muro estufa)'),
        onChanged: (v) => x.nombre = v,
      ),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerRight,
        child: BotonesSecciones(onTodas: (v) => _c(() => _abiertas.todas(v))),
      ),
      // Lo que falta o no cabe se ve siempre, aunque los puntos estén escondidos.
      for (final a in x.avisos(m))
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('• $a', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      seccion(
        'medida',
        'Medida total, de pared a pared',
        inicial: true,
        resumen: x.largo > 0 ? pulgadas(x.largo) : 'Falta la medida',
        hijos: [
          CampoNum('Largo total', x.largo, (v) => _c(() => x.largo = v), sufijo: 'pulgadas', key: const ValueKey('mi')),
          const SizedBox(height: 12),
          CintaMuro(modelo: m, muro: x),
        ],
      ),
      seccion(
        'puntas',
        '¿Qué hay en cada punta?',
        resumen: 'Izquierda: ${_textoPunta(x.izquierda)} · Derecha: ${_textoPunta(x.derecha)}',
        ayuda: 'En una esquina, el esquinero se cobra en un solo muro; en el otro marca que va en el otro muro. Lo de arriba se elige aparte.',
        hijos: [
          // En el celular, una punta debajo de la otra para que las opciones se lean completas.
          if (MediaQuery.of(context).size.width < 600) ...[
            _punta('Punta izquierda', x.izquierda),
            const SizedBox(height: 18),
            _punta('Punta derecha', x.derecha),
          ] else
            filaCampos([_punta('Punta izquierda', x.izquierda), _punta('Punta derecha', x.derecha)]),
        ],
      ),
      seccion(
        'barra',
        'Barra',
        ayuda: 'Para una barra que comparte pared. La isla se agrega aparte, en el paso 2.',
        resumen: x.barra == null ? (widget.barraEn == null ? 'Este muro no lleva' : 'Ya está en ${widget.barraEn}') : 'Lleva ${x.barra!.texto}',
        hijos: [
          if (widget.barraEn != null && x.barra == null)
            NotaListo('La barra ya está considerada en ${widget.barraEn}. Aquí no la enciendas, a menos que sea otra barra.'),
          EditorBarra(modelo: m, muro: x, acabado: widget.acabado, rapido: rapido, onCambio: _c),
        ],
      ),
      seccion(
        'abajo',
        'Abajo',
        resumen: _textoAbajo(),
        hijos: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Gabinetes inferiores'),
            value: x.inferiores,
            onChanged: (v) => _c(() => x.inferiores = v),
          ),
          if (x.inferiores) ...[
            filaCampos([
              desplegable<int>('Tarja', x.tarja, tarjas, (v) => _c(() => x.tarja = v)),
              desplegable<String>('Estufa', x.estufa, const {
                'ninguna': 'No va en este muro',
                'piso': 'Estufa de piso (hueco)',
                'parrilla': 'Parrilla (base abajo)',
              }, (v) => _c(() => x.estufa = v)),
            ]),
            if (x.estufa != 'ninguna')
              filaCampos([
                desplegable<double>('Ancho de estufa', x.anchoEstufa, {24.0: '24″', 30.0: '30″ (estándar)', 36.0: '36″'}, (v) => _c(() => x.anchoEstufa = v)),
              ]),
            filaCampos([
              desplegable<int>('Cajoneras', x.cajoneras, {for (var i = 0; i <= 4; i++) i: i == 0 ? 'Sin cajonera' : '$i'}, (v) => _c(() => x.cajoneras = v)),
              if (x.cajoneras > 0)
                desplegable<double>('Ancho de cajonera', x.anchoCajonera, {
                  for (final a in [12.0, 15.0, 18.0, 21.0, 24.0, 30.0, 36.0]) a: a == 21 ? '21″ (estándar)' : '${numero(a)}″',
                }, (v) => _c(() => x.anchoCajonera = v)),
              if (x.cajoneras > 0) desplegable<int>('Cajones', x.cajones, const {2: '2', 3: '3 (estándar)', 4: '4'}, (v) => _c(() => x.cajones = v)),
            ]),
            if (!rapido) ...[
              filaCampos([
                desplegable<double>('Fondo de inferiores', x.fondoInferior, {
                  24: '24″ (estándar)',
                  23: '23″',
                  20: '20″',
                  18: '18″',
                  15: '15″',
                  12: '12″',
                }, (v) => _c(() => x.fondoInferior = v)),
                CampoNum('Otro hueco (lavavajillas)', x.huecoInferior, (v) => _c(() => x.huecoInferior = v), sufijo: 'in'),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Bases de puerta alta (estándar)'),
                subtitle: const Text('Apagado: bases de cajón y puerta'),
                value: x.puertaAlta,
                onChanged: (v) => _c(() => x.puertaAlta = v),
              ),
              if (x.tarja > 0)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Tarja con antifugas (estándar)'),
                  value: x.tarjaAntifugas,
                  onChanged: (v) => _c(() => x.tarjaAntifugas = v),
                ),
            ],
          ],
        ],
      ),
      seccion(
        'arriba',
        'Arriba',
        resumen: _textoArriba(),
        hijos: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Gabinetes superiores'),
            value: x.superiores,
            onChanged: (v) => _c(() => x.superiores = v),
          ),
          if (x.superiores) ...[
            filaCampos([
              if (!rapido)
                desplegable<double>(
                  'Fondo',
                  x.fondoSuperior,
                  {12: '12″ (estándar)', 15: '15″', 24: '24″'},
                  (v) => _c(() {
                    x.fondoSuperior = v;
                    final altos = _altos(v);
                    if (!altos.contains(x.altoSuperior)) x.altoSuperior = altos.first;
                  }),
                ),
              desplegable<double>('Alto de superiores', x.altoSuperior, {
                for (final a in _altos(x.fondoSuperior)) a: a == 36 ? '36″ (estándar)' : '${numero(a)}″',
              }, (v) => _c(() => x.altoSuperior = v)),
            ]),
            CampoNum('Espacio sin superiores (campana, ventana)', x.sinSuperior, (v) => _c(() => x.sinSuperior = v), sufijo: 'in'),
          ],
        ],
      ),
      seccion(
        'repisas',
        'Ménsulas y repisas',
        resumen: x.repisas.where((r) => r.cant > 0).isEmpty ? 'Este muro no lleva' : x.repisas.where((r) => r.cant > 0).map((r) => r.texto).join(' · '),
        ayuda: 'Márcalas si una parte de este muro lleva ménsulas o repisas en lugar de gabinetes.',
        hijos: [
          for (final (i, r) in x.repisas.indexed)
            TarjetaRepisa(
              key: ObjectKey(r),
              modelo: m,
              repisa: r,
              acabadoProyecto: widget.acabado,
              onCambio: _c,
              onBorrar: () => _c(() => x.repisas.removeAt(i)),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (tipo, texto, icono) in const [('mensula', 'Agregar ménsulas', Icons.horizontal_rule), ('repisa', 'Agregar repisas', Icons.shelves)])
                ActionChip(
                  avatar: Icon(icono, size: 18, color: cVerde),
                  label: Text(texto),
                  backgroundColor: cLimaSuave,
                  side: const BorderSide(color: Color(0xFFC9DE8F)),
                  onPressed: () => _c(() => x.repisas.add(RepisaMuro(tipo: tipo, fondo: x.fondoSuperior == 24 ? 12 : x.fondoSuperior))),
                ),
            ],
          ),
        ],
      ),
      if (!rapido)
        seccion(
          'cierre',
          'Cierre y complementos',
          resumen: [
            switch (x.cierre) {
              'Lento' => 'Cierre lento',
              'Ninguno' => 'Sin cierre',
              _ => 'Cierre sencillo',
            },
            if (x.costadosAuto) 'costados automáticos',
            if (x.ajustesAuto) 'ajustes de 3″',
            if (x.superiores && x.vistaTecho) 'vista al techo',
          ].join(' · '),
          hijos: [
            desplegable<String>('Cierre', x.cierre, {'Estándar': 'Sencillo (estándar)', 'Lento': 'Lento', 'Ninguno': 'Ninguno'}, (v) => _c(() => x.cierre = v)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Costados automáticos (refri y lados visibles)'),
              value: x.costadosAuto,
              onChanged: (v) => _c(() => x.costadosAuto = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Ajustes de 3″ en las puntas contra pared o hueco'),
              value: x.ajustesAuto,
              onChanged: (v) => _c(() => x.ajustesAuto = v),
            ),
            if (x.superiores)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Vista al techo arriba de los superiores'),
                value: x.vistaTecho,
                onChanged: (v) => _c(() => x.vistaTecho = v),
              ),
          ],
        ),
      if (rapido)
        seccion(
          'modulos',
          'Estándares que se usan',
          resumen: 'Lo que la app da por hecho en este muro',
          hijos: [Text(x.estandares(m).isEmpty ? 'Ninguno todavía.' : x.estandares(m).join(' · '))],
        )
      else
        seccion(
          'modulos',
          'Módulos que salen',
          resumen: modulos.isEmpty ? 'Ninguno todavía' : 'Lista de gabinetes, costados y ajustes',
          hijos: [
            Text(modulos.isEmpty ? 'Ninguno todavía.' : modulos),
            for (final n in previa.notas) Text('• $n', style: tt.bodySmall),
          ],
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(x.nombre.isEmpty ? 'Muro' : x.nombre),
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
