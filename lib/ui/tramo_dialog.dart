import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'formato.dart';

/// Abre el editor de un tramo. Devuelve el tramo editado o null si se cancela.
Future<Tramo?> editarTramo(BuildContext context, Modelo m, Tramo t, Acabado acabadoProyecto) {
  final ancho = MediaQuery.of(context).size.width;
  final pagina = _TramoEditor(m: m, original: t, acabadoProyecto: acabadoProyecto);
  if (ancho < 700) {
    return Navigator.of(context).push<Tramo>(MaterialPageRoute(builder: (_) => pagina, fullscreenDialog: true));
  }
  return showDialog<Tramo>(
    context: context,
    builder: (_) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640, maxHeight: 820), child: pagina)),
  );
}

class _TramoEditor extends StatefulWidget {
  final Modelo m;
  final Tramo original;
  final Acabado acabadoProyecto;
  const _TramoEditor({required this.m, required this.original, required this.acabadoProyecto});
  @override
  State<_TramoEditor> createState() => _TramoEditorState();
}

class _TramoEditorState extends State<_TramoEditor> {
  late Tramo t;
  late Despiece desp;
  late final TextEditingController _nombre, _pies, _pulg, _ancho, _alto, _cant, _esp;

  @override
  void initState() {
    super.initState();
    t = Tramo.fromJson(widget.original.toJson());
    desp = Despiece(widget.m);
    final ft = (t.largoPulg / 12).floor();
    _nombre = TextEditingController(text: t.nombre);
    _pies = TextEditingController(text: t.largoPulg > 0 ? '$ft' : '');
    _pulg = TextEditingController(text: t.largoPulg > 0 ? numero(t.largoPulg - ft * 12) : '');
    _ancho = TextEditingController(text: t.largoPulg > 0 ? numero(t.largoPulg) : '');
    _alto = TextEditingController(text: numero(t.alto));
    _cant = TextEditingController(text: numero(t.cant));
    _esp = TextEditingController(text: numero(t.espesorMensula));
    if ((t.tipo == TipoTramo.torre && t.clave == 0) && desp.torres.isNotEmpty) t.clave = desp.torres.first.clave;
    if (t.tipo == TipoTramo.pieza && t.clave == 0) t.clave = desp.piezas.first.clave;
    if (t.tipo == TipoTramo.panel && t.clave == 0) {
      final pa = desp.paneles.where((p) => p.codigo == 'PA1C');
      t.clave = pa.isNotEmpty ? pa.first.clave : desp.paneles.first.clave;
    }
    if (t.tipo == TipoTramo.superior) {
      final altos = desp.altosSuperiores(t.fondo);
      if (!altos.contains(t.alto)) t.alto = altos.contains(30) ? 30 : altos.first;
    }
  }

