import 'dart:convert';

import 'package:flutter/services.dart';

import 'modelos.dart';

/// Motor de reglas en el móvil: convierte un perfil en una rutina sin conexión.
///
/// Es la misma lógica que backend/app/motor.py. test/motor_test.dart compara los dos.
/// Trabaja con el JSON de la rutina porque es lo que guarda [Rutina].
class Motor {
  Motor(this.ejercicios, this.estudios);

  final List<Json> ejercicios;
  final Map<String, Json> estudios;

  static Future<Motor> abrir() async {
    Future<List<Json>> leer(String nombre) async =>
        (jsonDecode(await rootBundle.loadString('assets/datos/$nombre.json')) as List).cast<Json>();
    return Motor(await leer('ejercicios'), {for (final e in await leer('estudios')) e['id'] as String: e});
  }

  /// Ejercicios que la persona puede hacer con su material, nivel y molestias.
  List<Json> candidatos(Json perfil, [String? patron]) {
    final material = _lista(perfil['material']), molestias = _lista(perfil['molestias']);
    return [
      for (final e in ejercicios)
        if ((patron == null || e['patron'] == patron) &&
            _lista(e['material']).every(material.contains) &&
            (e['nivel'] as int) <= (perfil['nivel'] as int) &&
            !_lista(e['evitar']).any(molestias.contains))
          e,
    ];
  }

  List<Json> base(Json perfil) {
    final usos = <String, int>{};
    final sesiones = [
      for (final (nombre, patrones) in _plantillas[perfil['dias']]!) _montar(perfil, nombre, patrones.split(' '), usos),
    ];
    _recortarExceso(sesiones);
    _completarVolumen(perfil, sesiones);
    return sesiones;
  }

  Json rutinaPorReglas(Json perfil) => componer(
    perfil,
    base(perfil),
    'reglas',
    '${perfil['dias']} sesiones por semana de hasta ${perfil['minutos']} minutos. '
        'Cuando completes todas las series en el tope de repeticiones, sube un poco el peso.',
  );

  Json componer(Json perfil, List<Json> sesiones, String origen, String resumen) {
    final decididas = decisiones(perfil, sesiones);
    final citados = {for (final d in decididas) ..._lista(d['estudios'])};
    return {
      'origen': origen,
      'objetivo': perfil['objetivo'],
      'resumen': resumen,
      'sesiones': sesiones,
      'series_semanales': volumen(sesiones),
      'decisiones': decididas,
      'avisos': _avisos(perfil, sesiones),
      'estudios': [for (final id in citados) estudios[id]!],
    };
  }

  Json _montar(Json perfil, String nombre, List<String> patrones, Map<String, int> usos) {
    final elegidos = <Json>[];

    void anadir(List<Json> opciones) {
      final libres = opciones.where((e) => !elegidos.any((x) => x['ejercicio']['id'] == e['id'])).toList();
      if (libres.isEmpty) return;
      final principal = elegidos.where((x) => x['ejercicio']['compuesto'] as bool).length < 2;
      final e = _primero(libres, (a, b) {
        final (gustoA, usosA) = _preferencia(perfil, a, principal, usos);
        final (gustoB, usosB) = _preferencia(perfil, b, principal, usos);
        return gustoA != gustoB ? gustoA - gustoB : usosA - usosB;
      });
      final nuevo = pautar(perfil, e, principal);
      if (elegidos.length >= _minEjercicios && minutos([...elegidos, nuevo]) > (perfil['minutos'] as int)) return;
      elegidos.add(nuevo);
      usos.update(e['id'] as String, (n) => n + 1, ifAbsent: () => 1);
    }

    for (final p in patrones) {
      anadir(candidatos(perfil, p));
    }
    while (elegidos.length < _minEjercicios) {
      final antes = elegidos.length;
      anadir(candidatos(perfil));
      if (elegidos.length == antes) break;
    }
    return {'nombre': nombre, 'minutos_estimados': minutos(elegidos), 'ejercicios': elegidos};
  }
}

const maxSeriesMusculo = 20;
const _minEjercicios = 3;
const musculosGrandes = ['pecho', 'espalda', 'hombro', 'cuadriceps', 'gluteo', 'isquios'];

const _completoA = 'rodilla empuje_h traccion_h cadera lateral biceps triceps core gemelo';
const _completoB = 'cadera empuje_v traccion_v rodilla empuje_h femoral core biceps triceps';
const _completoC = 'rodilla traccion_h empuje_h femoral posterior triceps biceps gemelo core';
const _torsoA = 'empuje_h traccion_h empuje_v traccion_v lateral biceps triceps pecho_ais';
const _torsoB = 'traccion_v empuje_h traccion_h lateral pecho_ais posterior triceps biceps';
const _piernaA = 'rodilla cadera cuadriceps_ais femoral gemelo core rodilla';
const _piernaB = 'cadera rodilla femoral rodilla cadera gemelo core';
const _empuje = 'empuje_h empuje_v empuje_h lateral triceps pecho_ais triceps';
const _traccion = 'traccion_v traccion_h posterior traccion_h biceps traccion_v biceps';

