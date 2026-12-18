import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/repositorio.dart';
import 'formato.dart';

/// Muestra el modelo vigente y permite importar uno nuevo sin reinstalar la app.
class ModeloPage extends StatefulWidget {
  final Repositorio repo;
  const ModeloPage({super.key, required this.repo});
  @override
  State<ModeloPage> createState() => _ModeloPageState();
}

class _ModeloPageState extends State<ModeloPage> {
  String _filtro = '';

  Future<void> _importar() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    if (res.isEmpty) return;
    try {
      final bytes = await res.single.xFile.readAsBytes();
      final m = await widget.repo.importarModelo(utf8.decode(bytes));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Modelo ${m.version} instalado.')));
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo importar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.repo.modelo;
    final precios = m.precios.values.where((p) => _filtro.isEmpty || p.nombre.toLowerCase().contains(_filtro.toLowerCase())).toList();
    final op = m.op;
    return Scaffold(
      appBar: AppBar(title: const Text('Modelo de precios')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Modelo ${m.version}', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text('Generado el ${m.fecha} desde ${m.fuente['archivo']} (${m.fuente['versionExcel']}).'),
                      Text('Precios al ${m.fuente['preciosActualizados']} · Sueldos al ${m.fuente['sueldosActualizados']}.'),
                      Text(
                        '${m.precios.length} precios · ${m.catalogo.length} piezas de catálogo · '
                        '${m.lineas.length} líneas · ${m.ciudades.length} ciudades.',
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(onPressed: _importar, icon: const Icon(Icons.upload_file), label: const Text('Importar modelo (.json)')),
                          if (widget.repo.modeloImportado)
                            OutlinedButton.icon(
                              onPressed: () async {
                                await widget.repo.restaurarModelo();
                                setState(() {});
                              },
                              icon: const Icon(Icons.restore),
                              label: const Text('Volver al modelo incluido'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Para actualizar precios: edita el Excel, corre herramientas/extraer_modelo.py y '
                        'importa aquí el modelo.json que genera.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              Card(
                child: ExpansionTile(
                  title: const Text('Reglas de operación'),
                  children: [for (final e in op.entries) ListTile(dense: true, title: Text(e.key), trailing: Text(numero(e.value)))],
                ),
              ),
              Card(
                child: ExpansionTile(
                  title: const Text('Sueldos'),
                  children: [
                    for (final s in m.sueldos)
                      ListTile(
                        dense: true,
                        title: Text(s.nombre.isEmpty ? '-' : s.nombre),
                        subtitle: Text(s.departamento),
                        trailing: Text('${dinero(s.semanal)} / semana'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Buscar material'),
                onChanged: (v) => setState(() => _filtro = v),
              ),
              const SizedBox(height: 8),
              for (final p in precios.take(200))
                ListTile(
                  dense: true,
                  title: Text(p.nombre),
                  subtitle: Text('${p.um}${p.pie2 > 0 ? ' · ${numero(p.pie2)} ft²' : ''}'),
                  trailing: Text(dinero(p.min)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
