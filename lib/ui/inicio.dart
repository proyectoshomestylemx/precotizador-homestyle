import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../datos/repositorio.dart';
import '../plano/plano_page.dart';
import '../plano/servicio.dart';
import 'estilo.dart';
import 'formato.dart';
import 'instructivo_page.dart';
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

  Future<void> _desdePlano() async {
    final p = await Navigator.of(context).push<Proyecto>(MaterialPageRoute(builder: (_) => PlanoPage(repo: repo)));
    if (!mounted) return;
    if (p == null) return setState(() {});
    await _abrir(p);
  }

  @override
  Widget build(BuildContext context) {
    final lista = repo.proyectos();
    final m = repo.modelo;
    return Scaffold(
      appBar: barraHomeStyle(
        context,
        acciones: [
          const BotonInstructivo(),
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
              const SizedBox(height: 12),
              const TarjetaInstructivo(),
              if (planoActivo)
                Card(
                  color: Colors.white,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: const Icon(Icons.auto_awesome_outlined, color: cVerde),
                    title: const Text('Proponer desde un plano', style: TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: const Text('En prueba. Sube un croquis y la app propone muebles y medidas.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _desdePlano,
                  ),
                ),
              const SizedBox(height: 4),
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Aún no hay cotizaciones. Toca "Nueva cotización" para empezar.', textAlign: TextAlign.center),
                ),
              if (lista.length > 1)
                Row(
                  children: [
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text('${lista.length} cotizaciones', style: const TextStyle(color: cTextoSuave, fontSize: 13)),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: cRojo),
                      onPressed: () => _eliminarTodas(lista.length),
                      icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                      label: const Text('Eliminar todas'),
                    ),
                  ],
                ),
              for (final p in lista) _tarjeta(p),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _duplicar(Proyecto p) async {
    final copia = p.duplicado();
    await repo.guardar(copia);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Se creó "${copia.nombre}". La original no cambia.'),
          persist: false,
          action: SnackBarAction(label: 'Abrir copia', onPressed: () => _abrir(copia)),
        ),
      );
  }

  Future<void> _eliminar(Proyecto p) async {
    final nombre = p.nombre.isEmpty ? 'Sin nombre' : p.nombre;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar esta cotización?'),
        content: Text('$nombre${p.cliente.isEmpty ? '' : ' · ${p.cliente}'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cRojo, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await repo.borrar(p.id);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Se eliminó "$nombre".'),
          persist: false,
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () async {
              await repo.guardar(p);
              if (mounted) setState(() {});
            },
          ),
        ),
      );
  }

  Future<void> _eliminarTodas(int cuantas) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Eliminar las $cuantas cotizaciones?'),
        content: const Text('Se borran todas las de este equipo. Las de otros equipos no cambian.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cRojo, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar todas'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final antes = await repo.borrarTodas();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Se eliminaron $cuantas cotizaciones.'),
          persist: false,
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () async {
              await repo.restaurarTodas(antes);
              if (mounted) setState(() {});
            },
          ),
        ),
      );
  }

  Widget _tarjeta(Proyecto p) {
    final c = Cotizacion.calcular(repo.modelo, p);
    final angosto = MediaQuery.of(context).size.width < 600;
    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.nombre.isEmpty ? 'Sin nombre' : p.nombre,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: cCarbon),
        ),
        const SizedBox(height: 2),
        Text(
          [if (p.cliente.isNotEmpty) p.cliente, p.producto, fecha(p.fecha), if (c.piesLineales > 0) '${pulgadas(c.piesLineales * 12)} lineales'].join(' · '),
          style: const TextStyle(color: cTextoSuave, fontSize: 13),
        ),
      ],
    );
    final precio = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          dinero(c.precio.subtotal),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: cCarbon),
        ),
        const Text('antes de IVA', style: TextStyle(fontSize: 11, color: cTextoSuave)),
      ],
    );
    final botones = Wrap(
      children: [
        TextButton.icon(onPressed: () => _duplicar(p), icon: const Icon(Icons.copy_outlined, size: 18), label: const Text('Duplicar')),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: cRojo),
          onPressed: () => _eliminar(p),
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Eliminar'),
        ),
      ],
    );
    return Card(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _abrir(p),
        child: angosto
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: datos),
                        const SizedBox(width: 10),
                        precio,
                      ],
                    ),
                    Align(alignment: Alignment.centerRight, child: botones),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(child: datos),
                    const SizedBox(width: 12),
                    precio,
                    const SizedBox(width: 12),
                    botones,
                  ],
                ),
              ),
      ),
    );
  }
}
