import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../modelo/modelo.dart';
import '../motor/calculo.dart';
import 'estilo.dart';

/// Selector de línea → marca → color y jaladera, como en la hoja COT.
class AcabadoEditor extends StatelessWidget {
  final Modelo modelo;
  final Acabado acabado;
  final ValueChanged<Acabado> onChanged;
  const AcabadoEditor({super.key, required this.modelo, required this.acabado, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final lineas = modelo.lineasCotizables;
    final linea = modelo.linea(acabado.linea) ?? lineas.first;
    final marcas = linea.marcas.where((m) => m.colores.isNotEmpty).toList();
    final marca = marcas.firstWhere((m) => m.nombre == acabado.marca, orElse: () => marcas.first);
    final colores = marca.colores;
    final color = colores.contains(acabado.color) ? acabado.color : colores.first;
    final sinPrecio = modelo.precios['${linea.tipoPrecio} $color'] == null;
    final jalTipos = ['Ninguna', 'HandyHome', 'Integrada'];
    final jalModelos = acabado.jaladera == 'Integrada'
        ? modelo.jaladerasIntegradas
        : acabado.jaladera == 'HandyHome'
        ? modelo.jaladerasHandyHome
        : <String>[];
    final jalModelo = jalModelos.contains(acabado.modeloJaladera) ? acabado.modeloJaladera : (jalModelos.isEmpty ? '' : jalModelos.first);
    final precioJal = modelo.precios['Jaladera ${acabado.jaladera} $jalModelo'];

    void cambiar({String? l, String? mk, String? c, String? j, String? jm}) {
      final nl = modelo.linea(l ?? linea.nombre)!;
      final nms = nl.marcas.where((m) => m.colores.isNotEmpty).toList();
      final nm = nms.firstWhere((m) => m.nombre == (mk ?? marca.nombre), orElse: () => nms.first);
      final nc = nm.colores.contains(c ?? color) ? (c ?? color) : nm.colores.first;
      onChanged(Acabado(linea: nl.nombre, marca: nm.nombre, color: nc, jaladera: j ?? acabado.jaladera, modeloJaladera: jm ?? (j != null ? '' : jalModelo)));
    }

    // Normaliza valores si el modelo cambió.
    if (acabado.linea != linea.nombre || acabado.marca != marca.nombre || acabado.color != color || acabado.modeloJaladera != jalModelo) {
      WidgetsBinding.instance.addPostFrameCallback((_) => cambiar());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (nombre, a) in blancos(modelo))
              ChoiceChip(
                avatar: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF9A9E90)),
                  ),
                ),
                showCheckmark: false,
                label: Text(nombre),
                selected: linea.nombre == a.linea && color == a.color,
                selectedColor: cLimaSuave,
                side: BorderSide(color: linea.nombre == a.linea && color == a.color ? cVerde : cBorde),
                onSelected: (_) => cambiar(l: a.linea, mk: a.marca, c: a.color),
              ),
            if (blancos(modelo).any((x) => linea.nombre == x.$2.linea && color == x.$2.color) && modelo.linea('Melam. Text.') != null)
              ActionChip(
                avatar: const Icon(Icons.palette_outlined, size: 18, color: cVerde),
                label: const Text('Color o madera'),
                side: const BorderSide(color: cBorde),
                onPressed: () => cambiar(l: 'Melam. Text.'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _fila([
          _drop('Línea', linea.nombre, lineas.map((e) => e.nombre).toList(), (v) => cambiar(l: v)),
          _drop('Marca', marca.nombre, marcas.map((e) => e.nombre).toList(), (v) => cambiar(mk: v)),
        ]),
        const SizedBox(height: 10),
        _drop('Color', color, colores, (v) => cambiar(c: v)),
        if (sinPrecio)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Este color no tiene precio en la lista; sus frentes saldrán en \$0.', style: TextStyle(color: Colors.red, fontSize: 12)),
          ),
        const SizedBox(height: 10),
        _fila([
          _drop('Jaladera', acabado.jaladera, jalTipos, (v) => cambiar(j: v)),
          if (jalModelos.isNotEmpty) _drop('Modelo de jaladera', jalModelo, jalModelos, (v) => cambiar(jm: v)),
        ]),
        if (acabado.jaladera != 'Ninguna' && precioJal == null)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Esta jaladera no tiene precio en la lista (el Excel también la deja en \$0).', style: TextStyle(color: Colors.orange, fontSize: 12)),
          ),
      ],
    );
  }

  Widget _fila(List<Widget> hijos) => Row(
    children: [
      for (var i = 0; i < hijos.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: hijos[i])],
    ],
  );
}

Widget _drop(String label, String value, List<String> items, ValueChanged<String> onChanged) {
  final unicos = items.toSet().toList();
  return DropdownButtonFormField<String>(
    key: ValueKey('$label|$value|${unicos.length}'),
    initialValue: unicos.contains(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final i in unicos)
        DropdownMenuItem(
          value: i,
          child: Text(i, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

/// Desplegable genérico reutilizable.
Widget desplegable<T>(String label, T value, Map<T, String> items, ValueChanged<T> onChanged) {
  return DropdownButtonFormField<T>(
    key: ValueKey('$label|$value|${items.length}'),
    initialValue: items.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final e in items.entries)
        DropdownMenuItem(
          value: e.key,
          child: Text(e.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}
