import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import 'extras_editor.dart';
import 'formato.dart';

class ResultadoView extends StatefulWidget {
  final Modelo modelo;
  final Cotizacion cot;
  final VoidCallback onCambio;
  const ResultadoView({super.key, required this.modelo, required this.cot, required this.onCambio});
  @override
  State<ResultadoView> createState() => _ResultadoViewState();
}

class _ResultadoViewState extends State<ResultadoView> {
  late final TextEditingController _desc = TextEditingController(text: numero(widget.cot.proyecto.descuento));

  @override
  Widget build(BuildContext context) {
    final cot = widget.cot;
    final p = cot.proyecto;
    final r = cot.resultado;
    final pr = cot.precio;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final grupos = <String, List<int>>{};
    for (var i = 0; i < r.partidas.length; i++) {
      grupos.putIfAbsent(r.partidas[i].origen, () => []).add(i);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: cs.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Precio de lista antes de IVA', style: tt.titleSmall),
                Text(dinero(pr.subtotal), style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                // Las mismas tres cotizaciones que se entregan al cliente.
                _fila('Muebles', dinero(cot.precioMuebles)),
                if (cot.precioCubierta != 0)
                  _fila(cot.extras.margenCubierta > 0 ? 'Cubierta (con margen extra)' : 'Cubierta (precio de lista)', dinero(cot.precioCubierta)),
                if (cot.precioExtrasLista != 0) _fila('Extras (precio de lista)', dinero(cot.precioExtrasLista)),
                if (p.descuento != 0) _fila('Descuento', '− ${dinero(p.descuento)}'),
                const SizedBox(height: 6),
                Text(
                  [
                    'Costo de muebles ${dinero(cot.costo)}',
                    if (cot.piesLineales > 0) '${pulgadas(cot.piesLineales * 12)} lineales',
                    if (cot.costoPorPie != null) '${dinero(cot.costoPorPie!)} por pie lineal',
                    '${numero(r.horasProduccion)} h de producción',
                    if (p.incluirInstalacion) '${numero(r.horasInstalacion)} h de instalación',
                  ].join(' · '),
                ),
              ],
            ),
          ),
        ),
        if (cot.avisosMuros.isNotEmpty || r.avisos.isNotEmpty || cot.desglose.notas.isNotEmpty || cot.extras.notas.isNotEmpty)
          Card(
            color: cs.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final n in {...cot.avisosMuros, ...r.avisos, ...cot.desglose.notas, ...cot.extras.notas}) Text('• $n'),
                ],
              ),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Precio', style: tt.titleMedium),
                const SizedBox(height: 10),
                Text('Cadena comercial (0 % = precio igual al costo)', style: tt.bodySmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in _presets.entries)
                      ChoiceChip(
                        label: Text(e.key),
                        selected: _igual(p.cadena, e.value),
                        onSelected: (_) {
                          p.cadena = CadenaComercial.fromJson(e.value.toJson());
                          widget.onCambio();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Plegable(
                  titulo: 'Ajustar porcentajes y descuento',
                  resumen: p.cadena.esCosto && p.descuento == 0
                      ? 'Todo en 0 %: el precio es igual al costo'
                      : 'Adm. ${numero(p.cadena.administracion * 100)} % · reserva ${numero(p.cadena.reserva * 100)} % · '
                            'contribución ${numero(p.cadena.contribucion * 100)} % · ajuste ${numero(p.cadena.ajusteComercial * 100)} %'
                            '${p.descuento != 0 ? ' · descuento ${dinero(p.descuento)}' : ''}',
                  hijos: [
                    filaCampos([
                      CampoNum(
                        'Administración',
                        p.cadena.administracion * 100,
                        (v) => _cad(() => p.cadena.administracion = v / 100),
                        sufijo: '%',
                        vacioEnCero: false,
                      ),
                      CampoNum('Reserva', p.cadena.reserva * 100, (v) => _cad(() => p.cadena.reserva = v / 100), sufijo: '%', vacioEnCero: false),
                    ]),
                    filaCampos([
                      CampoNum(
                        'Contribución',
                        p.cadena.contribucion * 100,
                        (v) => _cad(() => p.cadena.contribucion = v / 100),
                        sufijo: '%',
                        vacioEnCero: false,
                      ),
                      CampoNum(
                        'Ajuste comercial',
                        p.cadena.ajusteComercial * 100,
                        (v) => _cad(() => p.cadena.ajusteComercial = v / 100),
                        sufijo: '%',
                        vacioEnCero: false,
                      ),
                    ]),
                    TextField(
                      controller: _desc,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(labelText: 'Descuento', prefixText: '\$ ', isDense: true),
                      onChanged: (v) {
                        p.descuento = double.tryParse(v.replaceAll(',', '.')) ?? 0;
                        widget.onCambio();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SegmentedButton<double>(
                  segments: [for (final i in widget.modelo.iva) ButtonSegment(value: i, label: Text('IVA ${numero(i * 100)} %'))],
                  selected: {p.tasaIva},
                  onSelectionChanged: (s) {
                    p.tasaIva = s.first;
                    widget.onCambio();
                  },
                ),
                const SizedBox(height: 12),
                _fila('Costo', dinero(pr.costo)),
                if (pr.administracion != 0) _fila('Administración', dinero(pr.administracion)),
                if (pr.reserva != 0) _fila('Reserva', dinero(pr.reserva)),
                if (pr.contribucion != 0) _fila('Contribución', dinero(pr.contribucion)),
                if (pr.ajusteComercial != 0) _fila('Ajuste comercial', dinero(pr.ajusteComercial)),
                if (!p.cadena.esCosto) _fila('Factor sobre costo', '× ${pr.factor.toStringAsFixed(3)}'),
                _fila('Precio de muebles', dinero(pr.precioCarpinteria), negrita: true),
                if (cot.precioCubierta != 0)
                  _fila(cot.extras.margenCubierta > 0 ? 'Cubierta (con margen extra)' : 'Cubierta (precio de lista, sin margen)', dinero(cot.precioCubierta)),
                if (cot.precioExtrasLista != 0) _fila('Extras (precio de lista, sin margen)', dinero(cot.precioExtrasLista)),
                if (p.descuento != 0) _fila('Descuento', '− ${dinero(p.descuento)}'),
                _fila('Subtotal', dinero(pr.subtotal), negrita: true),
                _fila('IVA ${numero(p.tasaIva * 100)} %', dinero(pr.iva)),
                _fila('Total', dinero(pr.total), negrita: true, grande: true),
                const SizedBox(height: 6),
                Text('Banda orientativa ±5 %: ${dinero(pr.subtotal * 0.95)} a ${dinero(pr.subtotal * 1.05)} antes de IVA', style: tt.bodySmall),
                const Divider(),
                for (var i = 0; i < pr.montosPagos.length; i++)
                  _fila(
                    ['Anticipo de fabricación', 'Pago pre-entrega', 'Finiquito contra instalación'].elementAtOrNull(i) ?? 'Pago ${i + 1}',
                    '${numero(widget.modelo.pagos[i] * 100)} % · ${dinero(pr.montosPagos[i])}',
                  ),
              ],
            ),
          ),
        ),
        Card(
          child: ExpansionTile(
            initiallyExpanded: false,
            title: Text(p.ajustesManuales.isEmpty ? 'Desglose de costos' : 'Desglose de costos (${p.ajustesManuales.length} manual)'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              for (final g in {for (final c in cot.conceptos) c.grupo}) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(g, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                for (final c in cot.conceptos.where((c) => c.grupo == g))
                  if (c.aplicado.abs() > 0.004 || c.automatico.abs() > 0.004 || c.manual) _concepto(c),
              ],
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Toca un concepto para poner un importe manual.', style: tt.bodySmall),
              ),
              const Divider(),
              _fila('Total', dinero(cot.costo), negrita: true),
            ],
          ),
        ),
        if (cot.extras.cubierta.isNotEmpty || cot.extras.lista.isNotEmpty)
          Card(
            child: ExpansionTile(
              title: const Text('Cubierta y extras a precio de lista'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                for (final x in [...cot.extras.cubierta.where((x) => x.lista), ...cot.extras.lista])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(x.provisional ? '${x.concepto} (precio provisional)' : x.concepto),
                              Text(x.formula, style: tt.bodySmall),
                            ],
                          ),
                        ),
                        Text(dinero(x.importe)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        Card(
          child: ExpansionTile(
            title: const Text('Por línea de acabado'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              for (final l in {for (final x in r.partidas) x.acabado}) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(l, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                for (final x in r.partidas.where((x) => x.acabado == l)) _fila('${numero(x.cant)} × ${x.codigo} · ${x.origen}', dinero(x.materiales)),
                _fila(
                  'Subtotal de materiales · ${numero(r.partidas.where((x) => x.acabado == l).fold(0.0, (a, x) => a + x.horas))} h',
                  dinero(r.partidas.where((x) => x.acabado == l).fold(0.0, (a, x) => a + x.materiales)),
                  negrita: true,
                ),
              ],
              const SizedBox(height: 6),
              Text('Así arma el Excel la hoja COT: una línea por color y jaladera.', style: tt.bodySmall),
            ],
          ),
        ),
        Card(
          child: ExpansionTile(
            title: Text('Módulos del catálogo (${r.partidas.length})'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              for (final g in grupos.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(g.key, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                for (final i in g.value)
                  _fila('${numero(r.partidas[i].cant)} × ${r.partidas[i].codigo}  ·  ${numero(r.partidas[i].horas)} h', dinero(r.partidas[i].materiales)),
              ],
              const SizedBox(height: 6),
              Text('Importes de materiales por módulo (estructura, frentes, insumos, herrajes, consumibles y merma).', style: tt.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  Map<String, CadenaComercial> get _presets {
    final g = widget.modelo.extras['cadenaPrecotizador'] as Map?;
    return {
      'Costo 0 %': CadenaComercial(),
      'Excel normal (MSI)': CadenaComercial(contribucion: 1.05),
      if (g != null) 'Base del precotizador (5 / 5 / 75 / 23 %)': CadenaComercial.fromJson(g.cast<String, dynamic>()),
      'Como su proyecto actual (5 / 5 / 110 %)': CadenaComercial(administracion: 0.05, reserva: 0.05, contribucion: 1.10),
    };
  }

  bool _igual(CadenaComercial a, CadenaComercial b) =>
      (a.administracion - b.administracion).abs() < 1e-9 &&
      (a.reserva - b.reserva).abs() < 1e-9 &&
      (a.contribucion - b.contribucion).abs() < 1e-9 &&
      (a.ajusteComercial - b.ajusteComercial).abs() < 1e-9;

  void _cad(VoidCallback f) {
    f();
    widget.onCambio();
  }

  Widget _concepto(Concepto c) {
    final st = TextStyle(fontWeight: c.manual ? FontWeight.w600 : null, color: c.manual ? Theme.of(context).colorScheme.primary : null);
    return InkWell(
      onTap: () => _editarConcepto(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.manual ? '${c.nombre} (manual)' : c.nombre, style: st),
                  if (c.formula.isNotEmpty) Text(c.formula, style: Theme.of(context).textTheme.bodySmall),
                  if (c.manual) Text('Automático: ${dinero(c.automatico)}', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Text(dinero(c.aplicado), style: st),
          ],
        ),
      ),
    );
  }

  Future<void> _editarConcepto(Concepto c) async {
    final p = widget.cot.proyecto;
    final ctl = TextEditingController(text: c.aplicado.toStringAsFixed(2));
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(c.nombre),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Automático: ${dinero(c.automatico)}'),
            const SizedBox(height: 10),
            TextField(
              controller: ctl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Importe a usar', prefixText: '\$ '),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'auto'), child: const Text('Usar automático')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'ok'), child: const Text('Guardar')),
        ],
      ),
    );
    if (r == 'auto') {
      p.ajustesManuales.remove(c.clave);
    } else if (r == 'ok') {
      final v = double.tryParse(ctl.text.replaceAll(',', ''));
      if (v == null) return;
      if ((v - c.automatico).abs() < 0.005) {
        p.ajustesManuales.remove(c.clave);
      } else {
        p.ajustesManuales[c.clave] = v;
      }
    } else {
      return;
    }
    widget.onCambio();
  }

  Widget _fila(String a, String b, {bool negrita = false, bool grande = false}) {
    final st = TextStyle(fontWeight: negrita ? FontWeight.bold : null, fontSize: grande ? 18 : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(a, style: st)),
          Text(b, style: st),
        ],
      ),
    );
  }
}