const _plantillas = {
  2: [('Cuerpo completo A', _completoA), ('Cuerpo completo B', _completoB)],
  3: [('Cuerpo completo A', _completoA), ('Cuerpo completo B', _completoB), ('Cuerpo completo C', _completoC)],
  4: [('Torso A', _torsoA), ('Pierna A', _piernaA), ('Torso B', _torsoB), ('Pierna B', _piernaB)],
  5: [('Torso', _torsoA), ('Pierna A', _piernaA), ('Empuje', _empuje), ('Tracción', _traccion), ('Pierna B', _piernaB)],
  6: [
    ('Empuje A', _empuje),
    ('Tracción A', _traccion),
    ('Pierna A', _piernaA),
    ('Empuje B', _empuje),
    ('Tracción B', _traccion),
    ('Pierna B', _piernaB),
  ],
};

List<String> _lista(dynamic v) => (v as List).cast<String>();
List<Json> ejerciciosDe(Json sesion) => (sesion['ejercicios'] as List).cast<Json>();

/// El menor según [comparar]; a igualdad, el que va antes.
T _primero<T>(List<T> l, int Function(T, T) comparar) => l.reduce((a, b) => comparar(b, a) < 0 ? b : a);

int objetivoSeries(Json perfil) => const {'hipertrofia', 'perder_grasa'}.contains(perfil['objetivo']) ? 10 : 6;

/// 5 min de calentamiento, 1 de cambio por ejercicio y 40 s por serie más su descanso.
int minutos(List<Json> ejercicios) {
  final segundos = ejercicios.fold(300, (t, e) => t + 60 + (e['series'] as int) * (40 + (e['descanso_s'] as int)));
  // El medio minuto justo va al par, como round() en Python.
  final m = segundos ~/ 60, resto = segundos % 60;
  return resto > 30 || (resto == 30 && m.isOdd) ? m + 1 : m;
}

/// Series semanales: 1 por músculo principal y 0,5 por secundario, de más a menos.
Map<String, double> volumen(List<Json> sesiones) {
  final cuenta = <String, double>{};
  void sumar(String m, double n) => cuenta.update(m, (v) => v + n, ifAbsent: () => n);
  for (final e in sesiones.expand(ejerciciosDe)) {
    final series = (e['series'] as int).toDouble();
    sumar(e['ejercicio']['musculo'] as String, series);
    for (final m in _lista(e['ejercicio']['secundarios'])) {
      sumar(m, series / 2);
    }
  }
  // List.sort no conserva el orden de los empates: se añade la posición.
  final orden = cuenta.keys.indexed.toList()
    ..sort((a, b) {
      final porSeries = cuenta[b.$2]!.compareTo(cuenta[a.$2]!);
      return porSeries != 0 ? porSeries : a.$1 - b.$1;
    });
  return {for (final (_, m) in orden) m: cuenta[m]!};
}

/// Repeticiones, reserva y descanso. [principal] marca los dos primeros compuestos de la sesión.
(int, int, int, int) _pauta(Json perfil, Json e, bool principal) {
  final nivel = perfil['nivel'] as int;
  final prudente = nivel == 1 || (perfil['edad'] as int) >= 65;
  final compuesto = e['compuesto'] as bool;
  if (e['por_tiempo'] as bool) return (20, 40, 2, 60);
  if (perfil['objetivo'] == 'fuerza' && principal && compuesto && e['con_carga'] as bool) {
    final (bajo, alto) = const {1: (5, 8), 2: (4, 6), 3: (3, 5)}[nivel]!;
    return (bajo, alto, prudente ? 3 : 2, nivel == 1 ? 120 : 180);
  }
  if (perfil['objetivo'] == 'hipertrofia') {
    final rir = prudente ? 2 : 1;
    return compuesto ? (6, 12, rir, 120) : (10, 15, rir, 90);
  }
  final rir = prudente ? 3 : 2;
  return compuesto ? (8, 12, rir, 90) : (10, 15, rir, 60);
}

