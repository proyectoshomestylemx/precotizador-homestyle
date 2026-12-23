import 'package:material_ui/material_ui.dart';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/muros.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'estilo.dart';
import 'extras_editor.dart';
import 'formato.dart';
import 'repisas.dart';

const _colores = {
  'inferior': Color(0xFFF4B99A),
  'superior': Color(0xFFCDB7EE),
  'esquinero': Color(0xFFA9D8EE),
  'torre': Color(0xFFBFE3B0),
  'hueco': Color(0xFFE9ECEF),
  'repisa': Color(0xFFF6DC8A),
};

/// Cinta del muro: un renglón por altura, cada tramo de su color y ancho real.
class CintaMuro extends StatelessWidget {
  final Modelo modelo;
  final Muro muro;
  const CintaMuro({super.key, required this.modelo, required this.muro});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget fila(String titulo, List<Segmento> segs) {
      final total = segs.fold(0.0, (a, s) => a + s.ancho.clamp(0, 1e9));
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 2),
            Container(
              height: 40,
              decoration: BoxDecoration(
                border: Border.all(color: cs.onSurface, width: 1.2),
                borderRadius: BorderRadius.circular(3),
              ),
              child: total <= 0
                  ? const Center(child: Text('Captura la medida del muro'))
                  : Row(
                      children: [
                        for (final (i, s) in segs.indexed)
                          if (s.ancho > 0)
                            Expanded(
                              flex: (s.ancho * 10).round().clamp(1, 1 << 30),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: s.clase == 'esquina' ? cs.surfaceContainerHighest : (_colores[s.clase] ?? cs.surface),
                                  border: i == segs.length - 1 ? null : Border(right: BorderSide(color: cs.onSurface, width: 1.2)),
                                ),
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${numero(s.ancho)}″',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: _colores.containsKey(s.clase) ? const Color(0xFF1B2530) : cs.onSurface,
                                        ),
                                      ),
                                      Text(
                                        s.nombre,
                                        style: TextStyle(fontSize: 11, color: _colores.containsKey(s.clase) ? const Color(0xFF1B2530) : cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fila('Arriba · ${numero(muro.largo)}″', muro.cinta(modelo, abajo: false)),
        fila('Abajo · ${numero(muro.largo)}″', muro.cinta(modelo, abajo: true)),
      ],
    );
  }
}

Future<Muro?> editarMuro(BuildContext context, Modelo m, Muro x, Acabado acabado, {bool rapido = false}) {
  final ancho = MediaQuery.of(context).size.width;
  final pagina = _MuroEditor(m: m, original: x, acabado: acabado, rapido: rapido);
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
  const _MuroEditor({required this.m, required this.original, required this.acabado, this.rapido = false});
  @override
  State<_MuroEditor> createState() => _MuroEditorState();
}

class _MuroEditorState extends State<_MuroEditor> {
  late Muro x = Muro.fromJson(widget.original.toJson());
  late final Despiece desp = Despiece(widget.m);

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
          CampoNum('Ancho del hueco', p.ancho, (v) => _c(() => p.ancho = v), sufijo: 'in'),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Es refri: costados y superior encima'),
            value: p.refri,
            onChanged: (v) => _c(() => p.refri = v ?? false),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final rapido = widget.rapido;
    final tt = Theme.of(context).textTheme;
    final tarjas = <int, String>{0: 'Sin tarja'};
    for (final p in m.catalogo) {
      final mt = RegExp(r'^SBA?(\d+)$').firstMatch(p.codigo.trim());
      if (mt != null) {
        final n = int.parse(mt.group(1)!);
        tarjas[n] = n == 36 ? 'Tarja de 36″ (estándar)' : 'Tarja de $n″';
      }
    }
    final previa = desp.desglosar(x.tramos(m), widget.acabado);
    Widget zona(String t, [String? ayuda]) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          if (ayuda != null) Text(ayuda, style: tt.bodySmall),
        ],
      ),
    );
    final campos = <Widget>[
      TextField(
        controller: _nombre,
        decoration: const InputDecoration(labelText: 'Nombre (ej. Muro tarja, muro estufa)'),
        onChanged: (v) => x.nombre = v,
      ),
      zona('Medida total, de pared a pared'),
      CampoNum('Largo total', x.largo, (v) => _c(() => x.largo = v), sufijo: 'pulgadas', key: const ValueKey('mi')),
      const SizedBox(height: 12),
      CintaMuro(modelo: m, muro: x),
      for (final a in x.avisos(m)) Text('• $a', style: TextStyle(color: Theme.of(context).colorScheme.error)),
      zona('¿Qué hay en cada punta?', 'En una esquina, el esquinero se cobra en un solo muro; en el otro marca que va en el otro muro.'),
      filaCampos([_punta('Punta izquierda', x.izquierda), _punta('Punta derecha', x.derecha)]),
      zona('Abajo'),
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
      zona('Arriba'),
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
      zona('Ménsulas y repisas', 'Márcalas si una parte de este muro lleva ménsulas o repisas en lugar de gabinetes.'),
      for (final (i, r) in x.repisas.indexed)
        TarjetaRepisa(key: ObjectKey(r), modelo: m, repisa: r, acabadoProyecto: widget.acabado, onCambio: _c, onBorrar: () => _c(() => x.repisas.removeAt(i))),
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
      if (!rapido) ...[
        zona('Cierre y complementos'),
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
        if (x.superiores && x.puntas.any((pt) => pt.tipo == TipoPunta.esquinero || pt.tipo == TipoPunta.esquinaOtroMuro))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('Esquinero de arriba (EW24, ocupa 24″ en cada muro)'),
            value: x.esquineroSuperior,
            onChanged: (v) => _c(() => x.esquineroSuperior = v),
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
      zona(rapido ? 'Estándares que se usan' : 'Módulos que salen'),
      if (rapido)
        Text(x.estandares(m).isEmpty ? 'Ninguno todavía.' : x.estandares(m).join(' · '))
      else
        Text(
          previa.gabinetes.isEmpty && previa.paneles.isEmpty
              ? 'Ninguno todavía.'
              : [
                  ...previa.gabinetes.map((g) => '${numero(g.cant)} × ${(g.pieza ?? m.porClave[g.clave])?.codigo ?? '?'}'),
                  ...previa.paneles
                      .where((c) => !c.origen.contains('· ménsulas') && !c.origen.contains('· repisas'))
                      .map((c) => '${numero(c.cant)} × costado ${numero(c.ancho)}″ × ${numero(c.alto)}″'),
                  ...x.repisas.where((r) => r.cant > 0).map((r) => r.texto),
                  ...previa.complementos.map((c) => '${numero(c.cant)} × ${m.porClave[c.clave]?.descripcion ?? '?'}'),
                ].join(' · '),
        ),
      if (!rapido)
        for (final n in previa.notas) Text('• $n', style: tt.bodySmall),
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
