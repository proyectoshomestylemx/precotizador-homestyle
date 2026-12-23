import 'package:material_ui/material_ui.dart';

import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import '../motor/muros.dart';
import 'acabado_editor.dart';
import 'estilo.dart';
import 'extras_editor.dart';

/// Ménsula o repisa: se cotizan distinto, así que la diferencia va escrita aquí mismo.
class SelectorRepisa extends StatelessWidget {
  final bool mensula;
  final ValueChanged<bool> onChanged;
  const SelectorRepisa({super.key, required this.mensula, required this.onChanged});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('Ménsula')),
          ButtonSegment(value: false, label: Text('Repisa')),
        ],
        selected: {mensula},
        style: SegmentedButton.styleFrom(selectedBackgroundColor: cLimaSuave, selectedForegroundColor: cCarbon),
        onSelectionChanged: (v) => onChanged(v.first),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          mensula
              ? 'Flotante y gruesa, hueca y forrada por todos lados. Se cobra por largo, fondo y grosor, con más horas de taller.'
              : 'Un tablero de ¾″ con cantos. Se cobra por largo y fondo, más sus soportes L si los lleva.',
          style: const TextStyle(fontSize: 12.5, color: cTextoSuave),
        ),
      ),
    ],
  );
}

/// Un grupo de ménsulas o repisas dentro de un muro.
class TarjetaRepisa extends StatelessWidget {
  final Modelo modelo;
  final RepisaMuro repisa;
  final Acabado acabadoProyecto;
  final void Function(VoidCallback) onCambio;
  final VoidCallback onBorrar;
  const TarjetaRepisa({super.key, required this.modelo, required this.repisa, required this.acabadoProyecto, required this.onCambio, required this.onBorrar});

  @override
  Widget build(BuildContext context) {
    final r = repisa;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectorRepisa(mensula: r.esMensula, onChanged: (v) => onCambio(() => r.tipo = v ? 'mensula' : 'repisa')),
            const SizedBox(height: 12),
            filaCampos([
              CampoNum('Largo', r.ancho, (v) => onCambio(() => r.ancho = v), sufijo: 'in'),
              CampoNum('Fondo', r.fondo, (v) => onCambio(() => r.fondo = v), sufijo: 'in'),
            ]),
            filaCampos([
              CampoNum('Cuántas', r.cant.toDouble(), (v) => onCambio(() => r.cant = v.round()), sufijo: 'pz'),
              if (r.esMensula) CampoNum('Grosor', r.espesor, (v) => onCambio(() => r.espesor = v), sufijo: 'in') else const SizedBox.shrink(),
            ]),
            if (!r.esMensula)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Con soportes L'),
                subtitle: const Text('Apágalo si va fija entre dos muebles.'),
                value: r.soportes,
                onChanged: (v) => onCambio(() => r.soportes = v),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Van en lugar de gabinetes de arriba'),
              subtitle: const Text('La app resta ese largo a los superiores. Apágalo si van debajo de ellos.'),
              value: r.enLugarDeSuperiores,
              onChanged: (v) => onCambio(() => r.enLugarDeSuperiores = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Otro color'),
              value: r.acabado != null,
              onChanged: (v) => onCambio(() => r.acabado = v ? acabadoProyecto.copia() : null),
            ),
            if (r.acabado != null) AcabadoEditor(modelo: modelo, acabado: r.acabado!, onChanged: (a) => onCambio(() => r.acabado = a)),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: cRojo),
                onPressed: onBorrar,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Quitar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
