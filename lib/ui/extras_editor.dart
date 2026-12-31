import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/extras.dart';
import 'acabado_editor.dart';
import 'formato.dart';

/// Campo numérico que conserva lo que el usuario escribe.
class CampoNum extends StatefulWidget {
  final String label;
  final double valor;
  final String? sufijo;
  final String? prefijo;
  final ValueChanged<double> onChanged;
  final bool vacioEnCero;
  const CampoNum(this.label, this.valor, this.onChanged, {super.key, this.sufijo, this.prefijo, this.vacioEnCero = true});
  @override
  State<CampoNum> createState() => _CampoNumState();
}

class _CampoNumState extends State<CampoNum> {
  late final TextEditingController _c = TextEditingController(text: _txt(widget.valor));

  String _txt(double v) {
    if (v == 0 && widget.vacioEnCero) return '';
    var t = v.toStringAsFixed(3);
    t = t.replaceFirst(RegExp(r'\.?0+$'), '');
    return t;
  }

  @override
  void didUpdateWidget(CampoNum old) {
    super.didUpdateWidget(old);
    final actual = double.tryParse(_c.text.replaceAll(',', '')) ?? 0;
    if ((actual - widget.valor).abs() > 1e-9) _c.text = _txt(widget.valor);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))],
    decoration: InputDecoration(labelText: widget.label, suffixText: widget.sufijo, prefixText: widget.prefijo, isDense: true),
    onChanged: (v) => widget.onChanged(double.tryParse(v) ?? 0),
  );
}

/// Sección plegada: lo que casi nunca se cambia queda oculto, con un resumen de su valor.
class Plegable extends StatelessWidget {
  final String titulo;
  final String? resumen;
  final List<Widget> hijos;
  final bool abierto;
  const Plegable({super.key, required this.titulo, this.resumen, required this.hijos, this.abierto = false});
  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      initiallyExpanded: abierto,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: Text(titulo, style: Theme.of(context).textTheme.titleSmall),
      subtitle: resumen == null ? null : Text(resumen!, style: Theme.of(context).textTheme.bodySmall),
      children: hijos,
    ),
  );
}

Widget filaCampos(List<Widget> xs) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < xs.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: xs[i])],
    ],
  ),
);

/// Captura de cubierta y partidas que el Excel no calcula (backsplash, lambrín, luz, zoclo, repisas, ménsulas).
class ExtrasEditor extends StatelessWidget {
  final Modelo modelo;
  final Proyecto proyecto;
  final void Function(VoidCallback) onCambio;

  /// Qué partes mostrar: 'cubierta', 'lista' (extras a precio de lista) y 'carpinteria'.
  final Set<String> partes;

  /// Lo ya calculado, para mostrar en pesos el margen de la cubierta.
  final ResultadoExtras? resultado;
  const ExtrasEditor({
    super.key,
    required this.modelo,
    required this.proyecto,
    required this.onCambio,
    this.partes = const {'cubierta', 'lista', 'carpinteria'},
    this.resultado,
  });

