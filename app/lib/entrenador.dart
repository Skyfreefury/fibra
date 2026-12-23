import 'ajustes.dart';
import 'modelos.dart';
import 'motor.dart';

/// Lo que contesta el chat. Los [cambios] no se aplican hasta que la persona acepta.
class Respuesta {
  const Respuesta(this.texto, {this.cambios = const [], this.sugerencias = const [], this.estudios = const []});
  final String texto;
  final List<Cambio> cambios;

  /// Frases listas para enviar con un toque.
  final List<String> sugerencias;
  final List<String> estudios;
}

const _sinonimos = {
  'pecho': ['pecho', 'pectoral', 'pectorales'],
  'espalda': ['espalda', 'dorsal', 'dorsales'],
  'hombro': ['hombro', 'deltoides'],
  'biceps': ['bicep', 'bisep', 'biseps', 'brazo'],
  'triceps': ['tricep', 'trisep', 'triseps', 'brazo'],
  'cuadriceps': ['cuadricep', 'cuadri', 'pierna'],
  'isquios': ['isquio', 'isquiotibial', 'isquiotibiales', 'femoral', 'femorales', 'pierna'],
  'gluteo': ['gluteo', 'culo', 'trasero'],
  'gemelo': ['gemelo', 'pantorrilla'],
  'core': ['core', 'abdomen', 'abdominal', 'abdominales', 'abs'],
};
const _zonas = {
  'hombro': ['hombro'],
  'lumbar': ['lumbar', 'lumbares', 'espalda'],
  'rodilla': ['rodilla'],
  'codo_muneca': ['codo', 'muneca'],
};
const _nombresZona = {
  'hombro': 'el hombro',
  'lumbar': 'la zona lumbar',
  'rodilla': 'la rodilla',
  'codo_muneca': 'el codo o la muñeca',
};
const _numeros = {'dos': 2, 'tres': 3, 'cuatro': 4, 'cinco': 5, 'seis': 6};

/// Palabras que comparten muchos ejercicios: por sí solas no dicen cuál es.
const _vagas = {
  'barra', 'mancuerna', 'polea', 'maquina', 'banco', 'banda', 'agarre', 'sentado', 'tumbado', 'inclinado', 'alterno', //
  'mano',
  'pie',
  'pierna',
  'pecho',
  'bicep',
  'tricep',
  'hombro',
  'gluteo',
  'suelo',
  'con',
  'de',
  'al',
  'en',
  'a',
  'la', //
  'el', 'una', 'por', 'y', 'encima', 'cabeza', 'junta', 'elevado', 'doblada', 'elevacion', 'extension', 'lateral',
};

String normalizar(String t) {
  const con = 'áéíóúüñ', sin = 'aeiouun';
  var r = t.toLowerCase();
  for (var i = 0; i < con.length; i++) {
    r = r.replaceAll(con[i], sin[i]);
  }
  return r.replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(' +'), ' ').trim();
}

String _raiz(String p) => p.length > 3 && p.endsWith('s') ? p.substring(0, p.length - 1) : p;
Set<String> _palabras(String t) => {for (final p in normalizar(t).split(' ')) _raiz(p)};

List<String> musculosEn(String texto) {
  final p = _palabras(texto);
  return [
    for (final MapEntry(key: m, value: nombres) in _sinonimos.entries)
      if (nombres.any((n) => p.contains(_raiz(n)))) m,
  ];
}

