import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../datos/repositorio.dart';
import '../motor/tramos.dart';
import 'acabado_editor.dart';
import 'extras_editor.dart';
import 'muro_dialog.dart';
import '../motor/muros.dart';
import 'formato.dart';
import 'pdf.dart';
import 'resultado.dart';
import 'tramo_dialog.dart';

class ProyectoPage extends StatefulWidget {
  final Repositorio repo;
  final Proyecto proyecto;
  const ProyectoPage({super.key, required this.repo, required this.proyecto});
  @override
  State<ProyectoPage> createState() => _ProyectoPageState();
}

class _ProyectoPageState extends State<ProyectoPage> {
  Proyecto get p => widget.proyecto;
  late final TextEditingController _nombre = TextEditingController(text: p.nombre);
  late final TextEditingController _cliente = TextEditingController(text: p.cliente);

  void _cambio(VoidCallback f) {
    setState(f);
    widget.repo.guardar(p);
  }

  Future<void> _agregar(TipoTramo tipo) async {
    final n = p.tramos.where((t) => t.tipo == tipo).length + 1;
    final base = Tramo(
      tipo: tipo,
      nombre: '${tipo.titulo} $n',
      largoPulg: switch (tipo) {
        TipoTramo.panel => 24,
        TipoTramo.especial => 30,
        TipoTramo.complemento => 3,
        _ => 0,
      },
      alto: switch (tipo) {
        TipoTramo.panel || TipoTramo.especial || TipoTramo.complemento => 30.5,
        _ => 30,
      },
      fondo: tipo == TipoTramo.superior ? 12 : 24,
    );
    final t = await editarTramo(context, widget.repo.modelo, base, p.acabado);
    if (t != null) _cambio(() => p.tramos.add(t));
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.repo.modelo;
    final cot = Cotizacion.calcular(m, p);
    final ancho = MediaQuery.of(context).size.width;
    final captura = _captura(cot);
    final resultado = ResultadoView(
      modelo: m,
      cot: cot,
      onCambio: () => _cambio(() {}),
    );
    final acciones = [
      IconButton(
        tooltip: 'PDF interno',
        icon: const Icon(Icons.picture_as_pdf_outlined),
        onPressed: cot.vacia ? null : () => compartirPdf(m, cot, interno: true),
      ),
      IconButton(
        tooltip: 'PDF para cliente',
        icon: const Icon(Icons.request_quote_outlined),
        onPressed: cot.vacia ? null : () => compartirPdf(m, cot, interno: false),
      ),
    ];
    final titulo = Text(p.nombre.isEmpty ? 'Nueva cotización' : p.nombre);

    if (ancho >= 1000) {
      return Scaffold(
        appBar: AppBar(title: titulo, actions: acciones),
        body: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 6, child: captura),
          const VerticalDivider(width: 1),
          Expanded(flex: 5, child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: resultado)),
        ]),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: titulo,
          actions: acciones,
          bottom: const TabBar(tabs: [Tab(text: 'Captura'), Tab(text: 'Resultado')]),
        ),
        body: TabBarView(children: [
          captura,
          SingleChildScrollView(padding: const EdgeInsets.all(16), child: resultado),
        ]),
        bottomNavigationBar: _barraTotal(cot),
      ),
    );
  }

  Widget _barraTotal(Cotizacion cot) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.primaryContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                const Text('Costo total (margen 0 %)', style: TextStyle(fontSize: 12)),
                Text(dinero(cot.costo), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ]),
            ),
            if (cot.costoPorPie != null)
              Text('${dinero(cot.costoPorPie!)} / ft', style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }

  Widget _captura(Cotizacion cot) {
    final m = widget.repo.modelo;
    return ListView(padding: const EdgeInsets.all(16), children: [
      _seccion('Proyecto', [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _nombre,
              decoration: const InputDecoration(labelText: 'Nombre del proyecto'),
              onChanged: (v) => _cambio(() => p.nombre = v),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _cliente,
              decoration: const InputDecoration(labelText: 'Cliente'),
              onChanged: (v) => _cambio(() => p.cliente = v),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        desplegable<String>('Lugar de instalación', p.ciudad, {for (final c in m.ciudades) c.nombre: c.nombre},
            (v) => _cambio(() => p.ciudad = v)),
        Plegable(
          titulo: 'Más datos de obra',
          resumen: '${p.producto} · bisagras ${p.sistemaBisagras} · ${p.unidad} · '
              '${p.incluirInstalacion ? 'con instalación' : 'sin instalación'}',
          hijos: [
            Row(children: [
              Expanded(
                child: desplegable<String>(
                    'Producto',
                    p.producto,
                    {for (final x in ['Cocina', 'Closet', 'C. Entretenimiento', 'Puerta', 'Mueble', 'Otros']) x: x},
                    (v) => _cambio(() => p.producto = v)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: desplegable<String>('Bisagras', p.sistemaBisagras,
                    {'Estándar': 'Estándar', 'BLUM': 'BLUM', 'Ninguna': 'Ninguna'}, (v) => _cambio(() => p.sistemaBisagras = v)),
              ),
            ]),
            const SizedBox(height: 10),
            desplegable<String>('Unidad de traslado', p.unidad,
                {for (final u in m.unidades) u.nombre: '${u.nombre} (${numero(u.rendimiento)} km/L)'}, (v) => _cambio(() => p.unidad = v)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Incluir instalación, traslado y viáticos'),
              value: p.incluirInstalacion,
              onChanged: (v) => _cambio(() => p.incluirInstalacion = v),
            ),
          ],
        ),
      ]),
      _seccion('Paquete de inicio (opcional)', [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final k in paquetes(m))
            Tooltip(
              message: k.descripcion,
              child: ChoiceChip(
                label: Text(k.nombre),
                selected: p.paquete == k.id,
                onSelected: (_) => _cambio(() => aplicarPaquete(m, p, k)),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        Text('Aplica acabado, cierre de bisagras, cubierta y zoclo. Después puedes cambiar cualquier cosa.',
            style: Theme.of(context).textTheme.bodySmall),
      ]),
      _seccion('Acabado del proyecto', [
        AcabadoEditor(modelo: m, acabado: p.acabado, onChanged: (a) => _cambio(() => p.acabado = a)),
      ]),
      _seccion('Muros', [
        if (p.muros.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Captura cada muro con su medida total y marca qué hay en cada punta. La app resta esquinas, torres y huecos.'),
          ),
        for (var i = 0; i < p.muros.length; i++) _muroTile(i, cot),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Agregar muro'),
            onPressed: () async {
              final letra = String.fromCharCode(65 + p.muros.length % 26);
              final r = await editarMuro(context, m, Muro(nombre: 'Muro $letra'), p.acabado);
              if (r != null) _cambio(() => p.muros.add(r));
            },
          ),
        ),
      ]),
      _seccion('Isla y piezas sueltas', [
        if (p.tramos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Isla, torres que no van en un muro, paneles y piezas del catálogo. '
                'También puedes capturar tramos netos si lo prefieres.'),
          ),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: (a, b) => _cambio(() => p.tramos.insert(b, p.tramos.removeAt(a))),
          children: [
            for (var i = 0; i < p.tramos.length; i++) _tramoTile(i, cot),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in TipoTramo.values)
            ActionChip(avatar: Icon(_icono(t), size: 18), label: Text(t.titulo), onPressed: () => _agregar(t)),
        ]),
      ]),
      _seccion('Cubierta y complementos', [
        ExtrasEditor(modelo: m, proyecto: p, onCambio: _cambio),
      ]),
      _seccion('Accesorios (precio de lista)', [
        for (var i = 0; i < p.accesorios.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${p.accesorios[i].tipo} ${p.accesorios[i].modelo}'),
            subtitle: Text('${numero(p.accesorios[i].cant)} × ${dinero(p.accesorios[i].precio)}'),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _cambio(() => p.accesorios.removeAt(i))),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Agregar campana, parrilla, tarja o llave'),
            onPressed: () async {
              final a = await showDialog<int>(
                context: context,
                builder: (_) => SimpleDialog(
                  title: const Text('Accesorio'),
                  children: [
                    for (var i = 0; i < m.accesoriosVenta.length; i++)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, i),
                        child: Text('${m.accesoriosVenta[i].tipo} ${m.accesoriosVenta[i].modelo} — ${dinero(m.accesoriosVenta[i].precio)}'),
                      ),
                  ],
                ),
              );
              if (a != null) {
                final x = m.accesoriosVenta[a];
                _cambio(() => p.accesorios.add(AccesorioElegido(x.tipo, x.modelo, x.precio)));
              }
            },
          ),
        ),
      ]),
      const SizedBox(height: 24),
    ]);
  }

  Widget _muroTile(int i, Cotizacion cot) {
    final x = p.muros[i];
    final m = widget.repo.modelo;
    final costo = cot.resultado.partidas.where((y) => y.origen.startsWith('${x.nombre} · ')).fold(0.0, (a, y) => a + y.materiales);
    return Card(
      child: InkWell(
        onTap: () async {
          final r = await editarMuro(context, m, x, p.acabado);
          if (r != null) _cambio(() => p.muros[i] = r);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.straighten),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.nombre, style: Theme.of(context).textTheme.titleMedium),
                  Text('${piesPulgadas(x.largo)} · materiales ${dinero(costo)}', style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              PopupMenuButton<String>(
                onSelected: (v) => _cambio(() {
                  if (v == 'borrar') p.muros.removeAt(i);
                  if (v == 'duplicar') p.muros.insert(i + 1, Muro.fromJson(x.toJson())..nombre = '${x.nombre} (copia)');
                }),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'duplicar', child: Text('Duplicar')),
                  PopupMenuItem(value: 'borrar', child: Text('Borrar')),
                ],
              ),
            ]),
            const SizedBox(height: 6),
            Padding(padding: const EdgeInsets.only(right: 10), child: CintaMuro(modelo: m, muro: x)),
          ]),
        ),
      ),
    );
  }

  Widget _tramoTile(int i, Cotizacion cot) {
    final t = p.tramos[i];
    final m = widget.repo.modelo;
    final origen = t.nombre.isEmpty ? t.tipo.titulo : t.nombre;
    final costo = cot.resultado.partidas.where((x) => x.origen == origen).fold(0.0, (a, x) => a + x.materiales);
    String detalle;
    switch (t.tipo) {
      case TipoTramo.inferior:
      case TipoTramo.isla:
        detalle = '${piesPulgadas(t.largoPulg)} · fondo ${numero(t.fondo)}"'
            '${t.tarja > 0 ? ' · tarja ${t.tarja}"' : ''}${t.cajoneras > 0 ? ' · ${t.cajoneras} cajonera(s)' : ''}';
      case TipoTramo.superior:
        detalle = '${piesPulgadas(t.largoPulg)} · alto ${numero(t.alto)}" · fondo ${numero(t.fondo)}"';
      case TipoTramo.torre:
      case TipoTramo.pieza:
        detalle = '${numero(t.cant)} × ${m.porClave[t.clave]?.codigo ?? '?'}';
      case TipoTramo.panel:
        detalle = '${numero(t.cant)} × ${m.porClave[t.clave]?.codigo ?? '?'} ${numero(t.largoPulg)}" × ${numero(t.alto)}"';
      case TipoTramo.especial:
        detalle = '${numero(t.cant)} × ${numero(t.largoPulg)}" × ${numero(t.alto)}" × ${numero(t.fondo)}" · '
            '${t.puertas} puerta(s)${t.cajoneras > 0 ? ' · ${t.cajoneras} cajón(es)' : ''} · ${t.entrepanos} entrepaño(s)';
      case TipoTramo.complemento:
        detalle = '${numero(t.cant)} × ${m.porClave[t.clave]?.descripcion ?? '?'} ${numero(t.largoPulg)}" × ${numero(t.alto)}"';
    }
    if ((t.tipo == TipoTramo.torre || t.tipo == TipoTramo.pieza) && t.frente == 'Ninguna') detalle += ' · abierta';
    if (t.acabado != null) detalle += ' · ${t.acabado!.color}';
    return Card(
      key: ValueKey('tramo$i${t.nombre}'),
      child: ListTile(
        leading: ReorderableDragStartListener(index: i, child: Icon(_icono(t.tipo))),
        title: Text(origen),
        subtitle: Text('$detalle\nMateriales: ${dinero(costo)}'),
        isThreeLine: true,
        onTap: () async {
          final r = await editarTramo(context, m, t, p.acabado);
          if (r != null) _cambio(() => p.tramos[i] = r);
        },
        trailing: PopupMenuButton<String>(
          onSelected: (v) => _cambio(() {
            if (v == 'borrar') p.tramos.removeAt(i);
            if (v == 'duplicar') p.tramos.insert(i + 1, Tramo.fromJson(t.toJson())..nombre = '${t.nombre} (copia)');
          }),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'duplicar', child: Text('Duplicar')),
            PopupMenuItem(value: 'borrar', child: Text('Borrar')),
          ],
        ),
      ),
    );
  }

  IconData _icono(TipoTramo t) => switch (t) {
        TipoTramo.inferior => Icons.kitchen_outlined,
        TipoTramo.superior => Icons.view_agenda_outlined,
        TipoTramo.isla => Icons.table_restaurant_outlined,
        TipoTramo.torre => Icons.door_sliding_outlined,
        TipoTramo.panel => Icons.crop_portrait,
        TipoTramo.pieza => Icons.widgets_outlined,
        TipoTramo.especial => Icons.architecture_outlined,
        TipoTramo.complemento => Icons.straighten_outlined,
      };

  Widget _seccion(String titulo, List<Widget> hijos) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(titulo, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            ...hijos,
          ]),
        ),
      );
}