Json pautar(Json perfil, Json e, bool principal, {int? series, String? motivo}) {
  final (repsMin, repsMax, rir, descanso) = _pauta(perfil, e, principal);
  return {
    'ejercicio': e,
    'series': series ?? (perfil['objetivo'] == 'salud' ? 2 : 3),
    'motivo':
        motivo ??
        (principal && e['compuesto'] as bool
            ? 'Ejercicio principal del día: va al inicio, cuando estás más fresco.'
            : 'Suma trabajo para ${_nombre(e['musculo'] as String)}.'),
    'reps_min': repsMin,
    'reps_max': repsMax,
    'rir': rir,
    'descanso_s': descanso,
  };
}

String _nombre(String musculo) => musculos[musculo]!.toLowerCase();

/// Menor es mejor; a igualdad manda el orden del catálogo.
(int, int) _preferencia(Json perfil, Json e, bool principal, Map<String, int> usos) {
  final veces = usos[e['id']] ?? 0;
  final barra = _lista(e['material']).contains('barra'), carga = e['con_carga'] as bool;
  // Fuerza: se repiten los levantamientos con barra para practicarlos cada semana.
  if (perfil['objetivo'] == 'fuerza' && principal && e['compuesto'] as bool) return (barra && carga ? 0 : 1, veces);
  if (e['patron'] == 'core') return (0, veces);
  if (!carga) return (2, veces);
  // Criterio prudente: en salud y a partir de 65 años, máquinas, poleas o mancuernas antes que barra.
  final prudente = perfil['objetivo'] == 'salud' || (perfil['edad'] as int) >= 65;
  return (prudente && barra ? 1 : 0, veces);
}

/// Quita los últimos ejercicios de un músculo que pasa del tope semanal.
void _recortarExceso(List<Json> sesiones) {
  while (true) {
    final cuenta = volumen(sesiones);
    final opciones = [
      for (final s in sesiones)
        for (final (n, e) in ejerciciosDe(s).indexed)
          if (cuenta[e['ejercicio']['musculo']]! > maxSeriesMusculo && ejerciciosDe(s).length > _minEjercicios)
            (cuenta[e['ejercicio']['musculo']]!, ejerciciosDe(s).length, n, s),
    ];
    if (opciones.isEmpty) return;
    final (_, _, posicion, sesion) = _primero(opciones, (a, b) {
      if (a.$1 != b.$1) return b.$1.compareTo(a.$1);
      return a.$2 != b.$2 ? b.$2 - a.$2 : b.$3 - a.$3;
    });
    (sesion['ejercicios'] as List).removeAt(posicion);
    sesion['minutos_estimados'] = minutos(ejerciciosDe(sesion));
  }
}

/// Añade series al músculo grande con menos trabajo mientras quepan en el tiempo.
void _completarVolumen(Json perfil, List<Json> sesiones) {
  final meta = objetivoSeries(perfil), tope = perfil['nivel'] == 3 ? 5 : 4;
  while (true) {
    final cuenta = volumen(sesiones);
    final opciones = [
      for (final s in sesiones)
        for (final e in ejerciciosDe(s))
          if (musculosGrandes.contains(e['ejercicio']['musculo']) &&
              cuenta[e['ejercicio']['musculo']]! < meta &&
              (e['series'] as int) < tope &&
              (s['minutos_estimados'] as int) + (40 + (e['descanso_s'] as int)) / 60 <= (perfil['minutos'] as int))
            (cuenta[e['ejercicio']['musculo']]!, s, e),
    ];
    if (opciones.isEmpty) return;
    final (_, sesion, e) = _primero(
      opciones,
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : (a.$3['series'] as int) - (b.$3['series'] as int),
    );
    e['series'] = (e['series'] as int) + 1;
    sesion['minutos_estimados'] = minutos(ejerciciosDe(sesion));
  }
}

String _rango(Iterable<num> valores) {
  final orden = [for (final v in valores) v.toDouble()]..sort();
  final bajo = orden.first, alto = orden.last;
  return bajo == alto ? numero(bajo) : '${numero(bajo)} a ${numero(alto)}';
}

bool _esCargaAlta(Json perfil, Json e) => perfil['objetivo'] == 'fuerza' && (e['reps_max'] as int) <= 8;

Iterable<int> _reps(List<Json> l) => l.expand((e) => [e['reps_min'] as int, e['reps_max'] as int]);
Iterable<int> _de(List<Json> l, String campo) => l.map((e) => e[campo] as int);