/// El ejercicio nombrado. A igualdad de coincidencias gana el que ya está en la rutina.
Json? ejercicioEn(String texto, Motor motor, Json? rutina, {bool soloRutina = false}) {
  final p = _palabras(texto);
  final puestos = {
    if (rutina != null)
      for (final e in sesionesDe(rutina).expand(ejerciciosDe)) e['ejercicio']['id'],
  };
  Json? mejor;
  var nota = 0.0;
  for (final e in motor.ejercicios) {
    final esta = puestos.contains(e['id']);
    if (soloRutina && !esta) continue;
    final suyas = _palabras(e['nombre'] as String);
    final comunes = suyas.where(p.contains);
    final claras = comunes.where((x) => !_vagas.contains(x)).length;
    // Un nombre formado solo por palabras vagas vale si aparece casi entero.
    if (claras == 0 && comunes.where((x) => x.length > 3).length < 2) continue;
    final n = claras * 10 + comunes.length * 2 + comunes.length / suyas.length + (esta ? 1 : 0);
    if (n > nota) (mejor, nota) = (e, n);
  }
  return mejor;
}

bool _hay(String t, String patron) => RegExp(patron).hasMatch(t);

const inicio = Respuesta(
  'Pregunta por qué tu rutina es así o pide un cambio. Verás qué cambia antes de aceptarlo.',
  sugerencias: [
    '¿Por qué tengo ese trabajo de bíceps?',
    'Añade un ejercicio de bíceps',
    'Solo tengo 45 minutos',
    'Me molesta la rodilla',
  ],
);

/// Avisos de salud. Se miran antes que nada, también con IA.
Respuesta? salud(String texto) {
  final t = normalizar(texto);
  final dolor =
      _hay(t, r'\b(duele|duelen|dolor|dolores|molesta|molestan|molestia|lesion\w*|pinchazo|opresion)\b') &&
      !_hay(t, r'\bno (me )?(duele|molesta)');
  if (_hay(
        t,
        r'\b(mareo|mareos|mareado|mareada|desmayo|desmaye|desmayado)\b|falta de aire|no puedo respirar|opresion',
      ) ||
      (dolor && _hay(t, r'\b(pecho|corazon)\b'))) {
    return const Respuesta(
      'Para de entrenar. Un dolor en el pecho, un mareo o la falta de aire necesitan un médico. '
      'Si es fuerte, no se pasa o se va al brazo o la mandíbula, llama al 112.',
    );
  }
  if (!dolor) return null;
  final p = _palabras(texto);
  final zona = _zonas.entries.where((z) => z.value.any((n) => p.contains(_raiz(n)))).firstOrNull?.key;
  if (zona == null) {
    return const Respuesta(
      'No hagas el ejercicio que te duele. Fibra puede quitar los que cargan estas zonas:',
      sugerencias: ['Me molesta el hombro', 'Me molesta la zona lumbar', 'Me molesta la rodilla', 'Me molesta el codo'],
    );
  }
  return Respuesta(
    'Fibra puede cambiar los ejercicios que suelen cargar ${_nombresZona[zona]}. '
    'Es un filtro general: si el dolor sigue, consulta a un fisioterapeuta.',
    cambios: [
      {'tipo': 'molestia', 'zona': zona},
    ],
  );
}

