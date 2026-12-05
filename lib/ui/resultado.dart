import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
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
  late final TextEditingController _margen =
      TextEditingController(text: numero(widget.cot.proyecto.margen * 100));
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

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        color: cs.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Costo total del proyecto (margen 0 %)', style: tt.titleSmall),
            Text(dinero(cot.costo), style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text([
              if (p.piesLineales > 0) '${numero(p.piesLineales)} ft lineales',
              if (cot.costoPorPie != null) '${dinero(cot.costoPorPie!)} por ft',
              '${numero(r.horasProduccion)} h de producción',
              if (p.incluirInstalacion) '${numero(r.horasInstalacion)} h de instalación',
            ].join(' · ')),
          ]),
        ),
      ),
      if (r.avisos.isNotEmpty || cot.desglose.notas.isNotEmpty)
        Card(
          color: cs.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final n in {...r.avisos, ...cot.desglose.notas}) Text('• $n'),
            ]),
          ),
        ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Precio', style: tt.titleMedium),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _margen,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(labelText: 'Margen sobre costo', suffixText: '%'),
                  onChanged: (v) {
                    p.margen = (double.tryParse(v.replaceAll(',', '.')) ?? 0) / 100;
                    widget.onCambio();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _desc,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(labelText: 'Descuento', prefixText: '\$ '),
                  onChanged: (v) {
                    p.descuento = double.tryParse(v.replaceAll(',', '.')) ?? 0;
                    widget.onCambio();
                  },
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              for (final t in widget.modelo.tiposPrecio)
                ActionChip(
                  label: Text(t.nombre),
                  onPressed: () {
                    p.margen = t.markup;
                    _margen.text = numero(t.markup * 100);
                    widget.onCambio();
                  },
                ),
            ]),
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
            if (p.margen != 0) _fila('Margen (${numero(p.margen * 100)} %)', dinero(pr.costo * p.margen)),
            if (p.descuento != 0) _fila('Descuento', '− ${dinero(p.descuento)}'),
            _fila('Subtotal', dinero(pr.subtotal), negrita: true),
            _fila('IVA ${numero(p.tasaIva * 100)} %', dinero(pr.iva)),
            _fila('Total', dinero(pr.total), negrita: true, grande: true),
            const SizedBox(height: 6),
            Text('Banda orientativa ±5 %: ${dinero(pr.subtotal * 0.95)} a ${dinero(pr.subtotal * 1.05)} antes de IVA',
                style: tt.bodySmall),
            const Divider(),
            for (var i = 0; i < pr.montosPagos.length; i++)
              _fila(['Anticipo de fabricación', 'Pago pre-entrega', 'Finiquito contra instalación'].elementAtOrNull(i) ??
                      'Pago ${i + 1}',
                  '${numero(widget.modelo.pagos[i] * 100)} % · ${dinero(pr.montosPagos[i])}'),
          ]),
        ),
      ),
      Card(
        child: ExpansionTile(
          initiallyExpanded: true,
          title: const Text('Desglose de costos'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            for (final e in r.resumen.conceptos.entries)
              if (e.value.abs() > 0.004) _fila(e.key, dinero(e.value)),
            if (r.accesoriosVenta > 0) _fila('Accesorios (precio de lista)', dinero(r.accesoriosVenta)),
            const Divider(),
            _fila('Total', dinero(cot.costo), negrita: true),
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
                child: Text(g.key, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              for (final i in g.value)
                _fila('${numero(r.partidas[i].cant)} × ${r.partidas[i].codigo}  ·  ${numero(r.partidas[i].horas)} h',
                    dinero(r.partidas[i].materiales)),
            ],
            const SizedBox(height: 6),
            Text('Importes de materiales por módulo (estructura, frentes, insumos, herrajes, consumibles y merma).',
                style: tt.bodySmall),
          ],
        ),
      ),
    ]);
  }

  Widget _fila(String a, String b, {bool negrita = false, bool grande = false}) {
    final st = TextStyle(fontWeight: negrita ? FontWeight.bold : null, fontSize: grande ? 18 : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(a, style: st)),
        Text(b, style: st),
      ]),
    );
  }
}
