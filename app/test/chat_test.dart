import 'dart:convert';

import 'package:fibra/ajustes.dart';
import 'package:fibra/entrenador.dart';
import 'package:fibra/ia.dart';
import 'package:fibra/modelos.dart';
import 'package:fibra/motor.dart';
import 'package:flutter_test/flutter_test.dart';

const gimnasio = ['barra', 'mancuernas', 'banco', 'poleas', 'maquinas', 'barra_dominadas', 'bandas'];

Json perfil([Json extra = const {}]) => {
  'objetivo': 'hipertrofia',
  'nivel': 2,
  'dias': 4,
  'minutos': 60,
  'edad': 25,
  'material': gimnasio,
  'molestias': <String>[],
  ...extra,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Motor motor;
  setUpAll(() async => motor = await Motor.abrir());

  Json rutina([Json extra = const {}]) => jsonDecode(jsonEncode(motor.rutinaPorReglas(perfil(extra)))) as Json;
  Iterable<Json> todos(Json r) => sesionesDe(r).expand(ejerciciosDe);
  int directos(Json r, String m) => todos(r).where((e) => e['ejercicio']['musculo'] == m).length;

  group('cuestionario ampliado', () {
    test('la prioridad da más series', () {
      for (final m in musculos.keys) {
        final sin = volumen(sesionesDe(rutina()))[m] ?? 0;
        final con =
            volumen(
              sesionesDe(
                rutina({
                  'prioridad': [m],
                }),
              ),
            )[m] ??
            0;
        expect(con, greaterThanOrEqualTo(sin), reason: m);
      }
      expect(
        directos(
          rutina({
            'prioridad': ['biceps'],
            'minutos': 75,
          }),
          'biceps',
        ),
        greaterThan(directos(rutina({'minutos': 75}), 'biceps')),
      );
    });

    test('la variedad cambia el número de ejercicios', () {
      final variado = todos(rutina({'variedad': 'variado'})).length;
      final centrado = todos(rutina({'variedad': 'centrado'})).length;
      expect(variado, greaterThan(centrado));
    });

    test('excluidos no salen y favoritos sí', () {
      final r = rutina({
        'excluidos': ['0042'],
        'favoritos': ['0080'],
      });
      final ids = todos(r).map((e) => e['ejercicio']['id']);
      expect(ids, isNot(contains('0042')));
      expect(ids, contains('0080'));
    });

    test('dormir poco deja más margen y el peso da la proteína', () {
      final r = rutina({'sueno': 'menos6', 'peso': 80});
      expect(todos(r).first['rir'], (todos(rutina()).first['rir'] as int) + 1);
      expect(jsonEncode(r['decisiones']), contains('Unos 130 g al día'));
    });

    test('ninguna combinación rompe la rutina', () {
      for (final objetivo in ['hipertrofia', 'fuerza', 'perder_grasa', 'salud']) {
        for (final dias in [2, 3, 4, 5, 6]) {
          for (final minutos in [30, 60, 90]) {
            for (final material in [
              gimnasio,
              <String>[],
              ['mancuernas'],
            ]) {
              for (final variedad in ['equilibrado', 'variado', 'centrado']) {
                final p = {
                  'objetivo': objetivo, 'dias': dias, 'minutos': minutos, 'material': material, 'variedad': variedad, //
                  'prioridad': ['biceps', 'gluteo', 'pecho'], 'actividad': 'alta',
                };
                final r = Rutina(rutina(p));
                expect(r.sesiones, hasLength(dias));
                for (final s in r.sesiones) {
                  expect(s.ejercicios, isNotEmpty);
                  expect(s.ejercicios.map((e) => e.ejercicio.id).toSet(), hasLength(s.ejercicios.length));
                  expect(s.minutos <= minutos || s.ejercicios.length <= 3, isTrue, reason: '$p');
                }
              }
            }
          }
        }
      }
    });

    test('la marca da el peso del primer día solo en su ejercicio', () {
      final p = perfil({
        'marcas': {
          '0042': {'peso': 80, 'reps': 5},
        },
      });
      final press = Pautado(pautar(p, motor.ejercicio('0042'), true));
      expect(pesoInicial(press, p), 75);
      expect(pesoInicial(Pautado(pautar(p, motor.ejercicio('0080'), true)), p), isNull);
    });
  });

  group('chat sin conexión', () {
    Respuesta decir(String t, [Json extra = const {}]) => responder(motor, perfil(extra), rutina(extra), t);

    test('explica el bíceps con los datos de la rutina', () {
      for (final t in [
        'xq solo un ejercicio de bicep',
        '¿Por qué hay un solo ejercicio de bíceps?',
        'porque solo hay uno de biceps',
      ]) {
        final r = decir(t);
        expect(r.texto, contains('Ejercicios directos de bíceps'), reason: t);
        expect(r.texto, contains('series por semana'));
        expect(r.cambios, isEmpty);
        expect(r.sugerencias, contains('Añade un ejercicio de bíceps'));
      }
    });

    final frases = <String, Object>{
      'Añade un ejercicio de bíceps': {'tipo': 'anadir', 'musculo': 'biceps'},
      'mete dominadas': {'tipo': 'anadir', 'id': '0087'},
      'quita el press de banca': {'tipo': 'quitar', 'id': '0042'},
      'odio el press de banca con barra': {'tipo': 'excluir', 'id': '0042'},
      'Cambia el press de banca por press inclinado con mancuernas': {'tipo': 'cambiar', 'id': '0042', 'por': '0080'},
      'solo tengo 45 minutos': {'tipo': 'minutos', 'valor': 45},
      'quiero entrenar tres días': {'tipo': 'dias', 'valor': 3},
      'me duele la rodilla': {'tipo': 'molestia', 'zona': 'rodilla'},
      'me molesta la espalda baja': {'tipo': 'molestia', 'zona': 'lumbar'},
    };
    for (final MapEntry(key: t, value: c) in frases.entries) {
      test('entiende "$t"', () => expect(decir(t).cambios, [c]));
    }

    test('más series sube una y se puede aplicar', () {
      final r = decir('más series de espalda');
      expect(r.cambios.single['tipo'], 'series');
      final antes = rutina();
      final (_, despues) = ajustar(motor, perfil(), antes, r.cambios);
      expect(volumen(sesionesDe(despues))['espalda'], volumen(sesionesDe(antes))['espalda']! + 1);
    });

    test('un dolor en el pecho manda parar y no propone cambios', () {
      final r = decir('me duele el pecho al entrenar');
      expect(r.texto, contains('112'));
      expect(r.cambios, isEmpty);
    });

    test('contesta temas y admite lo que no entiende', () {
      expect(decir('por qué descanso tanto').estudios, contains('singer2024'));
      expect(decir('qué hago con la proteína', {'peso': 70}).texto, contains('110 g'));
      expect(decir('háblame de fútbol').texto, contains('no lo entiendo'));
    });

    test('todas las sugerencias se entienden', () {
      final frases = [
        ...inicio.sugerencias,
        ...decir('háblame de fútbol').sugerencias,
        ...decir('me duele').sugerencias,
        ...decir('bíceps').sugerencias,
      ];
      for (final e in todos(rutina())) {
        frases.addAll(decir(e['ejercicio']['nombre'] as String).sugerencias);
      }
      for (final f in frases) {
        final r = decir(f);
        expect(r.texto, isNot(contains('no lo entiendo')), reason: f);
        if (r.cambios.isNotEmpty) {
          try {
            ajustar(motor, perfil(), rutina(), r.cambios);
          } on ErrorAjuste catch (e) {
            expect(e.mensaje, isNotEmpty);
          }
        }
      }
    });
  });

  group('ajustes', () {
    test('añadir recalcula series, minutos y no toca el original', () {
      final antes = rutina(), copia = jsonEncode(antes);
      final (_, despues) = ajustar(motor, perfil(), antes, [
        {'tipo': 'anadir', 'musculo': 'biceps'},
      ]);
      expect(jsonEncode(antes), copia);
      expect(directos(despues, 'biceps'), directos(antes, 'biceps') + 1);
      expect(Rutina(despues).series['biceps'], Rutina(antes).series['biceps']! + 3);
      expect(diferencias(antes, despues).last, contains('Bíceps de'));
    });

    test('una molestia sustituye todo lo que carga la zona', () {
      final (p, r) = ajustar(motor, perfil(), rutina(), [
        {'tipo': 'molestia', 'zona': 'rodilla'},
      ]);
      expect(p['molestias'], ['rodilla']);
      expect(todos(r).where((e) => (e['ejercicio']['evitar'] as List).contains('rodilla')), isEmpty);
    });

    for (final (nombre, c, aviso) in [
      ('material que falta', {'tipo': 'anadir', 'id': '0042'}, 'necesita'),
      ('ejercicio ausente', {'tipo': 'quitar', 'id': '0286'}, 'no está en tu rutina'),
      ('días imposibles', {'tipo': 'dias', 'valor': 7}, 'de 2 a 6'),
    ]) {
      test('explica el fallo: $nombre', () {
        final p = {
          'material': ['mancuernas'],
        };
        expect(
          () => ajustar(motor, perfil(p), rutina(p), [c]),
          throwsA(isA<ErrorAjuste>().having((e) => e.mensaje, 'mensaje', contains(aviso))),
        );
      });
    }
  });

  group('chat con IA', () {
    Future<(Respuesta, List<String>)> hablar(List<Object> respuestas, String texto) async {
      final cola = [...respuestas], peticiones = <String>[];
      final r = await chatConIA(motor, perfil({'edad': 43, 'peso': 81.5}), rutina(), const [], texto, (_, p) async {
        peticiones.add(p);
        final x = cola.removeAt(0);
        if (x is Exception) throw x;
        return x is String ? x : jsonEncode(x);
      });
      return (r, peticiones);
    }

    test('acepta cambios válidos y corrige los que no', () async {
      final (r, peticiones) = await hablar([
        {
          'respuesta': 'Vale.',
          'cambios': [
            {'tipo': 'anadir', 'id': '9999'},
          ],
        },
        {
          'respuesta': 'Añado un curl.',
          'cambios': [
            {'tipo': 'anadir', 'musculo': 'biceps'},
          ],
        },
      ], 'más bíceps');
      expect(peticiones, hasLength(2));
      expect(r.texto, 'Añado un curl.');
    });

    test('no recibe la edad ni el peso', () async {
      final (_, p) = await hablar([
        {'respuesta': 'Hola.', 'cambios': <Json>[]},
      ], 'hola');
      final enviado = jsonDecode(p.single)['perfil'] as Json;
      expect(enviado.keys, isNot(anyOf(contains('edad'), contains('peso'), contains('molestias'))));
    });

    test('si falla contestan las reglas y lo dice', () async {
      for (final malo in <Object>[
        const ErrorIA('No hay conexión con la IA.'),
        'x',
        {'respuesta': 'Según X et al.', 'cambios': <Json>[]},
        {'respuesta': 'a'},
      ]) {
        final (r, _) = await hablar([malo, malo], 'por qué ese descanso');
        expect(r.texto, contains('Contestan las reglas'));
      }
    });

    test('un aviso de salud no llega a la IA', () async {
      final (r, p) = await hablar([], 'me mareo y tengo dolor en el pecho');
      expect(p, isEmpty);
      expect(r.texto, contains('112'));
    });
  });
}
