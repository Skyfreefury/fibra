import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'modelos.dart';
import 'motor.dart';

typedef CrearRutina = Future<Json> Function(Json perfil);
typedef Generador = Future<String> Function(String instrucciones, String peticion);

const _modelo = 'gemini-3.8-flash';

/// Solo para uso propio: la capa gratuita de Gemini no se puede ofrecer al público del EEE.
/// Se activa al compilar con --dart-define=FIBRA_IA=true.
const hayIA = !kIsWeb && bool.fromEnvironment('FIBRA_IA');

/// Clave personal de Gemini, cifrada por el sistema del móvil.
class Clave {
  static const _caja = FlutterSecureStorage();

  static Future<String?> leer() async {
    if (!hayIA) return null;
    try {
      return await _caja.read(key: 'gemini');
    } on Exception catch (e) {
      // Una copia restaurada en otro móvil no se puede descifrar: se pide la clave de nuevo.
      debugPrint('No se pudo leer la clave: ${e.runtimeType}');
      return null;
    }
  }

  static Future<void> guardar(String clave) => _caja.write(key: 'gemini', value: clave);
  static Future<void> borrar() => _caja.delete(key: 'gemini');
}

Future<Json> crearRutina(Json perfil) async {
  final motor = await Motor.abrir();
  // Con hayIA constante, el compilador deja fuera el código de Gemini en la versión pública.
  if (hayIA) {
    final clave = await Clave.leer();
    if (clave != null) return rutinaConIA(motor, perfil, gemini(clave));
  }
  return motor.rutinaPorReglas(perfil);
}

class ErrorIA implements Exception {
  const ErrorIA(this.mensaje);
  final String mensaje;
}

/// Llama a Gemini desde el móvil y devuelve el JSON que propone.
Generador gemini(String clave, {http.Client? cliente}) => (instrucciones, peticion) async {
  final enviar = cliente?.post ?? http.post;
  final http.Response r;
  try {
    r = await enviar(
      Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$_modelo:generateContent'),
      headers: {'content-type': 'application/json', 'x-goog-api-key': clave},
      body: jsonEncode({
        'systemInstruction': {
          'parts': [
            {'text': instrucciones},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': peticion},
            ],
          },
        ],
        'generationConfig': {
          'responseFormat': {
            'text': {'mimeType': 'APPLICATION_JSON', 'schema': _esquema},
          },
        },
      }),
    ).timeout(const Duration(seconds: 45));
  } on TimeoutException {
    throw const ErrorIA('La IA ha tardado demasiado.');
  } on http.ClientException {
    throw const ErrorIA('No hay conexión con la IA.');
  }
  final cuerpo = utf8.decode(r.bodyBytes, allowMalformed: true);
  if (r.statusCode == 429) throw const ErrorIA('Se ha agotado el uso gratuito de la IA por ahora.');
  if (const {401, 403}.contains(r.statusCode) || (r.statusCode == 400 && cuerpo.contains('API_KEY_INVALID'))) {
    throw const ErrorIA('La clave de Gemini no es válida.');
  }
  if (r.statusCode != 200) throw ErrorIA('La IA ha respondido con un error (${r.statusCode}).');
  final partes = (jsonDecode(cuerpo) as Json)['candidates']?[0]?['content']?['parts'] as List? ?? const [];
  return partes.where((p) => p['thought'] != true).map((p) => p['text'] ?? '').join();
};

const _esquema = {
  'type': 'object',
  'properties': {
    'resumen': {'type': 'string'},
    'sesiones': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'ejercicios': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {
                'id': {'type': 'string'},
                'series': {'type': 'integer', 'minimum': 2, 'maximum': 5},
                'motivo': {'type': 'string'},
              },
              'required': ['id', 'series', 'motivo'],
            },
          },
        },
        'required': ['ejercicios'],
      },
    },
  },
  'required': ['resumen', 'sesiones'],
};

const _instrucciones = '''
Eres un entrenador que personaliza rutinas de gimnasio en español de España.
Recibes un perfil, una rutina base ya válida y la lista de ejercicios permitidos.
Mejora la base para esta persona: elige ejercicios, orden y series.
Reglas:
- Usa solo los id de "permitidos". No repitas un ejercicio en la misma sesión.
- Mantén el número y el orden de las sesiones de la base, y los músculos de cada una.
- Entre 2 y 5 series por ejercicio y como mucho 10 ejercicios por sesión. No superes "minutos_por_sesion".
- No bajes las series semanales de ningún músculo grande por debajo de "minimo_series".
- Los ejercicios con varios músculos van primero.
- "motivo": una frase de menos de 160 caracteres, dirigida a la persona con tú, sobre por qué le conviene.
- "resumen": dos frases sencillas sobre el plan, de menos de 400 caracteres en total.
- No menciones estudios, autores, años ni consejos médicos.''';

// La IA no cita ciencia: las citas salen solo de estudios.json.
final _cita = RegExp(r'estudio|et al|metaan|investigaci|\b(19|20)\d\d\b|https?:', caseSensitive: false);

/// Mínimo por músculo: la meta del objetivo, o lo que alcance la base si es menos.
Map<String, double> _minimos(Json perfil, List<Json> base) {
  final cuenta = volumen(base), meta = objetivoSeries(perfil).toDouble();
  return {for (final m in musculosGrandes) m: (cuenta[m] ?? 0) < meta ? cuenta[m] ?? 0 : meta};
}

