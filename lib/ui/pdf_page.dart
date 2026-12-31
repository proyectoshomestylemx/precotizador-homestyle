import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../datos/descripcion.dart';
import '../datos/proyecto.dart';
import '../datos/repositorio.dart';
import 'acabado_editor.dart';
import 'estilo.dart';
import 'formato.dart';
import 'pdf.dart';

/// Reduce la foto para que quepa en el equipo y el PDF no pese. Lanza una excepción si no es una imagen.
Future<Uint8List> prepararFoto(Uint8List original, {int lado = 1100}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(original);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (w, h) {
      final mayor = w > h ? w : h;
      if (mayor <= lado) return ui.TargetImageSize(width: w, height: h);
      return ui.TargetImageSize(width: (w * lado / mayor).round(), height: (h * lado / mayor).round());
    },
  );
  final cuadro = (await codec.getNextFrame()).image;
  final datos = await cuadro.toByteData(format: ui.ImageByteFormat.rawRgba);
  final capa = img.Image.fromBytes(width: cuadro.width, height: cuadro.height, bytes: datos!.buffer, numChannels: 4);
  // Un PNG transparente queda sobre blanco, no sobre negro.
  final fondo = img.fill(
    img.Image(width: cuadro.width, height: cuadro.height),
    color: img.ColorRgb8(255, 255, 255),
  );
  cuadro.dispose();
  codec.dispose();
  return img.encodeJpg(img.compositeImage(fondo, capa), quality: 82);
}

