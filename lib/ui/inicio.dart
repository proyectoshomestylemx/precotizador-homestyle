import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../datos/repositorio.dart';
import 'formato.dart';
import 'modelo_page.dart';
import 'proyecto_page.dart';

class InicioPage extends StatefulWidget {
  final Repositorio repo;
  const InicioPage({super.key, required this.repo});
  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  Repositorio get repo => widget.repo;

  Future<void> _abrir(Proyecto p) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProyectoPage(repo: repo, proyecto: p)));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lista = repo.proyectos();
    final m = repo.modelo;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Precotizador HomeStyle'),
        actions: [
          IconButton(
            tooltip: 'Modelo de precios',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ModeloPage(repo: repo)));
              setState(() {});
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrir(Proyecto.nuevo(m)),
        icon: const Icon(Icons.add),
        label: const Text('Nueva cotización'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              Card(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text('Modelo ${m.version}${repo.modeloImportado ? ' (importado)' : ''}'),
                  subtitle: Text('${m.fuente['versionExcel'] ?? ''}\n'
                      'Precios al ${m.fuente['preciosActualizados'] ?? '-'} · Sueldos al ${m.fuente['sueldosActualizados'] ?? '-'}'),
                  isThreeLine: true,
                ),
              ),
              const SizedBox(height: 8),
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Aún no hay cotizaciones. Toca "Nueva cotización" para empezar.', textAlign: TextAlign.center),
                ),
              for (final p in lista) _tarjeta(p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tarjeta(Proyecto p) {
    final c = Cotizacion.calcular(repo.modelo, p);
    return Card(
      child: ListTile(
        title: Text(p.nombre.isEmpty ? 'Sin nombre' : p.nombre),
        subtitle: Text('${p.cliente.isEmpty ? '' : '${p.cliente} · '}${p.producto} · ${fecha(p.fecha)} · '
            '${numero(c.piesLineales)} ft'),
        trailing: Text(dinero(c.costo), style: const TextStyle(fontWeight: FontWeight.bold)),
        onTap: () => _abrir(p),
        onLongPress: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('¿Borrar cotización?'),
              content: Text(p.nombre.isEmpty ? 'Sin nombre' : p.nombre),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar')),
              ],
            ),
          );
          if (ok == true) {
            await repo.borrar(p.id);
            setState(() {});
          }
        },
      ),
    );
  }
}
