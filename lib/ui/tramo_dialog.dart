import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/especial.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'barra.dart';
import 'formato.dart';
import 'repisas.dart';

/// Abre el editor de un tramo. Devuelve el tramo editado o null si se cancela.
Future<Tramo?> editarTramo(BuildContext context, Modelo m, Tramo t, Acabado acabadoProyecto) {
  final ancho = MediaQuery.of(context).size.width;
  final pagina = _TramoEditor(m: m, original: t, acabadoProyecto: acabadoProyecto);
  if (ancho < 700) {
    return Navigator.of(context).push<Tramo>(MaterialPageRoute(builder: (_) => pagina, fullscreenDialog: true));
  }
  return showDialog<Tramo>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640, maxHeight: 820), child: pagina),
    ),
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
  late final TextEditingController _nombre, _ancho, _alto, _cant, _esp, _fondo;

  @override
  void initState() {
    super.initState();
    t = Tramo.fromJson(widget.original.toJson());
    desp = Despiece(widget.m);
    _nombre = TextEditingController(text: t.nombre);
    _ancho = TextEditingController(text: t.largoPulg > 0 ? numero(t.largoPulg) : '');
    _alto = TextEditingController(text: numero(t.alto));
    _cant = TextEditingController(text: numero(t.cant));
    _esp = TextEditingController(text: numero(t.espesorMensula));
    _fondo = TextEditingController(text: numero(t.fondo));
    if (t.tipo == TipoTramo.complemento && t.clave == 0) t.clave = 340;
    if ((t.tipo == TipoTramo.torre && t.clave == 0) && desp.torres.isNotEmpty) t.clave = desp.torres.first.clave;
    if (t.tipo == TipoTramo.pieza && t.clave == 0) t.clave = desp.piezas.first.clave;
    if (t.tipo == TipoTramo.panel && t.clave == 0) {
      final pa = desp.paneles.where((p) => p.codigo == 'PA1C');
      t.clave = pa.isNotEmpty ? pa.first.clave : desp.paneles.first.clave;
    }
    if (t.tipo == TipoTramo.superior) {
      final altos = _altos(t.fondo);
      if (!altos.contains(t.alto)) t.alto = altos.contains(30) ? 30 : altos.first;
    }
  }

  /// Altos de superiores del catálogo; con un fondo fuera de catálogo se usan los de 12″.
  List<double> _altos(double fondo) {
    final a = desp.altosSuperiores(fondo);
    return a.isNotEmpty ? a : desp.altosSuperiores(12);
  }

  double _n(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.')) ?? 0;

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
      TextField(
        controller: _nombre,
        decoration: const InputDecoration(labelText: 'Nombre (ej. Muro estufa)'),
        onChanged: (v) => t.nombre = v,
      ),
      const SizedBox(height: 12),
      if (lineal) ...[_numField(_ancho, 'Largo neto (pulgadas)', () => setState(() => t.largoPulg = _n(_ancho))), const SizedBox(height: 12)],
      if (t.tipo == TipoTramo.isla) ...[
        CintaIsla(modelo: m, tramo: t),
        const SizedBox(height: 10),
        desplegable<double>('Fondo del gabinete', t.fondo, {24.0: '24″', 12.0: '12″'}, (v) {
          setState(() {
            t.fondo = v;
            if (v < 24) {
              t
                ..tarja = 0
                ..parrilla = 0
                ..cajoneras = 0;
            }
          });
        }),
      ],
      if (t.tipo == TipoTramo.inferior)
        desplegable<double>('Fondo', t.fondo, {
          24: '24" (estándar)',
          23: '23"',
          20: '20"',
          18: '18"',
          15: '15"',
          12: '12"',
        }, (v) => setState(() => t.fondo = v)),
      if (t.tipo == TipoTramo.superior) ...[
        Row(
          children: [
            Expanded(
              child: desplegable<double>('Fondo', t.fondo, {12: '12" (estándar)', 15: '15"', 24: '24"'}, (v) {
                setState(() {
                  t.fondo = v;
                  final altos = _altos(v);
                  if (!altos.contains(t.alto)) t.alto = altos.first;
                });
              }),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: desplegable<double>('Alto del casco', t.alto, {for (final a in _altos(t.fondo)) a: '${numero(a)}"'}, (v) => setState(() => t.alto = v)),
            ),
          ],
        ),
      ],
      if (t.tipo == TipoTramo.isla && t.fondo < 24)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Para tarja, parrilla o cajoneras, la isla debe ser de 24″.', style: Theme.of(context).textTheme.bodySmall),
        )
      else if (t.tipo == TipoTramo.inferior || t.tipo == TipoTramo.isla) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: desplegable<int>('Tarja', t.tarja, tarjas, (v) => setState(() => t.tarja = v))),
            const SizedBox(width: 10),
            Expanded(child: desplegable<int>('Parrilla', t.parrilla, opcionesParrilla, (v) => setState(() => t.parrilla = v))),
          ],
        ),
        const SizedBox(height: 12),
        _contador('Cajoneras de ${numero(t.anchoCajonera)}″', t.cajoneras, (v) => setState(() => t.cajoneras = v)),
        if (t.tipo == TipoTramo.inferior) ...[
          const SizedBox(height: 12),
          _contador('Esquineros 36" × 36"', t.esquineros, (v) => setState(() => t.esquineros = v)),
        ],
      ],
      if (t.tipo == TipoTramo.isla) ...[
        ...camposNivel(
          nivel: t.segundoNivel,
          alto: t.altoNivel,
          fondo: t.fondoNivel,
          vuelo: t.vuelo,
          onChanged: ({nivel, alto, fondo, vuelo}) => setState(() {
            t
              ..segundoNivel = nivel ?? t.segundoNivel
              ..altoNivel = alto ?? t.altoNivel
              ..fondoNivel = fondo ?? t.fondoNivel
              ..vuelo = vuelo ?? t.vuelo;
          }),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Panel trasero (vista)'),
          value: t.panelTrasero,
          onChanged: (v) => setState(() => t.panelTrasero = v),
        ),
        _contador('Costados de panel', t.costados, (v) => setState(() => t.costados = v)),
      ],
      if (t.tipo == TipoTramo.torre || t.tipo == TipoTramo.pieza) ...[
        desplegable<int>(t.tipo == TipoTramo.torre ? 'Modelo de torre' : 'Pieza', t.clave, {
          for (final p in (t.tipo == TipoTramo.torre ? desp.torres : desp.piezas)) p.clave: '${p.codigo} · ${p.descripcion}',
        }, (v) => setState(() => t.clave = v)),
        const SizedBox(height: 12),
        _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant))),
      ],
      if (t.tipo == TipoTramo.especial) ...[
        desplegable<String>('Tipo de gabinete', t.tipoGab, tiposEspecial, (v) => setState(() => t.tipoGab = v)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _numField(_ancho, 'Ancho (pulg)', () => setState(() => t.largoPulg = _n(_ancho)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_alto, 'Alto (pulg)', () => setState(() => t.alto = _n(_alto)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_fondo, 'Fondo (pulg)', () => setState(() => t.fondo = _n(_fondo)))),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _contador('Puertas', t.puertas, (v) => setState(() => t.puertas = v))),
            const SizedBox(width: 10),
            Expanded(child: _contador('Cajones', t.cajoneras, (v) => setState(() => t.cajoneras = v))),
            const SizedBox(width: 10),
            Expanded(child: _contador('Entrepaños', t.entrepanos, (v) => setState(() => t.entrepanos = v))),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Sin puertas ni cajones = nicho abierto. Se calcula con las fórmulas de "Gab. Esp." del Excel.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant)))),
            const SizedBox(width: 10),
            Expanded(child: _contador('Tubos para colgar', t.tubos, (v) => setState(() => t.tubos = v))),
          ],
        ),
      ],
      if (t.tipo == TipoTramo.refri) ...[
        Center(child: DibujoRefri(tramo: t)),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _numField(_ancho, 'Ancho del refri (pulg)', () => setState(() => t.largoPulg = _n(_ancho)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_alto, 'Alto total (pulg)', () => setState(() => t.alto = _n(_alto)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_fondo, 'Fondo (pulg)', () => setState(() => t.fondo = _n(_fondo)))),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: desplegable<double>('Gabinete de encima', t.altoSuperiorRefri, {
                0: 'Sin gabinete',
                for (final a in [12.0, 15.0, 18.0, 21.0, 24.0]) a: a == 18 ? '18″ (estándar)' : '${numero(a)}″',
              }, (v) => setState(() => t.altoSuperiorRefri = v)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: desplegable<int>('Costados', t.costados, const {
                2: '2 (estándar)',
                1: '1, el otro va a pared',
                0: 'Sin costados',
              }, (v) => setState(() => t.costados = v)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant))),
      ],
      if (t.tipo == TipoTramo.complemento) ...[
        desplegable<int>('Tipo', t.clave, const {338: 'Zoclo de aluminio', 340: 'Ajuste', 341: 'Vista'}, (v) => setState(() => t.clave = v)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _numField(_ancho, 'Largo o ancho (pulg)', () => setState(() => t.largoPulg = _n(_ancho)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_alto, 'Alto (pulg)', () => setState(() => t.alto = _n(_alto)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant)))),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Los muros ya agregan ajustes y vistas solos. Aquí van los que falten (refri, barra, nichos).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
      if (t.tipo == TipoTramo.repisa) ...[
        SelectorRepisa(mensula: t.esMensula, onChanged: (v) => setState(() => t.clave = v ? claveMensula : claveRepisa)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _numField(_ancho, 'Largo (pulg)', () => setState(() => t.largoPulg = _n(_ancho)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_fondo, 'Fondo (pulg)', () => setState(() => t.fondo = _n(_fondo)))),
            if (t.esMensula) ...[
              const SizedBox(width: 10),
              Expanded(child: _numField(_esp, 'Grosor (pulg)', () => setState(() => t.espesorMensula = _n(_esp)))),
            ],
            const SizedBox(width: 10),
            Expanded(child: _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant)))),
          ],
        ),
        if (!t.esMensula)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Con soportes L'),
            subtitle: const Text('Apágalo si va fija entre dos muebles o costados.'),
            value: t.soportes,
            onChanged: (v) => setState(() => t.soportes = v),
          ),
      ],
      if (t.tipo == TipoTramo.panel) ...[
        desplegable<int>('Tipo', t.clave, {
          for (final p in desp.paneles.where((p) => p.codigo != 'ME' || p.clave == t.clave)) p.clave: '${p.codigo} · ${p.descripcion}',
        }, (v) => setState(() => t.clave = v)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _numField(_ancho, 'Ancho (pulg)', () => setState(() => t.largoPulg = _n(_ancho)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_alto, 'Alto (pulg)', () => setState(() => t.alto = _n(_alto)))),
            const SizedBox(width: 10),
            Expanded(child: _numField(_cant, 'Cantidad', () => setState(() => t.cant = _n(_cant)))),
          ],
        ),
        if (m.porClave[t.clave]?.codigo == 'ME') ...[
          const SizedBox(height: 12),
          _numField(_esp, 'Espesor de ménsula (pulg)', () => setState(() => t.espesorMensula = _n(_esp))),
        ],
      ],
      if (t.tipo != TipoTramo.panel && t.tipo != TipoTramo.complemento && t.tipo != TipoTramo.repisa) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: desplegable<String>('Cierre', t.cierre, {
                'Estándar': 'Sencillo (estándar)',
                'Lento': 'Lento',
                'Ninguno': 'Ninguno',
              }, (v) => setState(() => t.cierre = v)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: desplegable<String>('Puertas / frentes', t.frente, {
                'Estándar': 'Estándar',
                'Sobrada': 'Sobrada',
                'Ninguna': 'Abierta (sin puertas)',
              }, (v) => setState(() => t.frente = v)),
            ),
          ],
        ),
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
      if (previa.gabinetes.isEmpty && previa.paneles.isEmpty && previa.complementos.isEmpty) const Text('Captura las medidas para ver los módulos.'),
      for (final g in previa.gabinetes)
        Text('• ${numero(g.cant)} × ${(g.pieza ?? m.porClave[g.clave])?.codigo} — ${(g.pieza ?? m.porClave[g.clave])?.descripcion}'),
      for (final c in previa.complementos) Text('• ${numero(c.cant)} × ${m.porClave[c.clave]?.descripcion} ${numero(c.ancho)}" × ${numero(c.alto)}"'),
      for (final p in previa.paneles) Text('• ${numero(p.cant)} × ${m.porClave[p.clave]?.codigo} ${numero(p.ancho)}" × ${numero(p.alto)}"'),
      for (final n in previa.notas) Text(n, style: const TextStyle(color: Colors.orange)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(t.tipo.titulo),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
              onPressed: () => Navigator.pop(context, t),
              child: const Text('Guardar'),
            ),
          ),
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
    child: Row(
      children: [
        IconButton(visualDensity: VisualDensity.compact, onPressed: v > 0 ? () => onChanged(v - 1) : null, icon: const Icon(Icons.remove)),
        Expanded(child: Text('$v', textAlign: TextAlign.center)),
        IconButton(visualDensity: VisualDensity.compact, onPressed: () => onChanged(v + 1), icon: const Icon(Icons.add)),
      ],
    ),
  );
}
