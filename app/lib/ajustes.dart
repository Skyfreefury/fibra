import 'dart:convert';

import 'modelos.dart';
import 'motor.dart';

/// Un cambio pedido con los botones, el chat o la IA. Todos pasan por [ajustar].
///
/// - `anadir`: `id` o `musculo`, y `sesion` si se quiere una concreta
/// - `quitar`: `id` y `sesion` opcional
/// - `cambiar`: `id`, `por` opcional y `sesion` opcional
/// - `series`: `id`, `valor` (lo que se suma o resta) y `sesion` opcional
/// - `minutos` y `dias`: `valor`. Crean la rutina de nuevo
/// - `molestia`: `zona`. `excluir`: `id`. Sustituyen lo que ya no vale
typedef Cambio = Json;

class ErrorAjuste implements Exception {
  const ErrorAjuste(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

const maxEjercicios = 10;
const maxSeriesEjercicio = 6;

Json _copia(Json j) => jsonDecode(jsonEncode(j)) as Json;
List<Json> sesionesDe(Json rutina) => (rutina['sesiones'] as List).cast<Json>();
String _id(Json pautado) => pautado['ejercicio']['id'] as String;

/// Aplica los cambios sobre una copia y recalcula tiempos, series, decisiones y avisos.
(Json, Json) ajustar(Motor motor, Json perfilActual, Json rutinaActual, List<Cambio> cambios) {
  final perfil = _copia(perfilActual);
  var rutina = _copia(rutinaActual);

  for (final c in cambios) {
    final sesiones = sesionesDe(rutina);
    switch (c['tipo']) {
      case 'minutos' || 'dias':
        final campo = c['tipo'] as String, valor = c['valor'] as int;
        final (bajo, alto) = campo == 'dias' ? (2, 6) : (20, 120);
        if (valor < bajo || valor > alto) {
          throw ErrorAjuste('Fibra crea rutinas de $bajo a $alto ${campo == 'dias' ? 'días por semana' : 'minutos'}.');
        }
        perfil[campo] = valor;
        if (campo == 'dias') perfil.remove('dias_semana');
        rutina = _copia(motor.rutinaPorReglas(perfil));
      case 'molestia':
        perfil['molestias'] = {...perfil['molestias'] as List, c['zona']}.toList();
        _sustituirNoPermitidos(motor, perfil, sesiones);
      case 'excluir':
        perfil['excluidos'] = {...?perfil['excluidos'] as List?, c['id']}.toList();
        (perfil['favoritos'] as List?)?.remove(c['id']);
        _sustituirNoPermitidos(motor, perfil, sesiones);
      case 'anadir':
        _anadir(motor, perfil, sesiones, c);
      case 'quitar':
        _enCada(sesiones, c, (s, n) => _quitar(s, n));
      case 'cambiar':
        _enCada(sesiones, c, (s, n) => _cambiar(motor, perfil, sesiones, s, n, c['por'] as String?));
      case 'series':
        _enCada(sesiones, c, (s, n) {
          final e = ejerciciosDe(s)[n], series = (e['series'] as int) + (c['valor'] as int);
          if (series < 1 || series > maxSeriesEjercicio) {
            throw ErrorAjuste('${e['ejercicio']['nombre']} puede tener de 1 a $maxSeriesEjercicio series.');
          }
          e['series'] = series;
        });
      default:
        throw const ErrorAjuste('Ese cambio no se puede hacer.');
    }
  }
  return (perfil, _recomponer(motor, perfil, rutina));
}

Json _recomponer(Motor motor, Json perfil, Json rutina) {
  final sesiones = sesionesDe(rutina);
  for (final s in sesiones) {
    s['minutos_estimados'] = minutos(ejerciciosDe(s));
  }
  final nueva = motor.componer(perfil, sesiones, rutina['origen'] as String, rutina['resumen'] as String);
  final limite = perfil['minutos'] as int;
  final largas = [
    for (final s in sesiones)
      if ((s['minutos_estimados'] as int) > limite + 5) '${s['nombre']} (${s['minutos_estimados']} min)',
  ];
  final altos = [
    for (final MapEntry(:key, :value) in volumen(sesiones).entries)
      if (value > maxSeriesMusculo) musculos[key]!.toLowerCase(),
  ];
  return {
    ...nueva,
    'avisos': [
      if (largas.isNotEmpty) 'Pasan de tus $limite minutos: ${largas.join(', ')}.',
      if (altos.isNotEmpty)
        'Más de $maxSeriesMusculo series semanales en: ${altos.join(', ')}. Vigila que te recuperes bien.',
      ...nueva['avisos'] as List<String>,
    ],
  };
}

/// Ejecuta [hacer] en cada sesión que tenga el ejercicio, o solo en la pedida.
void _enCada(List<Json> sesiones, Cambio c, void Function(Json sesion, int posicion) hacer) {
  var hechos = 0;
  for (final (i, s) in sesiones.indexed) {
    if (c['sesion'] != null && c['sesion'] != i) continue;
    final n = ejerciciosDe(s).indexWhere((e) => _id(e) == c['id']);
    if (n < 0) continue;
    hacer(s, n);
    hechos++;
  }
  if (hechos == 0) throw const ErrorAjuste('Ese ejercicio no está en tu rutina.');
}

void _quitar(Json s, int n) {
  if (ejerciciosDe(s).length == 1) throw ErrorAjuste('${s['nombre']} se quedaría sin ejercicios.');
  (s['ejercicios'] as List).removeAt(n);
}

/// Los dos primeros ejercicios compuestos de la sesión son los principales.
bool _principal(Json s, int n) => ejerciciosDe(s).take(n).where((e) => e['ejercicio']['compuesto'] as bool).length < 2;

Map<String, int> _usos(List<Json> sesiones) {
  final usos = <String, int>{};
  for (final e in sesiones.expand(ejerciciosDe)) {
    usos.update(_id(e), (n) => n + 1, ifAbsent: () => 1);
  }
  return usos;
}

void _anadir(Motor motor, Json perfil, List<Json> sesiones, Cambio c) {
  final permitidos = motor.candidatos(perfil);
  final pedido = c['id'] as String?;
  final musculo = pedido == null ? c['musculo'] as String : motor.ejercicio(pedido)['musculo'] as String;
  final opciones = permitidos.where((e) => pedido == null ? e['musculo'] == musculo : e['id'] == pedido).toList();
  final nombre = musculos[musculo]!.toLowerCase();
  if (opciones.isEmpty) {
    throw ErrorAjuste(
      pedido == null
          ? 'Con tu material y molestias no hay ejercicios de $nombre en el catálogo.'
          : motor.porQueNo(perfil, motor.ejercicio(pedido)),
    );
  }

  List<Json> libresEn(Json s) {
    final puestos = {for (final e in ejerciciosDe(s)) _id(e)};
    return opciones.where((e) => !puestos.contains(e['id'])).toList();
  }

  // Primero donde ya se trabaja ese músculo y, entre esas, la sesión más corta.
  final posibles = [
    for (final (i, s) in sesiones.indexed)
      if ((c['sesion'] == null || c['sesion'] == i) && ejerciciosDe(s).length < maxEjercicios && libresEn(s).isNotEmpty)
        s,
  ];
  if (posibles.isEmpty) {
    throw ErrorAjuste('No caben más ejercicios de $nombre: ya están todos puestos o la sesión tiene $maxEjercicios.');
  }
  int orden(Json s) =>
      (ejerciciosDe(s).any((e) => e['ejercicio']['musculo'] == musculo) ? 0 : 1000) + minutos(ejerciciosDe(s));
  final s = posibles.reduce((a, b) => orden(b) < orden(a) ? b : a);
  final e = motor.elegir(perfil, libresEn(s), _usos(sesiones));
  final lista = s['ejercicios'] as List;
  final corte = e['compuesto'] as bool
      ? ejerciciosDe(s).lastIndexWhere((x) => x['ejercicio']['compuesto'] as bool) + 1
      : lista.length;
  lista.insert(corte, pautar(perfil, e, false, motivo: 'Lo has añadido tú. ${motivoDe(e)}'));
}

void _cambiar(Motor motor, Json perfil, List<Json> sesiones, Json s, int n, String? por) {
  final viejo = ejerciciosDe(s)[n], e = viejo['ejercicio'] as Json;
  final Json nuevo;
  if (por != null) {
    nuevo = motor.ejercicio(por);
    if (!motor.candidatos(perfil).any((x) => x['id'] == por)) throw ErrorAjuste(motor.porQueNo(perfil, nuevo));
    if (ejerciciosDe(s).any((x) => _id(x) == por)) {
      throw ErrorAjuste('${nuevo['nombre']} ya está en ${s['nombre']}.');
    }
  } else {
    final libres = alternativas(motor, perfil, s, e);
    if (libres.isEmpty) throw ErrorAjuste('No hay otro ejercicio parecido a ${e['nombre']} con tu material.');
    nuevo = motor.elegir(perfil, libres, _usos(sesiones));
  }
  ejerciciosDe(s)[n].addAll(
    pautar(perfil, nuevo, _principal(s, n), series: viejo['series'] as int, motivo: 'Sustituye a ${e['nombre']}.'),
  );
}

/// Ejercicios que pueden ocupar el sitio de [e]: el mismo gesto o, si no hay, el mismo músculo.
List<Json> alternativas(Motor motor, Json perfil, Json sesion, Json e, {bool todas = false}) {
  final puestos = {for (final x in ejerciciosDe(sesion)) _id(x)};
  final mismos = motor
      .candidatos(perfil)
      .where((x) => !puestos.contains(x['id']) && (x['patron'] == e['patron'] || x['musculo'] == e['musculo']))
      .toList();
  final gesto = mismos.where((x) => x['patron'] == e['patron']).toList();
  if (todas) return [...gesto, ...mismos.where((x) => x['patron'] != e['patron'])];
  return gesto.isEmpty ? mismos : gesto;
}

void _sustituirNoPermitidos(Motor motor, Json perfil, List<Json> sesiones) {
  final permitidos = {for (final e in motor.candidatos(perfil)) e['id']};
  for (final s in sesiones) {
    for (var n = ejerciciosDe(s).length - 1; n >= 0; n--) {
      final e = ejerciciosDe(s)[n]['ejercicio'] as Json;
      if (permitidos.contains(e['id'])) continue;
      if (alternativas(motor, perfil, s, e).isEmpty) {
        _quitar(s, n);
      } else {
        _cambiar(motor, perfil, sesiones, s, n, null);
      }
    }
  }
}

/// Qué cambia entre dos rutinas, en frases cortas.
List<String> diferencias(Json antes, Json despues) {
  final a = sesionesDe(antes), b = sesionesDe(despues);
  if (a.length != b.length || [for (final (i, s) in a.indexed) s['nombre'] != b[i]['nombre']].contains(true)) {
    return ['La rutina se crea de nuevo con ${b.length} sesiones: ${b.map((s) => s['nombre']).join(', ')}.'];
  }
  final frases = <String>[];
  for (final (i, s) in a.indexed) {
    final viejos = {for (final e in ejerciciosDe(s)) _id(e): e},
        nuevos = {for (final e in ejerciciosDe(b[i])) _id(e): e};
    String nombre(Json e) => '${e['ejercicio']['nombre']}, ${e['series']} series';
    final partes = [
      for (final e in viejos.entries)
        if (!nuevos.containsKey(e.key)) 'fuera ${e.value['ejercicio']['nombre']}',
      for (final e in nuevos.entries)
        if (!viejos.containsKey(e.key))
          'entra ${nombre(e.value)}'
        else if (viejos[e.key]!['series'] != e.value['series'])
          '${e.value['ejercicio']['nombre']} pasa de ${viejos[e.key]!['series']} a ${e.value['series']} series',
    ];
    if (partes.isEmpty) continue;
    frases.add('${s['nombre']}: ${partes.join('; ')}. Dura ${b[i]['minutos_estimados']} min.');
  }
  final va = volumen(a), vb = volumen(b);
  final musculosCambiados = [
    for (final m in musculos.keys)
      if ((va[m] ?? 0) != (vb[m] ?? 0)) '${musculos[m]} de ${numero(va[m] ?? 0)} a ${numero(vb[m] ?? 0)}',
  ];
  if (musculosCambiados.isNotEmpty) frases.add('Series por semana: ${musculosCambiados.join(', ')}.');
  return frases;
}
