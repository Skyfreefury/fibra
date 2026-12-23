typedef Json = Map<String, dynamic>;

List<String> _textos(dynamic v) => (v as List).cast<String>();

class Ejercicio {
  Ejercicio(Json j)
    : id = j['id'] as String,
      nombre = j['nombre'] as String,
      musculo = j['musculo'] as String,
      porTiempo = j['por_tiempo'] as bool,
      conCarga = j['con_carga'] as bool,
      pasos = _textos(j['pasos']);

  final String id, nombre, musculo;
  final bool porTiempo, conCarga;
  final List<String> pasos;
}

class Pautado {
  Pautado(Json j)
    : ejercicio = Ejercicio(j['ejercicio'] as Json),
      series = j['series'] as int,
      repsMin = j['reps_min'] as int,
      repsMax = j['reps_max'] as int,
      rir = j['rir'] as int,
      descanso = j['descanso_s'] as int,
      motivo = j['motivo'] as String;

  final Ejercicio ejercicio;
  final int series, repsMin, repsMax, rir, descanso;
  final String motivo;

  String get unidad => ejercicio.porTiempo ? 's' : 'reps';
  String get pauta => '$series × $repsMin a $repsMax $unidad';
}

class Sesion {
  Sesion(Json j)
    : nombre = j['nombre'] as String,
      minutos = j['minutos_estimados'] as int,
      ejercicios = [for (final e in j['ejercicios'] as List) Pautado(e as Json)];

  final String nombre;
  final int minutos;
  final List<Pautado> ejercicios;
}

class Estudio {
  Estudio(Json j)
    : id = j['id'] as String,
      cita = j['cita'] as String,
      titulo = j['titulo'] as String,
      revista = j['revista'] as String,
      doi = j['doi'] as String,
      tipo = j['tipo'] as String,
      hallazgo = j['hallazgo'] as String,
      limite = j['limite'] as String;

  final String id, cita, titulo, revista, doi, tipo, hallazgo, limite;
}

class Decision {
  Decision(Json j)
    : titulo = j['titulo'] as String,
      valor = j['valor'] as String,
      explicacion = j['explicacion'] as String,
      estudios = _textos(j['estudios']);

  final String titulo, valor, explicacion;
  final List<String> estudios;
}

class Rutina {
  Rutina(this.json)
    : deIA = json['origen'] == 'ia',
      resumen = json['resumen'] as String,
      sesiones = [for (final s in json['sesiones'] as List) Sesion(s as Json)],
      series = (json['series_semanales'] as Json).map((k, v) => MapEntry(k, (v as num).toDouble())),
      decisiones = [for (final d in json['decisiones'] as List) Decision(d as Json)],
      avisos = _textos(json['avisos']),
      estudios = {for (final e in json['estudios'] as List) (e as Json)['id'] as String: Estudio(e)};

  final Json json;
  final bool deIA;
  final String resumen;
  final List<Sesion> sesiones;
  final Map<String, double> series;
  final List<Decision> decisiones;
  final List<String> avisos;
  final Map<String, Estudio> estudios;
}

/// Una serie hecha. Sin carga externa, [peso] es 0.
class Serie {
  const Serie(this.peso, this.reps);
  Serie.deJson(Json j) : peso = (j['p'] as num).toDouble(), reps = j['r'] as int;

  final double peso;
  final int reps;

  Json aJson() => {'p': peso, 'r': reps};
}

/// Peso para hoy según el último día: sube 2,5 kg solo si se completó
/// cada serie en el tope de repeticiones.
double? pesoSugerido(Pautado p, List<Serie> ultima) {
  if (ultima.isEmpty || !p.ejercicio.conCarga) return null;
  final peso = ultima.map((s) => s.peso).reduce((a, b) => a > b ? a : b);
  final completo = ultima.length >= p.series && ultima.every((s) => s.reps >= p.repsMax && s.peso == peso);
  return completo ? peso + 2.5 : peso;
}

String numero(double v) {
  final t = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  return t.replaceAll('.', ',');
}

const musculos = {
  'pecho': 'Pecho',
  'hombro': 'Hombro',
  'espalda': 'Espalda',
  'cuadriceps': 'Cuádriceps',
  'gluteo': 'Glúteo',
  'isquios': 'Isquios',
  'biceps': 'Bíceps',
  'triceps': 'Tríceps',
  'gemelo': 'Gemelo',
  'core': 'Abdomen',
};

const nombresMaterial = {
  'barra': 'Barra y discos',
  'mancuernas': 'Mancuernas',
  'banco': 'Banco',
  'poleas': 'Poleas',
  'maquinas': 'Máquinas',
  'barra_dominadas': 'Barra de dominadas',
  'bandas': 'Bandas elásticas',
};

/// Levantamientos de los que se puede apuntar una marca, por id de ejercicio.
const levantamientos = {
  '0042': 'Press de banca',
  '0122': 'Sentadilla',
  '0099': 'Peso muerto',
  '0004': 'Press militar sentado',
};

/// Peso para el primer día a partir de una marca, con la fórmula de Epley.
/// Solo vale para el mismo ejercicio y se redondea hacia abajo a 2,5 kg.
double? pesoInicial(Pautado p, Json? perfil) {
  final marca = (perfil?['marcas'] as Map?)?[p.ejercicio.id] as Map?;
  if (marca == null) return null;
  final reps = marca['reps'] as int;
  final maximo = (marca['peso'] as num) * (reps == 1 ? 1 : 1 + reps / 30);
  return (maximo / (1 + (p.repsMin + p.rir) / 30) / 2.5).floor() * 2.5;
}
