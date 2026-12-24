import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'servicio.dart';

const _ladoMaximo = 2000;
const _pdfMaximo = 4 * 1024 * 1024;

/// Deja la foto lista para enviar: derecha, de hasta 2000 px y en JPEG.
Future<ArchivoPlano> prepararArchivo(String nombre, Uint8List bytes) async {
  if (nombre.toLowerCase().endsWith('.pdf')) {
    if (bytes.length > _pdfMaximo) throw const ErrorPlano('tamano', 'El PDF pesa más de 4 MB. Envía solo la hoja del plano o una foto.');
    return ArchivoPlano(nombre, 'application/pdf', bytes);
  }
  try {
    final bufer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      bufer,
      getTargetSize: (w, h) {
        final mayor = w > h ? w : h;
        if (mayor <= _ladoMaximo) return ui.TargetImageSize(width: w, height: h);
        return w >= h ? const ui.TargetImageSize(width: _ladoMaximo) : const ui.TargetImageSize(height: _ladoMaximo);
      },
    );
    final foto = (await codec.getNextFrame()).image;
    final datos = await foto.toByteData(format: ui.ImageByteFormat.rawRgba);
    final jpg = await compute(_aJpeg, (datos!, foto.width, foto.height));
    foto.dispose();
    codec.dispose();
    return ArchivoPlano(nombre, 'image/jpeg', jpg);
  } catch (_) {
    throw ErrorPlano('imagen', 'No se pudo abrir "$nombre". Usa una foto JPG o PNG, o un PDF.');
  }
}

Uint8List _aJpeg((ByteData, int, int) x) {
  final (datos, ancho, alto) = x;
  final i = img.Image.fromBytes(width: ancho, height: alto, bytes: datos.buffer, numChannels: 4);
  return img.encodeJpg(i, quality: 82);
}