/// Responde sin conexión, con reglas y con los datos de la propia rutina.
Respuesta responder(Motor motor, Json perfil, Json rutina, String texto) {
  final aviso = salud(texto);
  if (aviso != null) return aviso;
  final t = normalizar(texto), lista = musculosEn(texto);
  final nombrado = ejercicioEn(texto, motor, rutina);
  final sesion = sesionesDe(rutina).indexWhere((s) => t.contains(normalizar(s['nombre'] as String)));
  Json en(Json c) => {...c, if (sesion >= 0) 'sesion': sesion};

  final pregunta = _hay(t, r'\b(por ?que|porq|xq|pq|xk|para que|sirve|explica\w*|cuant[oa]s?|como|que tal)\b');
  if (pregunta) {
    if (nombrado != null && lista.isEmpty) return _porQueEjercicio(rutina, nombrado);
    if (lista.isNotEmpty) return _porQueMusculo(perfil, rutina, lista);
  }

  if (_hay(t, r'\b(cambi\w*|sustitu\w*|reemplaz\w*|en vez de|en lugar de)\b')) {
    final partes = texto.split(RegExp(r'\s+por\s+', caseSensitive: false));
    final viejo = ejercicioEn(partes.first, motor, rutina, soloRutina: true);
    final nuevo = partes.length > 1 ? ejercicioEn(partes.last, motor, null) : null;
    if (viejo != null) {
      return Respuesta(
        nuevo == null ? 'Este es el cambio más parecido con tu material.' : 'Así quedaría el cambio.',
        cambios: [
          en({'tipo': 'cambiar', 'id': viejo['id'], if (nuevo != null) 'por': nuevo['id']}),
        ],
      );
    }
  }
  if (_hay(t, r'\b(odio|no me gusta\w*|no quiero|no puedo hacer|no soporto)\b') && nombrado != null) {
    return Respuesta(
      '${nombrado['nombre']} no volverá a salir. Otro ejercicio ocupa su sitio.',
      cambios: [
        {'tipo': 'excluir', 'id': nombrado['id']},
      ],
    );
  }

  final menos = _hay(t, r'\bmenos\b');
  if (_hay(t, r'\bminutos?\b|\bmin\b|\bhoras?\b|\btiempo\b')) {
    final n = int.tryParse(RegExp(r'\b(\d{2,3})\b').firstMatch(t)?[1] ?? '');
    final minutos =
        n ??
        (_hay(t, r'hora y media')
            ? 90
            : _hay(t, r'media hora')
            ? 30
            : _hay(t, r'\b(una|1) hora\b')
            ? 60
            : null);
    if (minutos != null) return _rehacer('minutos', minutos);
    return const Respuesta(
      '¿Cuántos minutos tienes por sesión?',
      sugerencias: ['Tengo 30 minutos', 'Tengo 45 minutos', 'Tengo 60 minutos', 'Tengo 75 minutos'],
    );
  }
  if (_hay(t, r'\bdias?\b')) {
    final m = RegExp(r'\b(\d|dos|tres|cuatro|cinco|seis)\b (dias?)').firstMatch(t);
    final n = m == null ? null : int.tryParse(m[1]!) ?? _numeros[m[1]];
    if (n != null) return _rehacer('dias', n);
  }

  final quitar = _hay(t, r'\b(quit\w*|elimin\w*|borr\w*|sac\w*|fuera|sobra\w*)\b');
  if (_hay(t, r'\bseries?\b') && (nombrado != null || lista.isNotEmpty)) {
    final cambios = _series(rutina, nombrado, lista, menos || quitar ? -1 : 1, sesion);
    if (cambios.isNotEmpty) {
      return Respuesta(menos || quitar ? 'Una serie menos.' : 'Una serie más.', cambios: cambios);
    }
  }
  if (quitar || menos) {
    final id = nombrado?['id'] as String? ?? _ultimoDe(rutina, lista, sesion);
    if (id != null) {
      return Respuesta(
        'Así quedaría sin ese ejercicio.',
        cambios: [
          en({'tipo': 'quitar', 'id': id}),
        ],
      );
    }
  }
  if (_hay(t, r'\b(anad\w*|agreg\w*|met\w*|pon\w*|sum\w*|incluy\w*|mas|otro|otra|falta\w*|quiero)\b')) {
    final puesto = sesionesDe(rutina).expand(ejerciciosDe).any((e) => e['ejercicio']['id'] == nombrado?['id']);
    if (nombrado != null && (lista.isEmpty || !puesto)) {
      return Respuesta(
        'Este es el mejor hueco para ese ejercicio.',
        cambios: [
          en({'tipo': 'anadir', 'id': nombrado['id']}),
        ],
      );
    }
    if (lista.isNotEmpty) {
      return Respuesta(
        'Este ejercicio encaja con tu material y tus gustos.',
        cambios: [
          for (final m in lista) en({'tipo': 'anadir', 'musculo': m}),
        ],
      );
    }
  }
  if (nombrado != null) return _porQueEjercicio(rutina, nombrado);
  if (lista.isNotEmpty) return _porQueMusculo(perfil, rutina, lista);
  return _tema(rutina, t) ??
      const Respuesta(
        'Eso no lo entiendo. Sin IA, el chat explica tu rutina y hace cambios concretos. Prueba así:',
        sugerencias: [
          '¿Por qué ese descanso?',
          'Añade un ejercicio de pecho',
          'Más series de espalda',
          'Quiero entrenar 4 días',
        ],
      );
}

