import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../modelo/modelo.dart';
import 'propuesta.dart';

/// La función se incluye solo en compilaciones de prueba: --dart-define=PLANO=true
const planoActivo = bool.fromEnvironment('PLANO');

class ArchivoPlano {
  final String nombre;
  final String tipo; // image/jpeg o application/pdf
  final Uint8List bytes;
  const ArchivoPlano(this.nombre, this.tipo, this.bytes);
}

/// Un problema que se le puede explicar a quien usa la app.
class ErrorPlano implements Exception {
  final String codigo;
  final String mensaje;
  const ErrorPlano(this.codigo, this.mensaje);
  @override
  String toString() => mensaje;
}

class RespuestaPlano {
  final Propuesta propuesta;
  final int tokensEntrada, tokensSalida;
  const RespuestaPlano(this.propuesta, this.tokensEntrada, this.tokensSalida);

  /// Claude Opus 5.6: US$4 y US$20 por millón de tokens (dic 2026).
  double get costoUsd => tokensEntrada * 4 / 1e6 + tokensSalida * 20 / 1e6;
}

/// Líneas, marcas y colores que la IA puede elegir, en texto corto.
String catalogoTexto(Modelo m) => [
  for (final l in m.lineasCotizables)
    for (final k in l.marcas.where((k) => k.colores.isNotEmpty)) 'línea "${l.nombre}", marca "${k.nombre}": ${k.colores.join('; ')}',
].join('\n');

class ServicioPlano {
  final http.Client cliente;
  final Uri url;
  ServicioPlano({http.Client? cliente, Uri? url}) : cliente = cliente ?? http.Client(), url = url ?? Uri.base.resolve('/api/propuesta');

  Future<RespuestaPlano> pedir({
    required Modelo modelo,
    required List<ArchivoPlano> archivos,
    required String descripcion,
    Propuesta? anterior,
    String correcciones = '',
  }) async {
    final http.Response r;
    try {
      r = await cliente
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'archivos': [
                for (final a in archivos) {'tipo': a.tipo, 'datos': base64Encode(a.bytes)},
              ],
              'descripcion': descripcion,
              'catalogo': catalogoTexto(modelo),
              if (anterior != null) ...{'propuesta': anterior.toJson(), 'correcciones': correcciones},
            }),
          )
          .timeout(const Duration(minutes: 5));
    } catch (_) {
      throw const ErrorPlano('conexion', 'No se pudo conectar. Revisa el internet; si sigue igual, recarga la página y entra otra vez con tu correo.');
    }
    final texto = utf8.decode(r.bodyBytes, allowMalformed: true);
    if (r.statusCode != 200) {
      try {
        final j = jsonDecode(texto) as Map;
        throw ErrorPlano(j['codigo'] as String, j['mensaje'] as String);
      } on ErrorPlano {
        rethrow;
      } catch (_) {
        throw ErrorPlano('servicio', 'El servicio no respondió bien (${r.statusCode}). Intenta otra vez.');
      }
    }
    return leerFlujo(texto);
  }
}

/// Lee la respuesta de la IA, que llega como eventos (SSE).
RespuestaPlano leerFlujo(String flujo) {
  final json = StringBuffer();
  var entrada = 0, salida = 0;
  String? fin;
  for (final renglon in const LineSplitter().convert(flujo)) {
    if (!renglon.startsWith('data:')) continue;
    final e = jsonDecode(renglon.substring(5)) as Map<String, dynamic>;
    switch (e['type']) {
      case 'message_start':
        final u = e['message']['usage'] as Map? ?? {};
        entrada = (u['input_tokens'] as num? ?? 0).toInt();
      case 'content_block_delta' when e['delta']['type'] == 'text_delta':
        json.write(e['delta']['text']);
      case 'message_delta':
        fin = e['delta']['stop_reason'] as String?;
        salida = (e['usage']?['output_tokens'] as num? ?? salida).toInt();
      case 'error':
        throw const ErrorPlano('ia', 'La IA se interrumpió. Intenta otra vez.');
    }
  }
  switch (fin) {
    case 'end_turn':
      break;
    case 'refusal':
      throw const ErrorPlano('rechazo', 'La IA no quiso procesar esta imagen. Prueba con otra foto del plano.');
    case 'max_tokens':
      throw const ErrorPlano('largo', 'El plano es demasiado grande para una sola propuesta. Envíalo por partes.');
    default:
      throw const ErrorPlano('incompleta', 'La respuesta llegó incompleta. Intenta otra vez.');
  }
  try {
    return RespuestaPlano(Propuesta.fromJson(jsonDecode(json.toString())), entrada, salida);
  } catch (_) {
    throw const ErrorPlano('formato', 'La propuesta llegó con un formato raro. Intenta otra vez.');
  }
}