  @override
  Widget build(BuildContext context) {
    final c = proyecto.cubierta;
    final e = proyecto.extras;
    final tt = Theme.of(context).textTheme;
    final cubiertas = {'ninguna': 'Sin cubierta', for (final x in modelo.extraLista('cubiertas')) x['id'] as String: x['nombre'] as String};
    final backs = {'ninguno': 'Sin backsplash', for (final x in modelo.extraLista('backsplash')) x['id'] as String: x['nombre'] as String};
    final zoclos = {for (final x in modelo.extraLista('zoclo')) x['id'] as String: x['nombre'] as String};
    if (zoclos.isEmpty) zoclos['ninguno'] = 'Sin zoclo';
    final listaIds = {
      for (final x in modelo.extraLista('lista')) x['id'] as String: '${x['nombre']} (\$${_f((x['precio'] as num).toDouble())}/${x['unidad']})',
      'otro': 'Otro',
    };

    final todo = partes.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (partes.contains('cubierta')) ...[
          if (todo) Text('Cubierta', style: tt.titleSmall),
          if (todo) const SizedBox(height: 8),
          desplegable<String>(
            'Material',
            cubiertas.containsKey(c.tipo) ? c.tipo : 'ninguna',
            cubiertas,
            (v) => onCambio(() {
              c.tipo = v;
              final pi = proyecto.piesInferiores(modelo);
              if (v != 'ninguna' && !c.automatica && c.tramos.isEmpty && pi > 0) {
                c.tramos.add(TramoCubierta(nombre: 'Principal', largo: double.parse(pi.toStringAsFixed(2))));
              }
            }),
          ),
          const SizedBox(height: 10),
          if (c.tipo != 'ninguna' && c.modo == 'automatico')
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Medida automática'),
              subtitle: Text(
                c.automatica
                    ? () {
                        final ts = proyecto.tramosCubierta(modelo);
                        final ft = ts.fold(0.0, (a, t) => a + t.largo);
                        return ts.isEmpty
                            ? 'Captura los muros o la isla y la cubierta se mide sola.'
                            : '${(ft * 12).toStringAsFixed(0)}″ en total: ${ts.map((t) => '${t.nombre} ${(t.largo * 12).toStringAsFixed(0)}″').join(' · ')}';
                      }()
                    : 'Apagado: captura cada tramo de cubierta a mano.',
              ),
              value: c.automatica,
              onChanged: (v) => onCambio(() {
                // Al apagarla se parte de lo ya medido: muros, barra e isla.
                final medidos = proyecto.tramosCubierta(modelo);
                c.automatica = v;
                if (!v && c.tramos.isEmpty) c.tramos = [...medidos];
              }),
            ),
          if (c.tipo != 'ninguna' && c.modo == 'automatico' && !c.automatica) ...[
            for (var i = 0; i < c.tramos.length; i++) ...[
              if (c.tramos[i].nombre.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(c.tramos[i].nombre, style: tt.labelMedium),
                ),
              Row(
                children: [
                  Expanded(
                    child: filaCampos([
                      CampoNum('Largo', c.tramos[i].largo * 12, (v) => onCambio(() => c.tramos[i].largo = v / 12), sufijo: 'in', key: ValueKey('cl$i')),
                      CampoNum('Fondo', c.tramos[i].fondo * 12, (v) => onCambio(() => c.tramos[i].fondo = v / 12), sufijo: 'in', key: ValueKey('cf$i')),
                      CampoNum('Nariz', c.tramos[i].nariz * 12, (v) => onCambio(() => c.tramos[i].nariz = v / 12), sufijo: 'in', key: ValueKey('cn$i')),
                      CampoNum('Cascada', c.tramos[i].cascada * 12, (v) => onCambio(() => c.tramos[i].cascada = v / 12), sufijo: 'in', key: ValueKey('cc$i')),
                    ]),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => onCambio(() => c.tramos.removeAt(i))),
                ],
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Agregar tramo de cubierta'),
                onPressed: () => onCambio(() => c.tramos.add(TramoCubierta(nombre: 'Tramo ${c.tramos.length + 1}'))),
              ),
            ),
            Text(
              _modoCub(c.tipo) == 'listaFtl'
                  ? 'Captura en pulgadas; solo cuenta el largo de frente. La app lo cobra a precio de lista. ${c.tramos.any((t) => t.nombre.toLowerCase().contains('barra')) ? 'La barra ya está en la lista; no la agregues otra vez.' : 'La barra va en su propio tramo.'}'
                  : 'Medidas en pulgadas. Fondo normal 25.5". Nariz = largo del canto visto. En isla captura su fondo real.',
              style: tt.bodySmall,
            ),
            if (_notaCub(c.tipo) != null) Text(_notaCub(c.tipo)!, style: tt.bodySmall?.copyWith(color: Colors.orange.shade800)),
            const SizedBox(height: 8),
          ],
          if (c.tipo != 'ninguna' && (!proyecto.rapido || Cubierta.llevaMargen(c.tipo)))
            Plegable(
              titulo: 'Más opciones de cubierta',
              resumen: [
                if (Cubierta.llevaMargen(c.tipo) && !c.usaProveedor) 'Margen extra ${_f(c.margenAplicado(modelo) * 100)} %',
                c.modo == 'automatico' ? 'Precio de lista por medidas' : 'Cotización de proveedor',
                if (c.manoObra > 0) 'mano de obra',
                if (c.otros > 0) 'otros cargos',
                'tipo de cambio \$${_f(c.tipoCambio ?? modelo.extra('tipoCambio', 18))}',
              ].join(' · '),
              abierto: c.modo != 'automatico',
              hijos: [
                if (Cubierta.llevaMargen(c.tipo)) ..._margen(c, tt),
                if (!proyecto.rapido) ...[
                  desplegable<String>('Cómo se calcula', c.modo, const {
                    'automatico': 'Precio de lista por medidas',
                    'proveedorCosto': 'Cotización de proveedor (costo)',
                    'proveedorVenta': 'Cotización de proveedor (precio final)',
                  }, (v) => onCambio(() => c.modo = v)),
                  const SizedBox(height: 10),
                  if (c.modo != 'automatico')
                    filaCampos([
                      CampoNum('Importe del proveedor', c.importeProveedor, (v) => onCambio(() => c.importeProveedor = v), prefijo: '\$ '),
                      desplegable<String>('Moneda', c.monedaProveedor, const {'MXN': 'MXN', 'USD': 'USD'}, (v) => onCambio(() => c.monedaProveedor = v)),
                    ]),
                  filaCampos([
                    CampoNum('Mano de obra cubierta', c.manoObra, (v) => onCambio(() => c.manoObra = v), prefijo: '\$ '),
                    CampoNum('Otros cubierta', c.otros, (v) => onCambio(() => c.otros = v), prefijo: '\$ '),
                    CampoNum(
                      'Tipo de cambio',
                      c.tipoCambio ?? modelo.extra('tipoCambio', 18),
                      (v) => onCambio(() => c.tipoCambio = v > 0 ? v : null),
                      prefijo: '\$ ',
                    ),
                  ]),
                ],
              ],
            ),
        ],
        if (todo && partes.contains('lista')) const Divider(height: 24),
        if (partes.contains('lista')) ...[
          if (todo) Text('Extras a precio de lista', style: tt.titleSmall),
          Text('Van directo a la cotización de extras, sin margen, como en las cotizaciones reales.', style: tt.bodySmall),
          const SizedBox(height: 8),
          for (var i = 0; i < e.lista.length; i++)
            Row(
              children: [
                Expanded(
                  child: filaCampos([
                    desplegable<String>(
                      'Extra',
                      listaIds.containsKey(e.lista[i].id) ? e.lista[i].id : 'otro',
                      listaIds,
                      (v) => onCambio(
                        () => e.lista[i]
                          ..id = v
                          ..precio = null,
                      ),
                    ),
                    if (e.lista[i].id == 'otro')
                      TextFormField(
                        key: ValueKey('ln$i'),
                        initialValue: e.lista[i].nombre,
                        decoration: const InputDecoration(labelText: 'Concepto', isDense: true),
                        onChanged: (v) => onCambio(() => e.lista[i].nombre = v),
                      ),
                    CampoNum('Cant.', e.lista[i].cant, (v) => onCambio(() => e.lista[i].cant = v), sufijo: _unidad(e.lista[i].id), key: ValueKey('lc$i')),
                    CampoNum(
                      'Precio',
                      e.lista[i].precio ?? _precioLista(e.lista[i].id),
                      (v) => onCambio(() => e.lista[i].precio = v),
                      prefijo: '\$ ',
                      key: ValueKey('lp$i${e.lista[i].id}'),
                    ),
                  ]),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => onCambio(() => e.lista.removeAt(i))),
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Agregar extra (PVC, acero, lambrín, iluminación...)'),
              onPressed: () => onCambio(() => e.lista.add(ExtraLista(id: listaIds.keys.first))),
            ),
          ),
        ],
        if (todo && partes.contains('carpinteria')) const Divider(height: 24),
        if (partes.contains('carpinteria')) ...[
          if (todo) Text('Carpintería extra (costo × margen)', style: tt.titleSmall),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Zoclo de aluminio del Excel bajo inferiores e islas'),
            subtitle: const Text('Tramos de 96″ dentro de la gabinetería'),
            value: proyecto.zocloAuto,
            onChanged: (v) => onCambio(() => proyecto.zocloAuto = v),
          ),
          CampoNum('Barrotes 2×4×10 (solo si el proyecto los necesita)', e.barrotes, (v) => onCambio(() => e.barrotes = v), sufijo: 'pz'),
          const SizedBox(height: 10),
          Plegable(
            titulo: 'Extras con el método anterior (por costo)',
            resumen: 'Backsplash por ft², lambrín por ft², LED por metro y zoclo extra',
            abierto: e.backsplash != 'ninguno' || e.lambrinPie2 > 0 || e.iluminacionM > 0 || e.zoclo != 'ninguno',
            hijos: [
              filaCampos([
                desplegable<String>('Backsplash', backs.containsKey(e.backsplash) ? e.backsplash : 'ninguno', backs, (v) => onCambio(() => e.backsplash = v)),
                if (e.backsplash != 'ninguno') CampoNum('Área backsplash', e.backsplashPie2, (v) => onCambio(() => e.backsplashPie2 = v), sufijo: 'ft²'),
              ]),
              filaCampos([
                desplegable<String>('Zoclo extra', zoclos.containsKey(e.zoclo) ? e.zoclo : zoclos.keys.first, zoclos, (v) => onCambio(() => e.zoclo = v)),
                CampoNum('Lambrín', e.lambrinPie2, (v) => onCambio(() => e.lambrinPie2 = v), sufijo: 'ft²'),
                CampoNum('Iluminación LED', e.iluminacionM, (v) => onCambio(() => e.iluminacionM = v), sufijo: 'm'),
              ]),
            ],
          ),
          // Repisas y ménsulas capturadas en versiones anteriores: se conservan con su cálculo original.
          // Las nuevas se capturan en Espacio, dentro del muro o sueltas.
          for (var i = 0; i < e.complementos.length; i++)
            Row(
              children: [
                Expanded(
                  child: filaCampos([
                    desplegable<String>('Pieza', e.complementos[i].tipo, const {
                      'repisa': 'Repisa',
                      'mensula': 'Ménsula',
                    }, (v) => onCambio(() => e.complementos[i].tipo = v)),
                    CampoNum('Ancho', e.complementos[i].ancho, (v) => onCambio(() => e.complementos[i].ancho = v), sufijo: 'in', key: ValueKey('xa$i')),
                    CampoNum('Fondo', e.complementos[i].fondo, (v) => onCambio(() => e.complementos[i].fondo = v), sufijo: 'in', key: ValueKey('xf$i')),
                    CampoNum('Cant.', e.complementos[i].cant, (v) => onCambio(() => e.complementos[i].cant = v), key: ValueKey('xc$i')),
                  ]),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => onCambio(() => e.complementos.removeAt(i))),
              ],
            ),
        ],
      ],
    );
  }
}

