import 'dart:convert';

import 'package:fibra/ia.dart';
import 'package:fibra/modelos.dart';
import 'package:fibra/motor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Json perfil({List<String> molestias = const [], int edad = 25}) => {
  'objetivo': 'hipertrofia',
  'nivel': 2,
  'dias': 4,
  'minutos': 60,
  'edad': edad,
  'material': ['barra', 'mancuernas', 'banco', 'poleas', 'maquinas', 'barra_dominadas', 'bandas'],
  'molestias': molestias,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Motor motor;
  setUpAll(() async => motor = await Motor.abrir());

  Json propuesta(Json p) => {
    'resumen': 'Plan de cuatro días. Sube el peso poco a poco.',
    'sesiones': [
      for (final s in motor.base(p))
        {
          'ejercicios': [
            for (final e in ejerciciosDe(s))
              {'id': e['ejercicio']['id'], 'series': e['series'], 'motivo': 'Te da una base firme.'},
          ],
        },
    ],
  };

  /// Gemini simulado: devuelve cada respuesta en orden y guarda las peticiones.
  (Generador, List<String>) falso(List<Object> respuestas) {
    final cola = [...respuestas], peticiones = <String>[];
    return (
      (_, peticion) async {
        peticiones.add(peticion);
        final r = cola.removeAt(0);
        if (r is Exception) throw r;
        return r is String ? r : jsonEncode(r);
      },
      peticiones,
    );
  }

  Json primero(Json d) => ((d['sesiones'] as List).first['ejercicios'] as List).first as Json;

  test('acepta una propuesta válida', () async {
    final p = perfil();
    final r = Rutina(await rutinaConIA(motor, p, falso([propuesta(p)]).$1));
    expect(r.deIA, isTrue);
    expect(r.sesiones.first.ejercicios.first.motivo, 'Te da una base firme.');
  });

  test('corrige en el segundo intento', () async {
    final p = perfil(), mala = propuesta(perfil());
    primero(mala)['id'] = '9999';
    final (g, peticiones) = falso([mala, propuesta(p)]);
    expect((await rutinaConIA(motor, p, g))['origen'], 'ia');
    expect(peticiones[1], contains('9999'));
  });

  final roturas = <String, void Function(Json)>{
    'pocas series': (d) {
      for (final s in d['sesiones'] as List) {
        for (final e in s['ejercicios'] as List) {
          e['series'] = 2;
        }
      }
    },
    'series fuera de rango': (d) => primero(d)['series'] = 9,
    'repetidos': (d) => (d['sesiones'][0]['ejercicios'] as List)[1] = primero(d),
    'citas inventadas': (d) => primero(d)['motivo'] = 'Según García et al. 2019, es el mejor.',
    'sesiones de menos': (d) => (d['sesiones'] as List).removeLast(),
    'campos ausentes': (d) => primero(d).remove('motivo'),
  };
  for (final MapEntry(key: nombre, value: romper) in roturas.entries) {
    test('rechaza $nombre y usa las reglas con aviso', () async {
      final p = perfil(), mala = propuesta(perfil());
      romper(mala);
      final r = Rutina(await rutinaConIA(motor, p, falso([mala, mala]).$1));
      expect(r.deIA, isFalse);
      expect(r.avisos.first, contains('no pasó las comprobaciones'));
    });
  }

  test('rechaza un ejercicio que carga una zona con molestias', () async {
    final p = perfil(molestias: ['rodilla']), mala = propuesta(perfil(molestias: ['rodilla']));
    primero(mala)['id'] = '0122';
    expect((await rutinaConIA(motor, p, falso([mala, mala]).$1))['origen'], 'reglas');
  });

  test('la IA no recibe la edad exacta ni las molestias', () async {
    final p = perfil(edad: 43, molestias: ['rodilla']);
    final (g, peticiones) = falso([propuesta(p)]);
    await rutinaConIA(motor, p, g);
    expect((jsonDecode(peticiones.first)['perfil'] as Json).values, isNot(contains(43)));
    expect(peticiones.first, isNot(contains('molestias')));
  });

  test('la llamada a Gemini lleva la clave en la cabecera y lee la respuesta', () async {
    final p = perfil();
    late http.Request enviada;
    final cliente = MockClient((r) async {
      enviada = r;
      final cuerpo = {
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': jsonEncode(propuesta(p))},
              ],
            },
          },
        ],
      };
      return http.Response.bytes(utf8.encode(jsonEncode(cuerpo)), 200);
    });
    expect((await rutinaConIA(motor, p, gemini('k', cliente: cliente)))['origen'], 'ia');
    expect(enviada.headers['x-goog-api-key'], 'k');
    expect(enviada.url.toString(), isNot(contains('key=')));
  });

  for (final (codigo, cuerpo, aviso) in [
    (400, 'API_KEY_INVALID', 'no es válida'),
    (429, '', 'agotado'),
    (500, '', 'error (500)'),
  ]) {
    test('un $codigo de Gemini da la rutina por reglas y lo explica', () async {
      final cliente = MockClient((_) async => http.Response(cuerpo, codigo));
      final r = Rutina(await rutinaConIA(motor, perfil(), gemini('k', cliente: cliente)));
      expect(r.deIA, isFalse);
      expect(r.avisos.first, contains(aviso));
    });
  }
}