/// Solo salen los datos necesarios: la edad viaja como tramo y las molestias no se envían.
String _peticion(Motor motor, Json perfil, List<Json> base) => jsonEncode({
  'perfil': {
    'objetivo': perfil['objetivo'],
    'nivel': const {1: 'principiante', 2: 'intermedio', 3: 'avanzado'}[perfil['nivel']],
    'tramo_edad': (perfil['edad'] as int) >= 65 ? '65 o más' : 'menos de 65',
    'minutos_por_sesion': perfil['minutos'],
  },
  'minimo_series': _minimos(perfil, base),
  'base': [
    for (final s in base)
      {
        'nombre': s['nombre'],
        'ejercicios': [
          for (final e in ejerciciosDe(s)) {'id': e['ejercicio']['id'], 'series': e['series']},
        ],
      },
  ],
  'permitidos': [
    for (final e in motor.candidatos(perfil))
      {
        for (final campo in const ['id', 'nombre', 'patron', 'musculo', 'secundarios']) campo: e[campo],
      },
  ],
});

/// Devuelve las sesiones pautadas y los errores. Sin errores, la propuesta es válida.
(List<Json>, List<String>) _validar(Motor motor, Json perfil, List<Json> base, Json propuesta) {
  final permitidos = {for (final e in motor.candidatos(perfil)) e['id'] as String: e};
  final propuestas = (propuesta['sesiones'] as List).cast<Json>();
  final resumen = propuesta['resumen'] as String;
  if (propuestas.length != base.length) {
    return ([], ['Debe haber ${base.length} sesiones y hay ${propuestas.length}.']);
  }
  final errores = [if (resumen.length > 400) 'El resumen pasa de 400 caracteres.'];
  final textos = [resumen], sesiones = <Json>[];
  for (final (n, original) in base.indexed) {
    final pedidos = ejerciciosDe(propuestas[n]);
    final ids = [for (final e in pedidos) e['id'] as String];
    if (ids.isEmpty || ids.length > 10) {
      errores.add('Sesión ${n + 1}: debe tener de 1 a 10 ejercicios.');
      continue;
    }
    final desconocidos = ids.where((i) => !permitidos.containsKey(i));
    if (desconocidos.isNotEmpty) {
      errores.add('Sesión ${n + 1}: id no permitidos ${desconocidos.join(', ')}.');
      continue;
    }
    if (ids.toSet().length != ids.length) errores.add('Sesión ${n + 1}: hay ejercicios repetidos.');
    final pautados = <Json>[];
    var compuestos = 0;
    for (final e in pedidos) {
      final ejercicio = permitidos[e['id']]!, series = e['series'] as int, motivo = e['motivo'] as String;
      if (series < 2 || series > 5) errores.add('Sesión ${n + 1}: las series van de 2 a 5.');
      if (motivo.length > 160) errores.add('Sesión ${n + 1}: un motivo pasa de 160 caracteres.');
      textos.add(motivo);
      // Repeticiones, esfuerzo y descanso salen siempre de las reglas citadas.
      pautados.add(pautar(perfil, ejercicio, compuestos < 2, series: series, motivo: motivo));
      if (ejercicio['compuesto'] as bool) compuestos++;
    }
    final duracion = minutos(pautados), previstos = original['minutos_estimados'] as int;
    final limite = (previstos > (perfil['minutos'] as int) ? previstos : perfil['minutos'] as int) + 5;
    if (duracion > limite) errores.add('Sesión ${n + 1}: dura $duracion min y el máximo es $limite.');
    sesiones.add({'nombre': original['nombre'], 'minutos_estimados': duracion, 'ejercicios': pautados});
  }
  if (errores.isNotEmpty) return ([], errores);
  final cuenta = volumen(sesiones);
  final tope = volumen(base).values.fold(maxSeriesMusculo.toDouble(), (a, b) => a > b ? a : b);
  _minimos(perfil, base).forEach((m, minimo) {
    if ((cuenta[m] ?? 0) < minimo) errores.add('$m: ${cuenta[m] ?? 0} series y el mínimo es $minimo.');
  });
  cuenta.forEach((m, n) {
    if (n > tope) errores.add('$m: $n series y el máximo es $tope.');
  });
  if (textos.any(_cita.hasMatch)) errores.add('Los textos no pueden mencionar estudios, autores ni años.');
  return (sesiones, errores);
}

/// Pide la rutina, reintenta una vez con los errores y, si falla, usa las reglas y lo avisa.
Future<Json> rutinaConIA(Motor motor, Json perfil, Generador generar) async {
  final base = motor.base(perfil), peticion = _peticion(motor, perfil, base);
  var extra = '', fallo = 'La propuesta de la IA no pasó las comprobaciones.';
  for (var intento = 0; intento < 2; intento++) {
    List<String> errores;
    try {
      final propuesta = jsonDecode(await generar(_instrucciones, peticion + extra)) as Json;
      final List<Json> sesiones;
      (sesiones, errores) = _validar(motor, perfil, base, propuesta);
      if (errores.isEmpty) return motor.componer(perfil, sesiones, 'ia', propuesta['resumen'] as String);
    } on ErrorIA catch (e) {
      fallo = e.mensaje;
      break;
    } on FormatException {
      errores = ['La respuesta no es JSON válido.'];
    } on TypeError {
      errores = ['Falta un campo o tiene otro tipo.'];
    }
    extra = '\nTu propuesta anterior falló. Corrige: ${errores.join(' ')}';
  }
  final r = motor.rutinaPorReglas(perfil);
  return {
    ...r,
    'avisos': ['$fallo Esta rutina sale de las reglas de los estudios.', ...r['avisos'] as List<String>],
  };
}