Respuesta _rehacer(String campo, int valor) => Respuesta(
  'La rutina se crea de nuevo con ${campo == 'dias' ? '$valor días por semana' : '$valor minutos por sesión'}. '
  'Los cambios que hayas hecho a mano se pierden. Tus pesos apuntados siguen.',
  cambios: [
    {'tipo': campo, 'valor': valor},
  ],
);

/// Sube o baja una serie: en el ejercicio nombrado, o en el de ese músculo que menos o más tiene.
List<Cambio> _series(Json rutina, Json? nombrado, List<String> lista, int valor, int sesion) {
  if (nombrado != null && lista.isEmpty) {
    return [
      {'tipo': 'series', 'id': nombrado['id'], 'valor': valor, if (sesion >= 0) 'sesion': sesion},
    ];
  }
  return [for (final m in lista) ?_serieDe(rutina, m, valor, sesion)];
}

Cambio? _serieDe(Json rutina, String musculo, int valor, int sesion) {
  final suyos = _directos(rutina, musculo).where((x) => sesion < 0 || x.$1 == sesion).toList();
  if (suyos.isEmpty) return null;
  final (s, e) = suyos.reduce((a, b) => ((b.$2['series'] as int) - (a.$2['series'] as int)) * valor < 0 ? b : a);
  return {'tipo': 'series', 'id': e['ejercicio']['id'], 'valor': valor, 'sesion': s};
}

String? _ultimoDe(Json rutina, List<String> lista, int sesion) => lista.isEmpty
    ? null
    : _directos(rutina, lista.first).where((x) => sesion < 0 || x.$1 == sesion).lastOrNull?.$2['ejercicio']['id']
          as String?;

/// Pares (sesión, ejercicio) que trabajan el músculo como principal.
List<(int, Json)> _directos(Json rutina, String musculo) => [
  for (final (i, s) in sesionesDe(rutina).indexed)
    for (final e in ejerciciosDe(s))
      if (e['ejercicio']['musculo'] == musculo) (i, e),
];

String _enumerar(Iterable<String> l) {
  final x = l.toList();
  return x.length < 2 ? x.join() : '${x.take(x.length - 1).join(', ')} y ${x.last}';
}

Respuesta _porQueMusculo(Json perfil, Json rutina, List<String> lista) {
  final meta = objetivoSeries(perfil), sesiones = sesionesDe(rutina), cuenta = volumen(sesiones);
  final textos = <String>[];
  for (final m in lista) {
    final nombre = musculos[m]!.toLowerCase(), directos = _directos(rutina, m), total = cuenta[m] ?? 0;
    final ayudas = {
      for (final e in sesiones.expand(ejerciciosDe))
        if ((e['ejercicio']['secundarios'] as List).contains(m)) e['ejercicio']['nombre'] as String,
    };
    if (total == 0) {
      textos.add('Tu rutina no trabaja $nombre.');
      continue;
    }
    textos.add(
      [
        if (directos.isEmpty)
          'No tienes ejercicios directos de $nombre.'
        else
          'Ejercicios directos de $nombre: '
              '${_enumerar(directos.map((x) => '${x.$2['ejercicio']['nombre']} (${sesiones[x.$1]['nombre']}, ${x.$2['series']} series)'))}.',
        if (ayudas.isNotEmpty) 'También trabaja en ${_enumerar(ayudas)}. Cada una de esas series cuenta media.',
        'En total son ${numero(total)} series por semana.',
        if ((perfil['prioridad'] as List?)?.contains(m) ?? false)
          'Es una de tus prioridades. La referencia para tu objetivo es $meta.'
        else if (total >= meta)
          'Llega a la referencia de $meta para tu objetivo, por eso no hay más. Puedes añadir otro si es tu prioridad.'
        else
          'La referencia para tu objetivo es $meta, así que otro ejercicio te ayudaría.',
      ].join(' '),
    );
  }
  final nombre = lista.map((m) => musculos[m]!.toLowerCase()).first;
  return Respuesta(
    textos.join('\n\n'),
    estudios: const ['pelland2026', 'schoenfeld2017', 'kassiano2022'],
    sugerencias: ['Añade un ejercicio de $nombre', 'Más series de $nombre'],
  );
}

