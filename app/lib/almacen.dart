import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos.dart';
import 'motor.dart';

/// Guarda la rutina, el chat y los registros en el propio móvil.
class Almacen extends ChangeNotifier {
  Almacen._(this._prefs, this.motor);

  final SharedPreferences _prefs;
  final Motor motor;
  Rutina? rutina;
  Json? perfil;
  int siguiente = 0;

  /// Lo último hablado en el chat: `yo` y `texto` en cada mensaje.
  List<Json> chat = [];

  (Json, Json)? _anterior;
  bool get puedeDeshacer => _anterior != null;

  /// Por ejercicio y día (AAAA-MM-DD), las series hechas.
  Map<String, Map<String, List<Serie>>> _registros = {};

  static Future<Almacen> abrir() async {
    final a = Almacen._(await SharedPreferences.getInstance(), await Motor.abrir());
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
      if (_prefs.getString('chat') case final c?) chat = (jsonDecode(c) as List).cast<Json>();
      // Sin perfil no se puede ajustar nada: hay que rehacer el cuestionario.
      if (perfil == null) rutina = null;
      final n = rutina?.sesiones.length ?? 0;
      siguiente = n == 0 ? 0 : (_prefs.getInt('siguiente') ?? 0) % n;
    } on Object catch (e) {
      // Datos de una versión anterior: se empieza por el cuestionario.
      debugPrint('No se pudo leer lo guardado: $e');
      rutina = null;
    }
  }

  Future<void> guardarRutina(Json perfilNuevo, Json rutinaNueva) {
    _anterior = null;
    return _poner(perfilNuevo, rutinaNueva, 0);
  }

  /// Guarda un ajuste y recuerda lo anterior para poder deshacerlo.
  Future<void> ajustar(Json perfilNuevo, Json rutinaNueva) {
    _anterior = (perfil!, rutina!.json);
    return _poner(perfilNuevo, rutinaNueva, siguiente);
  }

  Future<void> deshacer() async {
    final (p, r) = _anterior!;
    _anterior = null;
    await _poner(p, r, siguiente);
  }

  Future<void> guardarChat(List<Json> mensajes) {
    chat = mensajes.length > 40 ? mensajes.sublist(mensajes.length - 40) : mensajes;
    return _prefs.setString('chat', jsonEncode(chat));
  }

  Future<void> _poner(Json perfilNuevo, Json rutinaNueva, int sesion) async {
    rutina = Rutina(rutinaNueva);
    perfil = perfilNuevo;
    siguiente = sesion % rutina!.sesiones.length;
    notifyListeners();
    await _prefs.setString('rutina', jsonEncode(rutinaNueva));
    await _prefs.setString('perfil', jsonEncode(perfilNuevo));
    await _prefs.setInt('siguiente', siguiente);
  }

  static String hoy() => DateTime.now().toIso8601String().substring(0, 10);

  List<Serie> deHoy(String id) => _registros[id]?[hoy()] ?? const [];

  List<Serie> anterior(String id) {
    final dias = _registros[id]?.keys.where((d) => d.compareTo(hoy()) < 0).toList() ?? [];
    if (dias.isEmpty) return const [];
    dias.sort();
    return _registros[id]![dias.last]!;
  }

  /// Fechas de esta semana, de lunes a domingo, con alguna serie apuntada.
  Set<String> get diasEntrenados {
    final ahora = DateTime.now(), lunes = DateTime(ahora.year, ahora.month, ahora.day - ahora.weekday + 1);
    final desde = lunes.toIso8601String().substring(0, 10);
    return {
      for (final dias in _registros.values)
        for (final MapEntry(key: dia, value: series) in dias.entries)
          if (series.isNotEmpty && dia.compareTo(desde) >= 0) dia,
    };
  }

  /// Series apuntadas esta semana.
  int get seriesSemana {
    final dias = diasEntrenados;
    return _registros.values.fold(
      0,
      (t, porDia) => t + porDia.entries.where((d) => dias.contains(d.key)).fold(0, (n, d) => n + d.value.length),
    );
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
