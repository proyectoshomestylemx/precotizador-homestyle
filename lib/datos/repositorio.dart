import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/modelo.dart';
import 'proyecto.dart';

/// Guarda el modelo vigente y las cotizaciones en el dispositivo.
class Repositorio {
  static const _kModelo = 'modelo_json';
  static const _kProyectos = 'proyectos_json';
  static const _kFoto = 'foto_';

  late SharedPreferences _prefs;
  late Modelo modelo;
  late Modelo modeloIncluido;
  bool modeloImportado = false;

  Future<void> iniciar() async {
    _prefs = await SharedPreferences.getInstance();
    await _limpiarFotos();
    final base = await rootBundle.loadString('assets/modelo.json');
    modeloIncluido = Modelo.fromJson(jsonDecode(base));
    final guardado = _prefs.getString(_kModelo);
    if (guardado != null) {
      try {
        modelo = Modelo.fromJson(jsonDecode(guardado));
        modeloImportado = true;
        return;
      } catch (_) {
        await _prefs.remove(_kModelo);
      }
    }
    modelo = modeloIncluido;
  }

  /// Valida e instala un modelo nuevo (JSON generado desde el Excel).
  Future<Modelo> importarModelo(String texto) async {
    final j = jsonDecode(texto) as Map<String, dynamic>;
    for (final k in ['version', 'precios', 'catalogo', 'lineas', 'operacion', 'comercial', 'refs']) {
      if (!j.containsKey(k)) throw FormatException('Al archivo le falta la sección "$k".');
    }
    final m = Modelo.fromJson(j);
    await _prefs.setString(_kModelo, texto);
    modelo = m;
    modeloImportado = true;
    return m;
  }

  Future<void> restaurarModelo() async {
    await _prefs.remove(_kModelo);
    modelo = modeloIncluido;
    modeloImportado = false;
  }

  /// Cotizaciones guardadas tal cual están en el dispositivo.
  List<dynamic> _guardados() {
    final s = _prefs.getString(_kProyectos);
    if (s == null) return [];
    try {
      return jsonDecode(s) as List;
    } catch (_) {
      return [];
    }
  }

  List<Proyecto> proyectos() {
    final l = <Proyecto>[];
    for (final j in _guardados()) {
      try {
        l.add(Proyecto.fromJson(j));
      } catch (_) {
        // Una cotización que no se puede leer no debe esconder a las demás.
      }
    }
    l.sort((a, b) => b.fecha.compareTo(a.fecha));
    return l;
  }

  // La foto del PDF va aparte de la cotización: así no se reescribe con cada tecla.
  // Al borrar una cotización su foto se queda hasta el siguiente arranque, por si se deshace.

  Uint8List? foto(String id) {
    final s = _prefs.getString('$_kFoto$id');
    if (s == null) return null;
    try {
      return base64Decode(s);
    } catch (_) {
      return null;
    }
  }

  /// Regresa false si el equipo ya no tiene espacio.
  Future<bool> guardarFoto(String id, Uint8List? bytes) async {
    try {
      return bytes == null ? await _prefs.remove('$_kFoto$id') : await _prefs.setString('$_kFoto$id', base64Encode(bytes));
    } catch (_) {
      return false;
    }
  }

  /// Quita las fotos de cotizaciones que ya no existen.
  Future<void> _limpiarFotos() async {
    final fotos = _prefs.getKeys().where((k) => k.startsWith(_kFoto)).toList();
    if (fotos.isEmpty) return;
    final ids = <String>{};
    final s = _prefs.getString(_kProyectos);
    if (s != null) {
      try {
        for (final j in jsonDecode(s) as List) {
          if (j is Map) ids.add('${j['id']}');
        }
      } catch (_) {
        return; // si no se puede leer la lista, no se borra nada
      }
    }
    for (final k in fotos) {
      if (!ids.contains(k.substring(_kFoto.length))) await _prefs.remove(k);
    }
  }

  static bool _es(dynamic j, String id) => j is Map && j['id'] == id;

  Future<void> guardar(Proyecto p) async {
    final l = _guardados().where((j) => !_es(j, p.id)).toList()..add(p.toJson());
    await _prefs.setString(_kProyectos, jsonEncode(l));
  }

  Future<void> borrar(String id) async {
    await _prefs.setString(_kProyectos, jsonEncode(_guardados().where((j) => !_es(j, id)).toList()));
  }

  /// Quita todas las cotizaciones de este equipo. Devuelve lo que había, para poder deshacer.
  Future<String?> borrarTodas() async {
    final antes = _prefs.getString(_kProyectos);
    await _prefs.remove(_kProyectos);
    return antes;
  }

  /// Regresa lo que quitó [borrarTodas], sin perder lo que se haya guardado después.
  Future<void> restaurarTodas(String? antes) async {
    if (antes == null) return;
    final nuevas = _guardados();
    final ids = {
      for (final j in nuevas)
        if (j is Map) j['id'],
    };
    final previas = (jsonDecode(antes) as List).where((j) => !(j is Map && ids.contains(j['id'])));
    await _prefs.setString(_kProyectos, jsonEncode([...previas, ...nuevas]));
  }
}
