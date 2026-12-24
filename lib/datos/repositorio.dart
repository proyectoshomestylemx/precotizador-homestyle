import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/modelo.dart';
import 'proyecto.dart';

/// Guarda el modelo vigente y las cotizaciones en el dispositivo.
class Repositorio {
  static const _kModelo = 'modelo_json';
  static const _kProyectos = 'proyectos_json';
  static const _kPlano = 'plano_borrador';

  late SharedPreferences _prefs;
  late Modelo modelo;
  late Modelo modeloIncluido;
  bool modeloImportado = false;

  Future<void> iniciar() async {
    _prefs = await SharedPreferences.getInstance();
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

  /// Última propuesta hecha desde un plano, para no perderla al salir de la pantalla.
  Map<String, dynamic>? leerBorradorPlano() {
    final s = _prefs.getString(_kPlano);
    if (s == null) return null;
    try {
      return jsonDecode(s) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> guardarBorradorPlano(Map<String, dynamic>? j) async {
    if (j == null) {
      await _prefs.remove(_kPlano);
    } else {
      await _prefs.setString(_kPlano, jsonEncode(j));
    }
  }
}
