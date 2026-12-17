import 'package:material_ui/material_ui.dart';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/muros.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'extras_editor.dart';
import 'formato.dart';

const _colores = {
  'inferior': Color(0xFFF4B99A),
  'superior': Color(0xFFCDB7EE),
  'esquinero': Color(0xFFA9D8EE),
  'torre': Color(0xFFBFE3B0),
  'hueco': Color(0xFFE9ECEF),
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 2),
          Container(
            height: 40,
            decoration: BoxDecoration(border: Border.all(color: cs.onSurface, width: 1.2), borderRadius: BorderRadius.circular(3)),
            child: total <= 0
                ? const Center(child: Text('Captura la medida del muro'))
                : Row(children: [
                    for (final (i, s) in segs.indexed)
                      if (s.ancho > 0)
                        Expanded(
                          flex: (s.ancho * 10).round().clamp(1, 1 << 30),
                          child: Container(
                            decoration: BoxDecoration(
                              color: s.clase == 'esquina'
                                  ? cs.surfaceContainerHighest
                                  : (_colores[s.clase] ?? cs.surface),
                              border: i == segs.length - 1 ? null : Border(right: BorderSide(color: cs.onSurface, width: 1.2)),
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Text('${numero(s.ancho)}″',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: _colores.containsKey(s.clase) ? const Color(0xFF1B2530) : cs.onSurface)),
                                Text(s.nombre,
                                    style: TextStyle(
                                        fontSize: 11, color: _colores.containsKey(s.clase) ? const Color(0xFF1B2530) : cs.onSurfaceVariant)),
                              ]),
                            ),
                          ),
                        ),
                  ]),
          ),
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      fila('Arriba · ${numero(muro.largo)}″', muro.cinta(modelo, abajo: false)),
      fila('Abajo · ${numero(muro.largo)}″', muro.cinta(modelo, abajo: true)),
    ]);
  }
}

Future<Muro?> editarMuro(BuildContext context, Modelo m, Muro x, Acabado acabado) {
  final ancho = MediaQuery.of(context).size.width;
  final pagina = _MuroEditor(m: m, original: x, acabado: acabado);
  if (ancho < 700) {
    return Navigator.of(context).push<Muro>(MaterialPageRoute(builder: (_) => pagina, fullscreenDialog: true));
  }
  return showDialog<Muro>(
    context: context,
    builder: (_) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680, maxHeight: 860), child: pagina)),
  );
}

