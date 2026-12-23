import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos.dart';

/// Guarda la rutina y los registros en el propio móvil.
class Almacen extends ChangeNotifier {
  Almacen._(this._prefs);

  final SharedPreferences _prefs;
  Rutina? rutina;
  Json? perfil;
  int siguiente = 0;

  /// Por ejercicio y día (AAAA-MM-DD), las series hechas.
  Map<String, Map<String, List<Serie>>> _registros = {};

  static Future<Almacen> abrir() async {
    final a = Almacen._(await SharedPreferences.getInstance());
    a._leer();
    return a;
  }

  void _leer() {
    try {
      final r = _prefs.getString('rutina'), p = _prefs.getString('perfil'), s = _prefs.getString('registros');
      if (r != null) rutina = Rutina(jsonDecode(r) as Json);
      if (p != null) perfil = jsonDecode(p) as Json;
      if (s != null) {
        _registros = (jsonDecode(s) as Json).map(
          (id, dias) => MapEntry(
            id,
            (dias as Json).map((d, l) => MapEntry(d, [for (final x in l as List) Serie.deJson(x as Json)])),
          ),
        );
      }
      final n = rutina?.sesiones.length ?? 0;
      siguiente = n == 0 ? 0 : (_prefs.getInt('siguiente') ?? 0) % n;
    } on Object catch (e) {
      // Datos de una versión anterior: se empieza por el cuestionario.
      debugPrint('No se pudo leer lo guardado: $e');
      rutina = null;
    }
  }

  Future<void> guardarRutina(Json perfilNuevo, Json rutinaNueva) async {
    rutina = Rutina(rutinaNueva);
    perfil = perfilNuevo;
    siguiente = 0;
    notifyListeners();
    await _prefs.setString('rutina', jsonEncode(rutinaNueva));
    await _prefs.setString('perfil', jsonEncode(perfilNuevo));
    await _prefs.setInt('siguiente', 0);
  }

  static String hoy() => DateTime.now().toIso8601String().substring(0, 10);

  List<Serie> deHoy(String id) => _registros[id]?[hoy()] ?? const [];

  List<Serie> anterior(String id) {
    final dias = _registros[id]?.keys.where((d) => d.compareTo(hoy()) < 0).toList() ?? [];
    if (dias.isEmpty) return const [];
    dias.sort();
    return _registros[id]![dias.last]!;
  }

  Future<void> apuntar(String id, Serie serie) => _cambiar(id, [...deHoy(id), serie]);

  Future<void> borrarUltima(String id) => _cambiar(id, deHoy(id).sublist(0, deHoy(id).length - 1));

  Future<void> _cambiar(String id, List<Serie> series) async {
    (_registros[id] ??= {})[hoy()] = series;
    notifyListeners();
    await _prefs.setString(
      'registros',
      jsonEncode(_registros.map((k, d) => MapEntry(k, d.map((f, l) => MapEntry(f, [for (final s in l) s.aJson()]))))),
    );
  }

  Future<void> terminar(int sesion) async {
    siguiente = (sesion + 1) % rutina!.sesiones.length;
    notifyListeners();
    await _prefs.setInt('siguiente', siguiente);
  }
}