extension on ExtrasEditor {
  Map<String, dynamic>? _spec(String lista, String id) {
    for (final x in modelo.extraLista(lista)) {
      if (x['id'] == id) return x;
    }
    return null;
  }

  /// Margen extra de superficie sólida, cuarzo y granito: costo calculado + margen = venta.
  List<Widget> _margen(Cubierta c, TextTheme tt) {
    if (c.usaProveedor) {
      return [Text('El importe del proveedor no lleva el margen extra.', style: tt.bodySmall), const SizedBox(height: 14)];
    }
    final est = Cubierta.margenEstandar(modelo);
    final mg = c.margenAplicado(modelo);
    final monto = resultado?.margenCubierta ?? 0;
    final total = resultado?.cubierta.fold(0.0, (a, x) => a + x.importe) ?? 0;
    return [
      const SizedBox(height: 6),
      Row(
        children: [
          SizedBox(
            width: 170,
            child: CampoNum(
              'Margen extra',
              mg * 100,
              (v) => onCambio(() => c.margen = v > 0 ? v / 100 : 0),
              sufijo: '%',
              key: const ValueKey('margenCubierta'),
            ),
          ),
          const SizedBox(width: 10),
          if ((mg - est).abs() > 1e-9) TextButton(onPressed: () => onCambio(() => c.margen = null), child: Text('Usar ${_f(est * 100)} %')),
        ],
      ),
      const SizedBox(height: 6),
      if (total > 0) Text('Costo calculado ${dinero(total - monto)} + margen ${dinero(monto)} = ${dinero(total)}', style: tt.bodyMedium),
      Text('Se suma al costo total de la cubierta. El cliente no lo ve por separado.', style: tt.bodySmall),
      const SizedBox(height: 14),
    ];
  }

  String? _modoCub(String id) => _spec('cubiertas', id)?['modo'] as String?;
  String? _notaCub(String id) => _spec('cubiertas', id)?['provisional'] == true ? _spec('cubiertas', id)!['nota'] as String? : null;
  double _precioLista(String id) => ((_spec('lista', id)?['precio'] ?? 0) as num).toDouble();
  String? _unidad(String id) => _spec('lista', id)?['unidad'] as String?;
}

String _f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