  double _n(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.')) ?? 0;

  void _largo() {
    setState(() => t.largoPulg = _n(_pies) * 12 + _n(_pulg));
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final ac = t.acabado ?? widget.acabadoProyecto;
    final previa = desp.desglosar([t], widget.acabadoProyecto);
    final lineal = t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.superior || t.tipo == TipoTramo.isla;
    final tarjas = <int, String>{0: 'Sin tarja'};
    for (final p in m.catalogo) {
      final mt = RegExp(r'^SB(\d+)$').firstMatch(p.codigo.trim());
      if (mt != null) tarjas[int.parse(mt.group(1)!)] = 'Tarja ${mt.group(1)}"';
    }
    final campos = <Widget>[
      TextField(controller: _nombre, decoration: const InputDecoration(labelText: 'Nombre (ej. Muro estufa)'), onChanged: (v) => t.nombre = v),
      const SizedBox(height: 12),
      if (lineal) ...[
        Row(children: [
          Expanded(child: _numField(_pies, 'Largo (pies)', _largo)),
          const SizedBox(width: 10),
          Expanded(child: _numField(_pulg, '+ pulgadas', _largo)),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Longitud neta: ${piesPulgadas(t.largoPulg)} = ${numero(t.largoPulg)}" = ${numero(t.largoPies)} ft',
              style: const TextStyle(fontSize: 12)),
        ),
        const SizedBox(height: 12),
      ],
      if (t.tipo == TipoTramo.inferior)
        desplegable<double>('Fondo', t.fondo, {24: '24" (estándar)', 18: '18"', 12: '12"'}, (v) => setState(() => t.fondo = v)),
      if (t.tipo == TipoTramo.superior) ...[
        Row(children: [
          Expanded(
            child: desplegable<double>('Fondo', t.fondo, {12: '12"', 24: '24"'}, (v) {
              setState(() {
                t.fondo = v;
                final altos = desp.altosSuperiores(v);
                if (!altos.contains(t.alto)) t.alto = altos.first;
              });
            }),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: desplegable<double>('Alto del casco', t.alto,
                {for (final a in desp.altosSuperiores(t.fondo)) a: '${numero(a)}"'}, (v) => setState(() => t.alto = v)),
          ),
        ]),
      ],
      if (t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.isla) ...[
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: desplegable<int>('Tarja', t.tarja, tarjas, (v) => setState(() => t.tarja = v))),
          const SizedBox(width: 10),
          Expanded(child: _contador('Cajoneras 18"', t.cajoneras, (v) => setState(() => t.cajoneras = v))),
        ]),
        if (t.tipo == TipoTramo.inferior) ...[
          const SizedBox(height: 12),
          _contador('Esquineros 36" × 36"', t.esquineros, (v) => setState(() => t.esquineros = v)),
        ],
      ],
      if (t.tipo == TipoTramo.isla) ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Panel trasero (vista)'),
          value: t.panelTrasero,
          onChanged: (v) => setState(() => t.panelTrasero = v),
        ),
        _contador('Costados de panel', t.costados, (v) => setState(() => t.costados = v)),
      ],
      if (t.tipo == TipoTramo.torre || t.tipo == TipoTramo.pieza) ...[
        desplegable<int>(
          t.tipo == TipoTramo.torre ? 'Modelo de torre' : 'Pieza',
          t.clave,
          {for (final p in (t.tipo == TipoTramo.torre ? desp.torres : desp.piezas)) p.clave: '${p.codigo} · ${p.descripcion}'},
          (v) => setState(() => t.clave = v),
        ),
        const SizedBox(height: 12),
        _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant))),
      ],
      if (t.tipo == TipoTramo.panel) ...[
        desplegable<int>('Tipo', t.clave, {for (final p in desp.paneles) p.clave: '${p.codigo} · ${p.descripcion}'},
            (v) => setState(() => t.clave = v)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _numField(_ancho, 'Ancho (pulg)', () => setState(() => t.largoPulg = _n(_ancho)))),
          const SizedBox(width: 10),
          Expanded(child: _numField(_alto, 'Alto (pulg)', () => setState(() => t.alto = _n(_alto)))),
          const SizedBox(width: 10),
          Expanded(child: _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant)))),
        ]),
        if (m.porClave[t.clave]?.codigo == 'ME') ...[
          const SizedBox(height: 12),
          _numField(_esp, 'Espesor de ménsula (pulg)', () => setState(() => t.espesorMensula = _n(_esp))),
        ],
      ],
      if (t.tipo != TipoTramo.panel) ...[
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: desplegable<String>('Cierre', t.cierre, {'Estándar': 'Sencillo (estándar)', 'Lento': 'Lento', 'Ninguno': 'Ninguno'},
                (v) => setState(() => t.cierre = v)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: desplegable<String>('Puertas / frentes', t.frente,
                {'Estándar': 'Estándar', 'Sobrada': 'Sobrada', 'Ninguna': 'Sin frentes'}, (v) => setState(() => t.frente = v)),
          ),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Interior en color (no blanco)'),
          value: t.interiorColor,
          onChanged: (v) => setState(() => t.interiorColor = v),
        ),
      ],
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Acabado distinto al del proyecto'),
        value: t.acabado != null,
        onChanged: (v) => setState(() => t.acabado = v ? widget.acabadoProyecto.copia() : null),
      ),
      if (t.acabado != null) AcabadoEditor(modelo: m, acabado: ac, onChanged: (a) => setState(() => t.acabado = a)),
      const Divider(height: 28),
      Text('Se cotiza como:', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
      if (previa.gabinetes.isEmpty && previa.paneles.isEmpty) const Text('Captura las medidas para ver los módulos.'),
      for (final g in previa.gabinetes)
        Text('• ${numero(g.cant)} × ${m.porClave[g.clave]?.codigo} — ${m.porClave[g.clave]?.descripcion}'),
      for (final p in previa.paneles)
        Text('• ${numero(p.cant)} × ${m.porClave[p.clave]?.codigo} ${numero(p.ancho)}" × ${numero(p.alto)}"'),
      for (final n in previa.notas) Text(n, style: const TextStyle(color: Colors.orange)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(t.tipo.titulo),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, t), child: const Text('Guardar')),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: campos),
    );
  }

  Widget _numField(TextEditingController c, String label, VoidCallback onChanged) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => onChanged(),
      );

  Widget _contador(String label, int v, ValueChanged<int> onChanged) => InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Row(children: [
          IconButton(visualDensity: VisualDensity.compact, onPressed: v > 0 ? () => onChanged(v - 1) : null, icon: const Icon(Icons.remove)),
          Expanded(child: Text('$v', textAlign: TextAlign.center)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () => onChanged(v + 1), icon: const Icon(Icons.add)),
        ]),
      );
}