/// Datos que lleva el PDF del cliente. Se abre antes de crearlo.
class PdfPage extends StatefulWidget {
  final Repositorio repo;
  final Proyecto proyecto;
  const PdfPage({super.key, required this.repo, required this.proyecto});
  @override
  State<PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<PdfPage> {
  Proyecto get p => widget.proyecto;
  late final Cotizacion cot = Cotizacion.calcular(widget.repo.modelo, p);
  late Uint8List? _foto = widget.repo.foto(p.id);
  late final _descripcion = TextEditingController(text: descripcionPdf(widget.repo.modelo, cot));
  late final _noIncluye = TextEditingController(text: noIncluyePdf(widget.repo.modelo, cot));
  bool _ocupado = false;

  @override
  void dispose() {
    _descripcion.dispose();
    _noIncluye.dispose();
    super.dispose();
  }

  void _cambio(VoidCallback f) {
    setState(f);
    widget.repo.guardar(p);
  }

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _elegirFoto() async {
    try {
      final r = await FilePicker.pickFiles(type: FileType.image);
      if (r.isEmpty) return;
      final Uint8List lista;
      try {
        lista = await prepararFoto(await r.first.xFile.readAsBytes());
      } catch (_) {
        if (mounted) _aviso('No se pudo leer esa imagen. Prueba con una JPG o PNG.');
        return;
      }
      final ok = await widget.repo.guardarFoto(p.id, lista);
      await widget.repo.guardar(p);
      if (!mounted) return;
      setState(() => _foto = lista);
      if (!ok) _aviso('La foto sale en este PDF, pero no se pudo guardar: falta espacio en el equipo.');
    } catch (_) {
      if (mounted) _aviso('No se pudo abrir la imagen.');
    }
  }

  Future<void> _quitarFoto() async {
    await widget.repo.guardarFoto(p.id, null);
    if (mounted) setState(() => _foto = null);
  }

  Future<void> _crear() async {
    setState(() => _ocupado = true);
    try {
      await compartirPdf(widget.repo.modelo, cot, interno: false, foto: _foto);
    } catch (_) {
      if (mounted) _aviso('No se pudo crear el PDF. Intenta otra vez.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Widget _campo(String etiqueta, String valor, ValueChanged<String> alCambiar, {TextInputType? teclado}) => TextFormField(
    initialValue: valor,
    keyboardType: teclado,
    decoration: InputDecoration(labelText: etiqueta),
    onChanged: (v) => _cambio(() => alCambiar(v.trim())),
  );

  /// Texto que arma la app y se puede cambiar a mano.
  Widget _texto(String etiqueta, TextEditingController c, {required bool aMano, required ValueChanged<String?> poner, required String Function() automatico}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: c,
            minLines: 2,
            maxLines: 8,
            decoration: InputDecoration(labelText: etiqueta, alignLabelWithHint: true),
            onChanged: (v) => _cambio(() => poner(v)),
          ),
          if (aMano)
            Row(
              children: [
                const Expanded(
                  child: Text('Lo cambiaste a mano: ya no se actualiza si cambias los muebles.', style: TextStyle(fontSize: 12.5, color: cTextoSuave)),
                ),
                TextButton(
                  onPressed: () => _cambio(() {
                    poner(null);
                    c.text = automatico();
                  }),
                  child: const Text('Usar el automático'),
                ),
              ],
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final m = widget.repo.modelo;
    final angosto = MediaQuery.of(context).size.width < 700;
    Widget dos(Widget a, Widget b) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: angosto
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), b])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: a),
                const SizedBox(width: 12),
                Expanded(child: b),
              ],
            ),
    );
    final metodos = {
      for (final x in ['Por definir', 'Efectivo', 'Transferencia', 'Tarjeta', 'Cheque', p.metodoPago]) x: x,
    };
    return Scaffold(
      appBar: barraHomeStyle(context, atras: true),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
            children: [
              const Text(
                'PDF PARA EL CLIENTE',
                style: TextStyle(color: cVerde, fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2),
              ),
              const SizedBox(height: 4),
              const Text(
                'Revisa lo que va a leer el cliente',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: cCarbon, height: 1.1),
              ),
              const SizedBox(height: 16),
              Paso(
                numero: '1',
                titulo: 'Datos del cliente',
                subtitulo: 'Lo que dejes vacío sale en blanco.',
                hijos: [
                  dos(_campo('Cliente', p.cliente, (v) => p.cliente = v), _campo('Teléfono', p.telefono, (v) => p.telefono = v, teclado: TextInputType.phone)),
                  dos(_campo('Dirección', p.direccion, (v) => p.direccion = v), _campo('No. de proyecto', p.folio, (v) => p.folio = v)),
                  dos(
                    desplegable<String>('Método de pago', p.metodoPago, metodos, (v) => _cambio(() => p.metodoPago = v)),
                    desplegable<bool>('Requiere factura', p.requiereFactura, const {false: 'No', true: 'Sí'}, (v) => _cambio(() => p.requiereFactura = v)),
                  ),
                  desplegable<bool>('Título del documento', p.esCotizacion, const {
                    false: 'Precotización (precio estimado)',
                    true: 'Cotización',
                  }, (v) => _cambio(() => p.esCotizacion = v)),
                ],
              ),
              Paso(
                numero: '2',
                titulo: 'Descripción',
                subtitulo: 'Se arma sola con los colores, jaladeras y accesorios. Puedes cambiarla.',
                hijos: [
                  if (cot.precioMuebles > 0) ...[
                    _texto(
                      'Descripción',
                      _descripcion,
                      aMano: p.descripcion != null,
                      poner: (v) => p.descripcion = v,
                      automatico: () => descripcionAutomatica(m, cot),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _texto(
                    'Qué no incluye',
                    _noIncluye,
                    aMano: p.noIncluye != null,
                    poner: (v) => p.noIncluye = v,
                    automatico: () => noIncluyeAutomatico(m, cot),
                  ),
                ],
              ),
              Paso(
                numero: '3',
                titulo: 'Foto o render',
                subtitulo: 'Opcional. Sale junto a los términos y condiciones.',
                hijos: [
                  if (_foto != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: Image.memory(_foto!, fit: BoxFit.contain, alignment: Alignment.centerLeft),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _elegirFoto,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: Text(_foto == null ? 'Agregar foto' : 'Cambiar foto'),
                      ),
                      if (_foto != null) TextButton.icon(onPressed: _quitarFoto, icon: const Icon(Icons.close), label: const Text('Quitar')),
                    ],
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: _ocupado ? null : _crear,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(_ocupado ? 'Creando el PDF…' : 'Crear PDF · ${dinero(cot.precio.total.roundToDouble()).replaceFirst('.00', '')} con IVA'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
