import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../datos/proyecto.dart';
import '../datos/repositorio.dart';
import '../ui/acabado_editor.dart';
import '../ui/estilo.dart';
import '../ui/formato.dart';
import 'dibujo.dart';
import 'imagen.dart';
import 'propuesta.dart';
import 'servicio.dart';

const _cDuda = Color(0xFFB45309);

/// Sube un plano, revisa la propuesta de la IA y la convierte en cotización.
/// Regresa el proyecto nuevo, o null si no se pasó a cotización.
class PlanoPage extends StatefulWidget {
  final Repositorio repo;
  final ServicioPlano? servicio;
  const PlanoPage({super.key, required this.repo, this.servicio});
  @override
  State<PlanoPage> createState() => _PlanoPageState();
}

class _PlanoPageState extends State<PlanoPage> {
  late final ServicioPlano _servicio = widget.servicio ?? ServicioPlano();
  final _descripcion = TextEditingController();
  final _correccion = TextEditingController();
  final _scroll = ScrollController();
  final List<ArchivoPlano> _archivos = [];
  final Map<int, String> _respuestas = {};

  Propuesta? _p;
  bool _esEjemplo = false;
  bool _pidiendo = false;
  int _segundos = 0;
  Timer? _reloj;
  String? _error;
  double _costo = 0;

  @override
  void initState() {
    super.initState();
    final b = widget.repo.leerBorradorPlano();
    if (b != null) {
      try {
        _p = Propuesta.fromJson(b['propuesta']);
        _descripcion.text = b['descripcion'] ?? '';
        _esEjemplo = b['ejemplo'] ?? false;
      } catch (_) {
        widget.repo.guardarBorradorPlano(null);
      }
    }
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _descripcion.dispose();
    _correccion.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _guardarBorrador() =>
      widget.repo.guardarBorradorPlano(_p == null ? null : {'propuesta': _p!.toJson(), 'descripcion': _descripcion.text, 'ejemplo': _esEjemplo});

  void _cambio(VoidCallback f) {
    setState(f);
    _guardarBorrador();
  }

  Future<void> _elegir() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf']);
    for (final f in res) {
      if (_archivos.length >= 4) {
        setState(() => _error = 'Se pueden enviar hasta 4 archivos.');
        break;
      }
      try {
        final a = await prepararArchivo(f.name, await f.xFile.readAsBytes());
        if (!mounted) return;
        setState(() {
          _archivos.add(a);
          _error = null;
        });
      } on ErrorPlano catch (e) {
        if (!mounted) return;
        setState(() => _error = e.mensaje);
      }
    }
  }