Respuesta _porQueEjercicio(Json rutina, Json e) {
  final puestos = [
    for (final s in sesionesDe(rutina))
      for (final x in ejerciciosDe(s))
        if (x['ejercicio']['id'] == e['id']) (s, x),
  ];
  final nombre = e['nombre'] as String, ayudas = (e['secundarios'] as List).cast<String>();
  final trabaja =
      'Trabaja ${musculos[e['musculo']]!.toLowerCase()}'
      '${ayudas.isEmpty ? '' : ' y ayuda a ${_enumerar(ayudas.map((m) => musculos[m]!.toLowerCase()))}'}.';
  if (puestos.isEmpty) {
    return Respuesta('$nombre no está en tu rutina. $trabaja', sugerencias: ['Añade $nombre']);
  }
  final (s, x) = puestos.first;
  return Respuesta(
    '$trabaja ${x['motivo']} En ${s['nombre']} haces ${x['series']} series de ${x['reps_min']} a ${x['reps_max']} '
    'con ${x['descanso_s']} s de descanso.',
    sugerencias: ['Cambia $nombre', 'Quita $nombre', 'Más series de $nombre'],
  );
}

/// Preguntas generales: contesta con la decisión de la rutina que trata ese tema.
Respuesta? _tema(Json rutina, String t) {
  const temas = {
    r'\bdescans\w*': ['Descanso'],
    r'\brepes?\b|\breps\b|\brepeticion\w*': ['Repeticiones', 'Peso en los ejercicios principales'],
    r'\bfallo\b|\breserva\b|\besfuerzo\b|\brir\b|\bintens\w*': ['Esfuerzo'],
    r'\bcardio\b|\bcorrer\b|\bbici\b|\bandar\b': ['Cardio', 'Si haces cardio'],
    r'\bproteina\w*|\bcomer\b|\bdieta\b|\bcomida\b': ['Proteína', 'Conservar músculo'],
    r'\bdias?\b|\bfrecuencia\b': ['Días de entreno'],
    r'\bseries?\b|\bvolumen\b': ['Volumen semanal'],
    r'\bvaria\w*|\bmismos?\b': ['Variedad'],
  };
  if (_hay(t, r'\bpesos?\b|\bkilos?\b|\bkg\b|\bprogres\w*|\bsubir\b')) {
    return const Respuesta(
      'Elige un peso con el que acabes la serie con las repeticiones en reserva que marca el ejercicio. '
      'Cuando completes todas las series en el tope de repeticiones, la app te propone 2,5 kg más.',
    );
  }
  final decisiones = (rutina['decisiones'] as List).cast<Json>();
  for (final MapEntry(key: patron, value: titulos) in temas.entries) {
    if (!_hay(t, patron)) continue;
    final d = decisiones.where((d) => titulos.contains(d['titulo'])).firstOrNull;
    if (d != null) {
      return Respuesta('${d['valor']}. ${d['explicacion']}', estudios: (d['estudios'] as List).cast<String>());
    }
  }
  return null;
}