List<Json> decisiones(Json perfil, List<Json> sesiones) {
  final cuenta = volumen(sesiones), objetivo = perfil['objetivo'];
  final grandes = [for (final m in musculosGrandes) ?cuenta[m]];
  final todas = sesiones.expand(ejerciciosDe).where((e) => !(e['ejercicio']['por_tiempo'] as bool)).toList();
  final pesados = todas.where((e) => _esCargaAlta(perfil, e)).toList();
  Json decision(String titulo, String valor, String explicacion, List<String> estudios) => {
    'titulo': titulo,
    'valor': valor,
    'explicacion': explicacion,
    'estudios': estudios,
  };
  return [
    decision(
      'Volumen semanal',
      '${_rango(grandes.isEmpty ? [0] : grandes)} series por músculo grande',
      'Más series semanales suelen dar más músculo. La referencia para crecer es llegar a 10. '
          'Los músculos que ayudan en un ejercicio cuentan media serie, que es un criterio de la app.',
      ['acsm2026', 'schoenfeld2017'],
    ),
    decision(
      'Días de entreno',
      '${perfil['dias']} por semana',
      'Se recomiendan al menos 2 sesiones semanales. Con el mismo volumen, '
          'repartirlo en más días apenas cambia el crecimiento, así que manda tu agenda.',
      ['acsm2026', 'schoenfeld2019'],
    ),
    if (pesados.isNotEmpty) ...[
      decision(
        'Peso en los ejercicios principales',
        '${_rango(_reps(pesados))} repeticiones con peso alto',
        'Las cargas de al menos el 80 % de tu máximo dan más fuerza, y conviene hacerlas al inicio.',
        ['acsm2026', 'currier2023'],
      ),
      decision(
        'Descanso',
        '${_rango(_de(pesados, 'descanso_s'))} s en los principales',
        'Quien ya entrena parece necesitar más de 2 minutos. A quien empieza le bastan de 1 a 2.',
        ['grgic2018'],
      ),
    ] else ...[
      decision(
        'Repeticiones',
        _rango(_reps(todas)),
        'El músculo crece con un rango amplio de repeticiones. Este rango resulta cómodo y seguro.',
        ['schoenfeld2021', 'currier2023'],
      ),
      decision(
        'Descanso',
        '${_rango(_de(todas, 'descanso_s'))} s',
        'Descansar más de 60 s da una pequeña ventaja. A partir de 90 s no se aprecia más mejora; '
            'los ejercicios grandes llevan algo más por comodidad.',
        ['singer2024'],
      ),
    ],
    decision(
      'Esfuerzo',
      'Para con ${_rango(_de(todas, 'rir'))} en reserva',
      'En reserva son las repeticiones que aún podrías hacer. Acercarte al fallo ayuda a ganar músculo, '
          'pero no hace falta llegar a él.',
      ['robinson2024', 'refalo2023'],
    ),
    if (objetivo == 'perder_grasa' || objetivo == 'salud')
      decision(
        'Cardio',
        '150 a 300 min semanales a ritmo moderado',
        'Es la recomendación general para adultos. Caminar rápido cuenta. '
            'Puedes repartirlo en los días que quieras.',
        ['oms2020'],
      ),
    if (objetivo == 'hipertrofia')
      decision(
        'Si haces cardio',
        'Mejor bici que correr',
        'El cardio puede frenar un poco el crecimiento. La evidencia preliminar ve menos efecto en bici.',
        ['lundberg2022'],
      ),
    if (objetivo == 'perder_grasa')
      decision(
        'Conservar músculo',
        'Déficit de hasta unas 500 kcal al día',
        'Con déficits mayores se pierde la ganancia de masa magra. '
            'Consulta a un dietista para una pauta personal.',
        ['murphy2022'],
      ),
    if ((perfil['edad'] as int) >= 65)
      decision(
        'Edad',
        'Más margen antes del fallo',
        'La fuerza ayuda a conservar músculo y función. El margen extra es un criterio prudente de la app.',
        ['fragala2019'],
      ),
  ];
}

List<String> _avisos(Json perfil, List<Json> sesiones) {
  final cuenta = volumen(sesiones), meta = objetivoSeries(perfil);
  String nombres(bool Function(double) filtro) =>
      musculosGrandes.where((m) => filtro(cuenta[m] ?? 0)).map(_nombre).join(', ');
  final faltan = nombres((n) => n == 0), bajos = nombres((n) => n > 0 && n < meta);
  return [
    if (faltan.isNotEmpty) 'Con tu material y molestias no hay ejercicios en el catálogo para: $faltan.',
    if (bajos.isNotEmpty && perfil['objetivo'] == 'hipertrofia')
      'No llegan a $meta series semanales: $bajos. Añade días o minutos para subirlas.',
    if (perfil['objetivo'] == 'fuerza' && !sesiones.expand(ejerciciosDe).any((e) => _esCargaAlta(perfil, e)))
      'Para ganar fuerza máxima hace falta peso alto. Con tu material la rutina mejora tu base general.',
    if (_lista(perfil['molestias']).isNotEmpty)
      'Se han quitado ejercicios que suelen cargar tus zonas con molestias. '
          'Es un filtro general: si hay dolor, consulta a un fisioterapeuta.',
  ];
}
