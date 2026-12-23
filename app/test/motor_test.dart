import 'dart:convert';
import 'dart:io';

import 'package:fibra/modelos.dart';
import 'package:fibra/motor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Otra ruta permite comparar el conjunto completo de perfiles.
final String _muestras = Platform.environment['FIBRA_MUESTRAS'] ?? 'test/datos/muestras.jsonl';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('los datos de la app son los mismos que los del backend', () {
    for (final f in ['ejercicios', 'estudios']) {
      expect(
        jsonDecode(File('assets/datos/$f.json').readAsStringSync()),
        jsonDecode(File('../backend/app/datos/$f.json').readAsStringSync()),
      );
    }
  });

  test('el motor da la misma rutina que el backend', () async {
    final motor = await Motor.abrir();
    final lineas = File(_muestras).readAsLinesSync();
    for (final l in lineas) {
      final caso = jsonDecode(l) as Json;
      final r = motor.rutinaPorReglas(caso['perfil'] as Json);
      for (final e in (r['sesiones'] as List<Json>).expand(ejerciciosDe)) {
        e['ejercicio'] = e['ejercicio']['id'];
      }
      r['estudios'] = [for (final e in r['estudios'] as List) e['id']];
      expect(r, caso['rutina'], reason: '${caso['perfil']}');
      expect((r['series_semanales'] as Map).keys.toList(), (caso['rutina']['series_semanales'] as Map).keys.toList());
    }
    printOnFailure('${lineas.length} rutinas');
    expect(lineas, isNotEmpty);
  });
}
