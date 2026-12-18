import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../datos/repositorio.dart';
import 'estilo.dart';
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
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProyectoPage(repo: repo, proyecto: p),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lista = repo.proyectos();
    final m = repo.modelo;
    return Scaffold(
      appBar: barraHomeStyle(
        context,
        acciones: [
          IconButton(
            tooltip: 'Precios y modelo',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ModeloPage(repo: repo)));
              setState(() {});
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: cLima,
        foregroundColor: cCarbon,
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
              const SizedBox(height: 12),
              const Text(
                'PRECOTIZADOR',
                style: TextStyle(color: cVerde, fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2),
              ),
              const Text(
                'Cotizaciones',
                style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: cCarbon),
              ),
              Text(
                'Modelo ${m.version}${repo.modeloImportado ? ' (importado)' : ''} · ${m.fuente['versionExcel'] ?? ''} · '
                'precios al ${m.fuente['preciosActualizados'] ?? '-'}',
                style: const TextStyle(color: cTextoSuave, fontSize: 12.5),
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
      color: Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        title: Text(p.nombre.isEmpty ? 'Sin nombre' : p.nombre, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
          '${p.cliente.isEmpty ? '' : '${p.cliente} · '}${p.producto} · ${fecha(p.fecha)} · '
          '${numero(c.piesLineales)} ft',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              dinero(c.precio.subtotal),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: cCarbon),
            ),
            const Text('antes de IVA', style: TextStyle(fontSize: 11, color: cTextoSuave)),
          ],
        ),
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
