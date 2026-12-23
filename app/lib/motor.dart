import 'dart:convert';

import 'package:flutter/services.dart';

import 'modelos.dart';

/// Motor de reglas en el móvil: convierte un perfil en una rutina sin conexión.
///
/// Con las siete respuestas básicas da lo mismo que backend/app/motor.py, y
/// test/motor_test.dart compara los dos. Las respuestas extra (prioridad, variedad, gustos,
/// peso y recuperación) solo existen aquí y son opcionales.
/// Trabaja con el JSON de la rutina porque es lo que guarda [Rutina].
class Motor {
  Motor(this.ejercicios, this.estudios);

  final List<Json> ejercicios;
  final Map<String, Json> estudios;

  static Motor? _abierto;

  static Future<Motor> abrir() async => _abierto ??= await _leer();

  static Future<Motor> _leer() async {
    Future<List<Json>> leer(String nombre) async =>
        (jsonDecode(await rootBundle.loadString('assets/datos/$nombre.json')) as List).cast<Json>();
    return Motor(await leer('ejercicios'), {for (final e in await leer('estudios')) e['id'] as String: e});
  }

  /// Ejercicios que la persona puede hacer con su material, nivel y molestias.
  List<Json> candidatos(Json perfil, [String? patron]) {
    final material = _lista(perfil['material']), molestias = _lista(perfil['molestias']);
    final excluidos = _extra(perfil, 'excluidos');
    return [
      for (final e in ejercicios)
        if (!excluidos.contains(e['id']) &&
            (patron == null || e['patron'] == patron) &&
            _lista(e['material']).every(material.contains) &&
            (e['nivel'] as int) <= (perfil['nivel'] as int) &&
            !_lista(e['evitar']).any(molestias.contains))
          e,
    ];
  }

  Json ejercicio(String id) => ejercicios.firstWhere((e) => e['id'] == id);

  /// El que mejor encaja con los gustos y menos se repite en la semana.
  Json elegir(Json perfil, List<Json> opciones, Map<String, int> usos) => _primero(opciones, (a, b) {
    final (gustoA, usosA) = _preferencia(perfil, a, false, usos);
    final (gustoB, usosB) = _preferencia(perfil, b, false, usos);
    return usosA != usosB ? usosA - usosB : gustoA - gustoB;
  });

  /// Motivo por el que un ejercicio no está permitido con este perfil.
  String porQueNo(Json perfil, Json e) {
    final falta = _lista(e['material']).where((m) => !_lista(perfil['material']).contains(m));
    if (_extra(perfil, 'excluidos').contains(e['id'])) {
      return '${e['nombre']} está en tu lista de ejercicios que evitas.';
    }
    if (falta.isNotEmpty) {
      return '${e['nombre']} necesita ${falta.map((m) => nombresMaterial[m]!.toLowerCase()).join(' y ')}.';
    }
    if ((e['nivel'] as int) > (perfil['nivel'] as int)) return '${e['nombre']} pide más nivel del que has marcado.';
    return '${e['nombre']} suele cargar una zona que te molesta.';
  }