  Future<void> _pedir({bool corregir = false}) async {
    final dudas = _p?.dudas ?? const <Duda>[];
    final correcciones = [
      for (final e in _respuestas.entries)
        if (e.key < dudas.length && e.value.trim().isNotEmpty) '- ${dudas[e.key].pregunta} ${e.value.trim()}',
      if (_correccion.text.trim().isNotEmpty) _correccion.text.trim(),
    ].join('\n');
    setState(() {
      _pidiendo = true;
      _error = null;
      _segundos = 0;
    });
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _segundos++));
    try {
      final r = await _servicio.pedir(
        modelo: widget.repo.modelo,
        archivos: _archivos,
        descripcion: _descripcion.text,
        anterior: corregir ? _p : null,
        correcciones: correcciones,
      );
      if (!mounted) return;
      _cambio(() {
        _p = r.propuesta;
        _esEjemplo = corregir && _esEjemplo;
        _costo += r.costoUsd;
        _respuestas.clear();
        _correccion.clear();
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } on ErrorPlano catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      _reloj?.cancel();
      if (mounted) setState(() => _pidiendo = false);
    }
  }

  Future<void> _verEjemplo() async {
    final j = jsonDecode(await rootBundle.loadString('assets/plano/ejemplo.json'));
    if (!mounted) return;
    _cambio(() {
      _p = Propuesta.fromJson(j);
      _esEjemplo = true;
      _respuestas.clear();
      _error = null;
    });
  }

  Future<void> _empezarDeNuevo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Empezar con otro plano?'),
        content: const Text('Se quita esta propuesta. Las cotizaciones que ya creaste no cambian.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Empezar de nuevo')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _cambio(() {
      _p = null;
      _esEjemplo = false;
      _costo = 0;
      _archivos.clear();
      _respuestas.clear();
      _descripcion.clear();
      _correccion.clear();
      _error = null;
    });
  }

  Future<void> _pasar() async {
    final p = _p!;
    final n = p.medidasPorConfirmar;
    if (n > 0) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(n == 1 ? 'Falta confirmar 1 medida' : 'Faltan por confirmar $n medidas'),
          content: const Text('Están en naranja en la lista. Si alguna no es correcta, el precio tampoco lo será.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Pasar así')),
            FilledButton(onPressed: () => Navigator.pop(context, false), child: const Text('Revisar')),
          ],
        ),
      );
      if (seguir != true || !mounted) return;
    }
    final Proyecto nuevo = p.aProyecto(widget.repo.modelo);
    await widget.repo.guardar(nuevo);
    if (mounted) Navigator.of(context).pop(nuevo);
  }

  Future<void> _editar(MueblePropuesto x) async {
    final r = await showDialog<MueblePropuesto>(context: context, builder: (_) => _EditorMueble(x.copia()));
    if (r == null) return;
    _cambio(() {
      final i = _p!.muebles.indexOf(x);
      if (i >= 0) _p!.muebles[i] = r;
    });
  }

  Future<void> _agregar() async {
    final muros = _p!.murosUsados;
    final r = await showDialog<MueblePropuesto>(
      context: context,
      builder: (_) => _EditorMueble(MueblePropuesto(nombre: 'Mueble nuevo', muro: muros.isEmpty ? MuroPlano.fondo : muros.first)),
    );
    if (r != null) _cambio(() => _p!.muebles.add(r));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: barraHomeStyle(context, atras: true),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 48),
            children: [
              const Text(
                'Proponer desde un plano',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: cCarbon),
              ),
              const SizedBox(height: 4),
              const Text('Función en prueba. La IA propone los muebles y tú los revisas; el precio lo calcula la app.', style: TextStyle(color: cTextoSuave)),
              const SizedBox(height: 16),
              if (_error != null) _Franja(_error!, color: cRojo, icono: Icons.error_outline),
              if (_pidiendo) _espera() else if (_p == null) _formulario() else ..._revision(_p!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _espera() => Paso(
    numero: '…',
    titulo: 'Leyendo el plano',
    subtitulo: 'Puede tardar uno o dos minutos. Deja abierta esta pantalla.',
    hijos: [
      const LinearProgressIndicator(color: cVerde, backgroundColor: cLimaSuave),
      const SizedBox(height: 10),
      Text('Van $_segundos segundos', style: const TextStyle(color: cTextoSuave)),
    ],
  );

  Widget _archivosElegidos() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final a in _archivos)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: a.tipo == 'application/pdf'
                    ? const SizedBox(width: 56, height: 56, child: Icon(Icons.picture_as_pdf_outlined, size: 32))
                    : Image.memory(a.bytes, width: 56, height: 56, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(a.nombre, overflow: TextOverflow.ellipsis)),
              IconButton(tooltip: 'Quitar', icon: const Icon(Icons.close), onPressed: () => setState(() => _archivos.remove(a))),
            ],
          ),
        ),
      OutlinedButton.icon(
        onPressed: _archivos.length >= 4 ? null : _elegir,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: Text(_archivos.isEmpty ? 'Tomar foto o elegir archivo' : 'Agregar otro'),
      ),
    ],
  );

  Widget _formulario() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Paso(
        numero: '01',
        titulo: 'Plano',
        subtitulo: 'Croquis a mano, plano en limpio o PDF. También puedes agregar un render o foto del estilo. Tapa el nombre del cliente si aparece.',
        hijos: [_archivosElegidos()],
      ),
      Paso(
        numero: '02',
        titulo: 'Descripción',
        subtitulo: 'Qué mueble es, el alto, el color y lo que no se vea en el plano.',
        hijos: [
          TextField(
            controller: _descripcion,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Walk-in closet en U, tocador al centro con espejo, melamina clara, jaladera negra, 84″ de alto. Medidas en pulgadas.',
              hintMaxLines: 4,
            ),
          ),
        ],
      ),
      FilledButton.icon(onPressed: _archivos.isEmpty ? null : _pedir, icon: const Icon(Icons.auto_awesome_outlined), label: const Text('Proponer muebles')),
      const SizedBox(height: 8),
      TextButton(onPressed: _verEjemplo, child: const Text('Ver un ejemplo: walk-in closet en U')),
    ],
  );

  List<Widget> _revision(Propuesta p) {
    final avisos = p.avisos();
    final acabado = p.acabadoDe(widget.repo.modelo);
    final puedeCorregir = _respuestas.values.any((x) => x.trim().isNotEmpty) || _correccion.text.trim().isNotEmpty;
    return [
      if (_esEjemplo)
        const _Franja(
          'Este es un ejemplo ya preparado, no una lectura de la IA. Puedes editarlo y pasarlo a cotización.',
          color: cVerde,
          icono: Icons.info_outline,
        ),
      Paso(
        numero: '01',
        titulo: p.titulo.isEmpty ? 'Propuesta' : p.titulo,
        subtitulo: p.resumen,
        accion: TextButton(onPressed: _empezarDeNuevo, child: const Text('Otro plano')),
        hijos: [
          for (final a in avisos) _Franja(a, color: _cDuda, icono: Icons.straighten),
          if (p.muebles.isNotEmpty) DibujoPropuesta(p),
        ],
      ),
      Paso(
        numero: '02',
        titulo: 'Muebles y medidas',
        subtitulo: p.medidasPorConfirmar > 0
            ? 'Toca las medidas en naranja para confirmarlas, o edita el mueble si no son correctas.'
            : 'Toca un mueble para cambiarlo.',
        hijos: [
          _confirmarJuntas(p),
          for (var i = 0; i < p.muebles.length; i++) _mueble(i, p.muebles[i]),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: _agregar, icon: const Icon(Icons.add), label: const Text('Agregar mueble')),
          ),
        ],
        pie: [('Muebles', '${p.muebles.length}'), ('Por confirmar', '${p.medidasPorConfirmar}')],
      ),
      Paso(
        numero: '03',
        titulo: 'Diseño',
        hijos: [
          Text(
            acabado == null ? 'Sin acabado elegido: la cotización usará el de inicio.' : '${acabado.color} · ${acabado.marca} · ${acabado.linea}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (acabado != null && acabado.jaladera != 'Ninguna') Text('Jaladera ${acabado.jaladera}. El modelo se elige en la cotización.'),
          if (p.acabado.motivo.isNotEmpty) Text(p.acabado.motivo, style: const TextStyle(color: cTextoSuave)),
          if (p.complementos.isNotEmpty) ...[
            const SizedBox(height: 6),
            Subtitulo(
              'Aparte de los muebles',
              ayuda: p.closet() == null
                  ? 'No pasan solos a la cotización. Agrégalos ahí en Extras o Accesorios.'
                  : 'El zoclo y el remate del clóset ya van incluidos. Lo demás agrégalo en la cotización, en Extras.',
            ),
            for (final x in p.complementos) Text('• $x'),
          ],
        ],
      ),
      Paso(
        numero: '04',
        titulo: p.dudas.isEmpty ? 'Correcciones' : 'Dudas y correcciones',
        subtitulo: 'Contesta lo que sepas y pide una propuesta actualizada.',
        hijos: [
          for (var i = 0; i < p.dudas.length; i++) _duda(i, p.dudas[i]),
          TextField(
            controller: _correccion,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Otra corrección', hintText: 'Haz las torres de 24″ y quita un cajón del tocador.'),
            onChanged: (_) => setState(() {}),
          ),
          if (_archivos.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Si quieres que vuelva a ver el plano, agrega la foto:', style: TextStyle(color: cTextoSuave, fontSize: 13)),
            ),
          const SizedBox(height: 8),
          _archivosElegidos(),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: puedeCorregir ? () => _pedir(corregir: true) : null,
            icon: const Icon(Icons.refresh),
            label: const Text('Actualizar propuesta'),
          ),
        ],
      ),
      FilledButton.icon(onPressed: p.tramos().isEmpty ? null : _pasar, icon: const Icon(Icons.request_quote_outlined), label: const Text('Pasar a cotización')),
      if (_costo > 0)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            'Uso de la IA en esta propuesta: US\$${_costo.toStringAsFixed(2)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: cTextoSuave, fontSize: 12.5),
          ),
        ),
    ];
  }

  Widget _duda(int i, Duda d) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(d.pregunta, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (d.opciones.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in d.opciones)
                ChoiceChip(
                  label: Text(o),
                  selected: _respuestas[i] == o,
                  selectedColor: cLimaSuave,
                  onSelected: (v) => setState(() => v ? _respuestas[i] = o : _respuestas.remove(i)),
                ),
            ],
          )
        else
          TextFormField(
            key: ValueKey('duda$i${d.pregunta}'),
            initialValue: _respuestas[i] ?? '',
            decoration: const InputDecoration(hintText: 'Tu respuesta'),
            onChanged: (v) => setState(() => _respuestas[i] = v),
          ),
      ],
    ),
  );

  /// La misma medida dudosa en varios muebles se confirma de un toque.
  Widget _confirmarJuntas(Propuesta p) {
    final grupos = <(String, double), List<MueblePropuesto>>{};
    for (final x in p.muebles) {
      for (final k in x.porConfirmar) {
        (grupos[(k, x.medida(k))] ??= []).add(x);
      }
    }
    grupos.removeWhere((_, l) => l.length < 2);
    if (grupos.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(key: (k, v), value: l) in grupos.entries)
            _chipConfirmar('Confirmar $k ${pulgadas(v)} en los ${l.length}', () {
              for (final x in l) {
                x.porConfirmar.remove(k);
              }
            }),
        ],
      ),
    );
  }

  Widget _chipConfirmar(String texto, VoidCallback alTocar) => ActionChip(
    avatar: const Icon(Icons.check, size: 16, color: _cDuda),
    side: const BorderSide(color: _cDuda),
    backgroundColor: Colors.white,
    label: Text(
      texto,
      style: const TextStyle(color: _cDuda, fontWeight: FontWeight.w700),
    ),
    onPressed: () => _cambio(alTocar),
  );

  Widget _mueble(int i, MueblePropuesto x) {
    final contenido = [
      if (x.puertas > 0) '${x.puertas} puerta${x.puertas == 1 ? '' : 's'}',
      if (x.cajones > 0) '${x.cajones} caj${x.cajones == 1 ? 'ón' : 'ones'}',
      if (x.entrepanos > 0) '${x.entrepanos} entrepaño${x.entrepanos == 1 ? '' : 's'}',
      if (x.tubos > 0) '${x.tubos} tubo${x.tubos == 1 ? '' : 's'}',
    ].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _editar(x),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: cCarbon,
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      x.nombre,
                      style: const TextStyle(fontWeight: FontWeight.w800, color: cCarbon),
                    ),
                    Text(
                      '${x.muro.titulo} · ${pulgadas(x.ancho)} ancho × ${pulgadas(x.alto)} alto × ${pulgadas(x.fondo)} fondo',
                      style: const TextStyle(fontSize: 13.5),
                    ),
                    if (contenido.isNotEmpty) Text(contenido, style: const TextStyle(fontSize: 13, color: cTextoSuave)),
                    if (x.nota.isNotEmpty) Text(x.nota, style: const TextStyle(fontSize: 13, color: cTextoSuave)),
                    if (x.porConfirmar.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [for (final k in x.porConfirmar) _chipConfirmar('Confirmar $k ${pulgadas(x.medida(k))}', () => x.porConfirmar.remove(k))],
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Quitar mueble',
                icon: const Icon(Icons.delete_outline, color: cTextoSuave),
                onPressed: () {
                  _cambio(() => _p!.muebles.remove(x));
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text('Se quitó "${x.nombre}".'),
                        persist: false,
                        action: SnackBarAction(
                          label: 'Deshacer',
                          onPressed: () {
                            if (_p != null) _cambio(() => _p!.muebles.insert(i.clamp(0, _p!.muebles.length), x));
                          },
                        ),
                      ),
                    );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Franja extends StatelessWidget {
  final String texto;
  final Color color;
  final IconData icono;
  const _Franja(this.texto, {required this.color, required this.icono});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// Edita un mueble. Cambiar una medida la da por confirmada.
class _EditorMueble extends StatefulWidget {
  final MueblePropuesto mueble;
  const _EditorMueble(this.mueble);
  @override
  State<_EditorMueble> createState() => _EditorMuebleState();
}

class _EditorMuebleState extends State<_EditorMueble> {
  MueblePropuesto get x => widget.mueble;

  Widget _medida(String etiqueta, double valor, ValueChanged<double> poner, {String? confirma}) => TextFormField(
    initialValue: numero(valor),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: etiqueta, suffixText: '″'),
    onChanged: (t) {
      final v = double.tryParse(t.replaceAll(',', '').trim());
      if (v == null || v < 0) return;
      setState(() {
        poner(v);
        if (confirma != null) x.porConfirmar.remove(confirma);
      });
    },
  );

  Widget _contador(String etiqueta, int valor, ValueChanged<int> poner) => Row(
    children: [
      Expanded(child: Text(etiqueta)),
      IconButton(
        tooltip: 'Menos ${etiqueta.toLowerCase()}',
        onPressed: valor == 0 ? null : () => setState(() => poner(valor - 1)),
        icon: const Icon(Icons.remove_circle_outline),
      ),
      SizedBox(
        width: 24,
        child: Text(
          '$valor',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      IconButton(tooltip: 'Más ${etiqueta.toLowerCase()}', onPressed: () => setState(() => poner(valor + 1)), icon: const Icon(Icons.add_circle_outline)),
    ],
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Mueble'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            TextFormField(
              initialValue: x.nombre,
              decoration: const InputDecoration(labelText: 'Nombre'),
              onChanged: (v) => x.nombre = v,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: desplegable<MuroPlano>('Dónde va', x.muro, {for (final m in MuroPlano.values) m: m.titulo}, (v) => setState(() => x.muro = v))),
                const SizedBox(width: 10),
                Expanded(child: desplegable<TipoMueble>('Tipo', x.tipo, {for (final t in TipoMueble.values) t: t.titulo}, (v) => setState(() => x.tipo = v))),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _medida('Ancho', x.ancho, (v) => x.ancho = v, confirma: 'ancho')),
                const SizedBox(width: 8),
                Expanded(child: _medida('Alto', x.alto, (v) => x.alto = v, confirma: 'alto')),
                const SizedBox(width: 8),
                Expanded(child: _medida('Fondo', x.fondo, (v) => x.fondo = v, confirma: 'fondo')),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _medida('Espacio antes', x.separacion, (v) => x.separacion = v)),
                const SizedBox(width: 8),
                Expanded(child: _medida('Oculto en esquina', x.ocultoEnEsquina, (v) => x.ocultoEnEsquina = v)),
                const SizedBox(width: 8),
                Expanded(child: _medida('Desde el piso', x.desdePiso, (v) => x.desdePiso = v)),
              ],
            ),
            const SizedBox(height: 10),
            _contador('Puertas', x.puertas, (v) => x.puertas = v),
            _contador('Cajones', x.cajones, (v) => x.cajones = v),
            _contador('Entrepaños', x.entrepanos, (v) => x.entrepanos = v),
            _contador('Tubos', x.tubos, (v) => x.tubos = v),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: x.medidasCompletas ? () => Navigator.pop(context, x) : null, child: const Text('Guardar')),
    ],
  );
}