class _MuroEditor extends StatefulWidget {
  final Modelo m;
  final Muro original;
  final Acabado acabado;
  const _MuroEditor({required this.m, required this.original, required this.acabado});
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
    final torres = {for (final t in desp.torres) t.clave: '${t.codigo} · ${t.descripcion}'};
    if (p.tipo == TipoPunta.torre && !torres.containsKey(p.clave) && torres.isNotEmpty) {
      final pref = desp.torres.where((t) => t.codigo == 'PA3690');
      p.clave = pref.isNotEmpty ? pref.first.clave : torres.keys.first;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      desplegable<TipoPunta>(titulo, p.tipo, {for (final t in TipoPunta.values) t: t.titulo}, (v) => _c(() => p.tipo = v)),
      if (p.tipo == TipoPunta.torre) ...[
        const SizedBox(height: 8),
        desplegable<int>('Torre', p.clave, torres, (v) => _c(() => p.clave = v)),
      ],
      if (p.tipo == TipoPunta.hueco) ...[
        const SizedBox(height: 8),
        CampoNum('Ancho del hueco', p.ancho, (v) => _c(() => p.ancho = v), sufijo: 'in'),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final tt = Theme.of(context).textTheme;
    final tarjas = <int, String>{0: 'Sin tarja'};
    for (final p in m.catalogo) {
      final mt = RegExp(r'^SB(\d+)$').firstMatch(p.codigo.trim());
      if (mt != null) tarjas[int.parse(mt.group(1)!)] = 'Tarja ${mt.group(1)}"';
    }
    final ft = (x.largo / 12).floor();
    final previa = desp.desglosar(x.tramos(m), widget.acabado);
    final campos = <Widget>[
      TextField(controller: _nombre, decoration: const InputDecoration(labelText: 'Nombre (ej. Muro A, muro tarja)'), onChanged: (v) => x.nombre = v),
      const SizedBox(height: 12),
      Text('Medida total, de pared a pared', style: tt.titleSmall),
      const SizedBox(height: 8),
      filaCampos([
        CampoNum('Pies', x.largo > 0 ? ft.toDouble() : 0, (v) => _c(() => x.largo = v * 12 + (x.largo - ((x.largo / 12).floor()) * 12)),
            key: const ValueKey('mp')),
        CampoNum('+ pulgadas', x.largo > 0 ? x.largo - ft * 12 : 0, (v) => _c(() => x.largo = ((x.largo / 12).floor()) * 12 + v),
            key: const ValueKey('mi')),
      ]),
      Text('= ${numero(x.largo)}″ (${numero(x.largo / 12)} ft)', style: tt.bodySmall),
      const SizedBox(height: 14),
      CintaMuro(modelo: m, muro: x),
      for (final a in x.avisos(m)) Text('• $a', style: TextStyle(color: Theme.of(context).colorScheme.error)),
      const SizedBox(height: 12),
      Text('¿Qué hay en cada punta?', style: tt.titleSmall),
      const SizedBox(height: 8),
      filaCampos([_punta('Punta izquierda', x.izquierda), _punta('Punta derecha', x.derecha)]),
      Text('La esquina mide 36″ en los dos muros. Cóbrala con “Esquinero” en un muro y marca “Esquina ya cobrada” en el otro.',
          style: tt.bodySmall),
      const Divider(height: 28),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Gabinetes inferiores'),
        value: x.inferiores,
        onChanged: (v) => _c(() => x.inferiores = v),
      ),
      if (x.inferiores) ...[
        filaCampos([
          desplegable<int>('Tarja', x.tarja, tarjas, (v) => _c(() => x.tarja = v)),
          desplegable<int>('Cajoneras 18″', x.cajoneras, {for (var i = 0; i <= 4; i++) i: '$i'}, (v) => _c(() => x.cajoneras = v)),
        ]),
        desplegable<double>('Fondo de inferiores', x.fondoInferior,
            {24: '24″ (estándar)', 23: '23″', 20: '20″', 18: '18″', 15: '15″', 12: '12″'}, (v) => _c(() => x.fondoInferior = v)),
        const SizedBox(height: 10),
        CampoNum('Hueco en medio (estufa libre, lavavajillas)', x.huecoInferior, (v) => _c(() => x.huecoInferior = v), sufijo: 'in'),
        const SizedBox(height: 8),
      ],
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Gabinetes superiores'),
        value: x.superiores,
        onChanged: (v) => _c(() => x.superiores = v),
      ),
      if (x.superiores) ...[
        filaCampos([
          desplegable<double>('Fondo', x.fondoSuperior, {12: '12″ (estándar)', 15: '15″', 24: '24″'}, (v) => _c(() {
                x.fondoSuperior = v;
                final altos = _altos(v);
                if (!altos.contains(x.altoSuperior)) x.altoSuperior = altos.first;
              })),
          desplegable<double>('Alto', x.altoSuperior, {for (final a in _altos(x.fondoSuperior)) a: '${numero(a)}″'},
              (v) => _c(() => x.altoSuperior = v)),
        ]),
        CampoNum('Espacio sin superiores (campana, ventana, repisa)', x.sinSuperior, (v) => _c(() => x.sinSuperior = v), sufijo: 'in'),
        const SizedBox(height: 8),
      ],
      desplegable<String>('Cierre', x.cierre, {'Estándar': 'Sencillo (estándar)', 'Lento': 'Lento', 'Ninguno': 'Ninguno'},
          (v) => _c(() => x.cierre = v)),
      const SizedBox(height: 8),
      Text('Complementos que se agregan solos', style: tt.titleSmall),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ajustes de 3″ en las puntas contra pared o hueco'),
        value: x.ajustesAuto,
        onChanged: (v) => _c(() => x.ajustesAuto = v),
      ),
      if (x.superiores && x.puntas.any((pt) => pt.tipo == TipoPunta.esquinero || pt.tipo == TipoPunta.esquinaOtroMuro))
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Superior de esquina (EW24, ocupa 24″ en cada muro)'),
          value: x.esquineroSuperior,
          onChanged: (v) => _c(() => x.esquineroSuperior = v),
        ),
      if (x.superiores)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Vista al techo arriba de los superiores'),
          value: x.vistaTecho,
          onChanged: (v) => _c(() => x.vistaTecho = v),
        ),
      const SizedBox(height: 14),
      Text('Módulos que salen', style: tt.titleSmall),
      const SizedBox(height: 4),
      Text(previa.gabinetes.isEmpty
          ? 'Ninguno todavía.'
          : [
              ...previa.gabinetes.map((g) => '${numero(g.cant)} × ${(g.pieza ?? m.porClave[g.clave])?.codigo ?? '?'}'),
              ...previa.complementos.map((c) => '${numero(c.cant)} × ${m.porClave[c.clave]?.descripcion ?? '?'}'),
            ].join(' · ')),
      for (final n in previa.notas) Text('• $n', style: tt.bodySmall),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(x.nombre.isEmpty ? 'Muro' : x.nombre),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, x), child: const Text('Guardar')),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: campos),
    );
  }
}