  List<Json> base(Json perfil) {
    final usos = <String, int>{};
    final sesiones = [
      for (final (nombre, patrones) in _plantillas[perfil['dias']]!)
        _montar(perfil, nombre, _ordenar(perfil, patrones.split(' ')), usos),
    ];
    _recortarExceso(sesiones);
    _completarVolumen(perfil, sesiones, musculosGrandes, objetivoSeries(perfil));
    final prioridad = _extra(perfil, 'prioridad');
    if (prioridad.isNotEmpty) _completarVolumen(perfil, sesiones, prioridad, metaPrioridad(perfil));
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

/// Patrones que trabajan cada músculo de forma directa.
const _patronesDe = {
  'pecho': ['pecho_ais', 'empuje_h'],
  'espalda': ['traccion_h', 'traccion_v'],
  'hombro': ['lateral', 'posterior', 'empuje_v'],
  'cuadriceps': ['cuadriceps_ais', 'rodilla'],
  'gluteo': ['cadera'],
  'isquios': ['femoral', 'cadera'],
  'biceps': ['biceps'],
  'triceps': ['triceps'],
  'gemelo': ['gemelo'],
  'core': ['core'],
};
const _compuestos = {'rodilla', 'cadera', 'empuje_h', 'empuje_v', 'traccion_h', 'traccion_v'};

/// Adelanta los músculos prioritarios tras los ejercicios grandes, para que no los corte el tiempo,
/// y con variedad añade otra vuelta de ejercicios pequeños al final.
List<String> _ordenar(Json perfil, List<String> patrones) {
  final delante = [
    for (final m in _extra(perfil, 'prioridad'))
      if (patrones.any(_patronesDe[m]!.contains)) _patronesDe[m]!.first,
  ];
  final corte = patrones.indexWhere((p) => !_compuestos.contains(p));
  final pequenos = {...patrones.where((p) => !_compuestos.contains(p))};
  return [
    ...patrones.take(corte),
    ...delante,
    ...patrones.skip(corte),
    if (perfil['variedad'] == 'variado') ...pequenos,
  ];
}

int metaPrioridad(Json perfil) => objetivoSeries(perfil) + 4;

/// Dormir menos de 6 horas o moverse mucho fuera del gimnasio deja más margen antes del fallo.
bool pocaRecuperacion(Json perfil) => perfil['sueno'] == 'menos6' || perfil['actividad'] == 'alta';

List<String> _extra(Json perfil, String campo) => perfil[campo] == null ? const [] : _lista(perfil[campo]);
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

(int, int, int, int) _pauta(Json perfil, Json e, bool principal) {
  final (repsMin, repsMax, rir, descanso) = _pautaBase(perfil, e, principal);
  return (repsMin, repsMax, pocaRecuperacion(perfil) && rir < 3 ? rir + 1 : rir, descanso);
}

/// Repeticiones, reserva y descanso. [principal] marca los dos primeros compuestos de la sesión.
(int, int, int, int) _pautaBase(Json perfil, Json e, bool principal) {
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

int _series(Json perfil, Json e) => switch (perfil['variedad']) {
  'variado' when !(e['compuesto'] as bool) => 2,
  'centrado' => 4,
  _ => perfil['objetivo'] == 'salud' ? 2 : 3,
};

Json pautar(Json perfil, Json e, bool principal, {int? series, String? motivo}) {
  final (repsMin, repsMax, rir, descanso) = _pauta(perfil, e, principal);
  return {
    'ejercicio': e,
    'series': series ?? _series(perfil, e),
    'motivo':
        motivo ??
        (principal && e['compuesto'] as bool
            ? 'Ejercicio principal del día: va al inicio, cuando estás más fresco.'
            : motivoDe(e)),
    'reps_min': repsMin,
    'reps_max': repsMax,
    'rir': rir,
    'descanso_s': descanso,
  };
}

String motivoDe(Json e) => 'Suma trabajo para ${_nombre(e['musculo'] as String)}.';

String _nombre(String musculo) => musculos[musculo]!.toLowerCase();

/// Menor es mejor; a igualdad manda el orden del catálogo.
(int, int) _preferencia(Json perfil, Json e, bool principal, Map<String, int> usos) {
  final veces = usos[e['id']] ?? 0;
  if (_extra(perfil, 'favoritos').contains(e['id'])) return (-1, veces);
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

/// Añade series al músculo de la lista con menos trabajo mientras quepan en el tiempo.
void _completarVolumen(Json perfil, List<Json> sesiones, List<String> cuales, int meta) {
  final tope = perfil['nivel'] == 3 ? 5 : 4;
  while (true) {
    final cuenta = volumen(sesiones);
    final opciones = [
      for (final s in sesiones)
        for (final e in ejerciciosDe(s))
          if (cuales.contains(e['ejercicio']['musculo']) &&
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
          'Los músculos que ayudan en un ejercicio cuentan media serie.',
      ['acsm2026', 'schoenfeld2017', 'pelland2026'],
    ),
    if (_extra(perfil, 'prioridad') case final prioridad when prioridad.isNotEmpty)
      decision(
        'Tus prioridades',
        [for (final m in prioridad) '${musculos[m]}: ${numero(cuenta[m] ?? 0)} series'].join(', '),
        'Van justo después de los ejercicios grandes y reciben más series si caben en tu tiempo. '
            'Más series semanales suelen dar más músculo, con mejoras cada vez menores.',
        ['pelland2026', 'schoenfeld2017'],
      ),
    if (perfil['variedad'] case final String variedad)
      decision(
        'Variedad',
        const {'variado': 'Más ejercicios distintos', 'centrado': 'Pocos ejercicios, más series'}[variedad] ??
            'Equilibrada',
        'Variar con un plan parece ayudar a que crezcan más zonas del músculo. '
            'Repetir ejercicios que hacen lo mismo aporta poco.',
        ['kassiano2022'],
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
    if (pocaRecuperacion(perfil))
      decision(
        'Recuperación',
        'Una repetición más de margen',
        'Duermes poco o te mueves mucho fuera del gimnasio, así que las series acaban más lejos del fallo. '
            'Es un criterio prudente de la app, sin un estudio detrás.',
        [],
      ),
    if (perfil['peso'] case final num peso when objetivo != 'salud')
      decision(
        'Proteína',
        'Unos ${(peso * 1.6 / 5).round() * 5} g al día',
        'Son 1,6 g por kilo de peso. Tomar más no dio más músculo en los estudios. '
            'Si tienes sobrepeso alto, esta cuenta sale demasiado alta: consulta a un dietista.',
        ['morton2018'],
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
    if (cortas(perfil, sesiones) case final c when c.isNotEmpty)
      'Tus prioridades se quedan cortas de series: $c. Añade días o minutos, o pide más series en el chat.',
    if (_lista(perfil['molestias']).isNotEmpty)
      'Se han quitado ejercicios que suelen cargar tus zonas con molestias. '
          'Es un filtro general: si hay dolor, consulta a un fisioterapeuta.',
  ];
}

/// Prioridades que no llegan a la meta normal de series.
String cortas(Json perfil, List<Json> sesiones) {
  final cuenta = volumen(sesiones);
  return _extra(perfil, 'prioridad').where((m) => (cuenta[m] ?? 0) < objetivoSeries(perfil)).map(_nombre).join(', ');
}
