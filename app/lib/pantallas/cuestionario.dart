import 'package:material_ui/material_ui.dart';

import '../almacen.dart';
import '../dibujo.dart';
import '../ia.dart';
import '../modelos.dart';
import '../piezas.dart';
import '../tema.dart';
import 'clave.dart';

class Opcion<T> {
  const Opcion(this.valor, this.nombre, [this.detalle]);
  final T valor;
  final String nombre;
  final String? detalle;
}

const _objetivos = [
  Opcion('hipertrofia', 'Ganar músculo', 'Más volumen por músculo'),
  Opcion('fuerza', 'Ganar fuerza', 'Peso alto y pocas repeticiones'),
  Opcion('perder_grasa', 'Perder grasa', 'Fuerza para conservar músculo, y cardio'),
  Opcion('salud', 'Estar en forma', 'Lo básico para moverte y sentirte bien'),
];
const _niveles = [
  Opcion(1, 'Empiezo ahora', 'Menos de 6 meses entrenando'),
  Opcion(2, 'Ya entreno', 'Entre 6 meses y 2 años seguidos'),
  Opcion(3, 'Llevo años', 'Más de 2 años y domino la técnica'),
];
final _material = [for (final m in nombresMaterial.entries) Opcion(m.key, m.value)];
const _variedades = [
  Opcion('equilibrado', 'Equilibrado', 'De 1 a 2 ejercicios por músculo en cada sesión'),
  Opcion('variado', 'Más ejercicios', 'Varios por músculo, con menos series de cada uno'),
  Opcion('centrado', 'Menos ejercicios', 'Pocos por sesión, con más series de cada uno'),
];
const _suenos = [
  Opcion('menos6', 'Menos de 6 horas'),
  Opcion('6a7', 'Entre 6 y 7 horas'),
  Opcion('mas7', 'Más de 7 horas'),
];
const _actividades = [
  Opcion('baja', 'Poco', 'Casi todo el día sentado'),
  Opcion('media', 'Algo', 'Camino bastante o hago deporte 1 o 2 días'),
  Opcion('alta', 'Mucho', 'Trabajo físico o deporte 3 días o más'),
];
const _molestias = [
  Opcion('hombro', 'Hombro'),
  Opcion('lumbar', 'Zona lumbar'),
  Opcion('rodilla', 'Rodilla'),
  Opcion('codo_muneca', 'Codo o muñeca'),
];

class PantallaCuestionario extends StatefulWidget {
  const PantallaCuestionario({super.key, required this.almacen, required this.crear});

  final Almacen almacen;
  final CrearRutina crear;

  @override
  State<PantallaCuestionario> createState() => _Estado();
}

enum _Paso {
  objetivo,
  nivel,
  semana,
  persona,
  prioridad,
  variedad,
  material,
  molestias,
  gustos,
  recuperacion,
  marcas;

  /// Se puede seguir sin contestar.
  bool get opcional => const {prioridad, gustos, marcas}.contains(this);
}

class _Estado extends State<PantallaCuestionario> {
  int _n = 0;
  bool _creando = false;
  String? _error;

  late final Json _perfil = widget.almacen.perfil ?? const {};
  late String? _objetivo = _perfil['objetivo'] as String?;
  late int? _nivel = _perfil['nivel'] as int?;
  late int _minutos = _perfil['minutos'] as int? ?? 60;
  late final Set<int> _diasSemana = {...?(_perfil['dias_semana'] as List?)?.cast<int>()};
  late String _variedad = _perfil['variedad'] as String? ?? 'equilibrado';
  late String _sueno = _perfil['sueno'] as String? ?? 'mas7';
  late String _actividad = _perfil['actividad'] as String? ?? 'media';
  late final Set<String> _prioridad = {...?(_perfil['prioridad'] as List?)?.cast<String>()};
  late final Set<String> _favoritos = {...?(_perfil['favoritos'] as List?)?.cast<String>()};
  late final Set<String> _excluidos = {...?(_perfil['excluidos'] as List?)?.cast<String>()};
  late final _peso = TextEditingController(text: (_perfil['peso'] as num?)?.toString().replaceAll('.', ',') ?? '');
  late final _marcas = {
    for (final id in levantamientos.keys)
      id: [
        for (final campo in const ['peso', 'reps'])
          TextEditingController(
            text: ((_perfil['marcas'] as Map?)?[id]?[campo] as num?)?.toString().replaceAll('.', ',') ?? '',
          ),
      ],
  };
  String _musculo = 'pecho';
  late final _edad = TextEditingController(text: _perfil['edad']?.toString() ?? '');
  late final Set<String> _conMaterial = {...?(_perfil['material'] as List?)?.cast<String>()};
  late final Set<String> _conMolestias = {...?(_perfil['molestias'] as List?)?.cast<String>()};
  bool? _alerta;

  @override
  void dispose() {
    for (final c in [_edad, _peso, ..._marcas.values.expand((m) => m)]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _edadValida {
    final n = int.tryParse(_edad.text);
    return n != null && n >= 18 && n <= 100 ? n : null;
  }

  double? _numero(String t, double bajo, double alto) {
    final n = double.tryParse(t.replaceAll(',', '.'));
    return n != null && n >= bajo && n <= alto ? n : null;
  }

  double? get _pesoValido => _numero(_peso.text, 30, 300);

  bool _marcaVacia(List<TextEditingController> m) => m.every((c) => c.text.isEmpty);
  Json? _marca(List<TextEditingController> m) {
    final peso = _numero(m[0].text, 1, 500), reps = int.tryParse(m[1].text);
    return peso == null || reps == null || reps < 1 || reps > 12 ? null : {'peso': peso, 'reps': reps};
  }

  List<_Paso> get _pasos => [
    for (final p in _Paso.values)
      if (p != _Paso.marcas || (_nivel != 1 && _conMaterial.contains('barra'))) p,
  ];
  _Paso get _paso => _pasos[_n];

  bool get _listo => switch (_paso) {
    _Paso.objetivo => _objetivo != null,
    _Paso.nivel => _nivel != null,
    _Paso.semana => _diasSemana.length >= 2 && _diasSemana.length <= 6,
    _Paso.persona => _edadValida != null && _alerta == false && (_peso.text.isEmpty || _pesoValido != null),
    _Paso.marcas => _marcas.values.every((m) => _marcaVacia(m) || _marca(m) != null),
    _ => true,
  };

  Future<void> _seguir() async {
    if (_n < _pasos.length - 1) return setState(() => _n++);
    final marcas = {
      if (_pasos.contains(_Paso.marcas))
        for (final MapEntry(key: id, value: m) in _marcas.entries) id: ?_marca(m),
    };
    final perfil = <String, dynamic>{
      'objetivo': _objetivo,
      'nivel': _nivel,
      'dias': _diasSemana.length,
      'dias_semana': _diasSemana.toList()..sort(),
      'minutos': _minutos,
      'edad': _edadValida,
      'peso': ?_pesoValido,
      'prioridad': _prioridad.toList(),
      'variedad': _variedad,
      'material': _conMaterial.toList(),
      'molestias': _conMolestias.toList(),
      'favoritos': _favoritos.toList(),
      'excluidos': _excluidos.toList(),
      'sueno': _sueno,
      'actividad': _actividad,
      if (marcas.isNotEmpty) 'marcas': marcas,
      'alerta_medica': _alerta,
    };
    setState(() {
      _creando = true;
      _error = null;
    });
    try {
      final rutina = await widget.crear(perfil);
      // Rehacer abre esta pantalla encima de la rutina; la primera vez es la raíz.
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
      await widget.almacen.guardarRutina(perfil, rutina);
    } on Exception catch (e) {
      debugPrint('No se pudo crear la rutina: $e');
      if (mounted) setState(() => _error = 'No se ha podido crear la rutina. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _creando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_creando) return const _Creando();
    return PopScope(
      canPop: _n == 0,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) setState(() => _n--);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: _n > 0 || Navigator.canPop(context)
              ? IconButton(
                  tooltip: 'Atrás',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.maybePop(context),
                )
              : null,
          title: Text('Fibra', style: titulo.copyWith(fontSize: 24)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: margen),
              child: Center(child: Text('${_n + 1} de ${_pasos.length}', style: nota)),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: margen),
              child: Semantics(
                label: 'Paso ${_n + 1} de ${_pasos.length}',
                child: Row(
                  children: [
                    for (var i = 0; i < _pasos.length; i++)
                      Expanded(
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i <= _n ? acento : linea,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: ListView(
          key: ValueKey(_paso),
          padding: const EdgeInsets.fromLTRB(margen, 28, margen, 28),
          children: _contenido(),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(margen, 8, margen, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(_error!, style: fuerte.copyWith(color: aviso)),
                    ),
                  ),
                FilledButton(
                  onPressed: _listo ? _seguir : null,
                  child: Text(_n == _pasos.length - 1 ? 'Crear mi rutina' : 'Seguir'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _cabecera(String pregunta, String ayuda) => [
    Semantics(header: true, child: Text(pregunta, style: titulo)),
    const SizedBox(height: 8),
    Text(_paso.opcional ? '$ayuda Puedes seguir sin marcar nada.' : ayuda, style: texto.copyWith(color: suave)),
    const SizedBox(height: 24),
  ];

  List<Widget> _unica<T extends Object>(List<Opcion<T>> opciones, T? elegida, ValueChanged<T> alElegir) => [
    for (final o in opciones)
      Casilla(o, marcada: elegida == o.valor, alPulsar: () => setState(() => alElegir(o.valor))),
  ];

  Widget _apartado(String nombre) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(nombre, style: fuerte),
  );

  List<Widget> _contenido() => switch (_paso) {
    _Paso.objetivo => [
      ..._cabecera('¿Qué quieres conseguir?', 'Cambia las series, el peso y el descanso.'),
      ..._unica(_objetivos, _objetivo, (v) => _objetivo = v),
    ],
    _Paso.nivel => [
      ..._cabecera('¿Cuánto llevas entrenando?', 'Ajusta la dificultad de los ejercicios.'),
      ..._unica(_niveles, _nivel, (v) => _nivel = v),
    ],
    _Paso.semana => [
      ..._cabecera('¿Cuándo puedes entrenar?', 'Elige de 2 a 6 días que puedas mantener cada semana.'),
      _apartado('Días'),
      Row(
        children: [
          for (final (i, d) in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'].indexed)
            _Celda(
              d,
              lectura: const ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'][i],
              marcada: _diasSemana.contains(i + 1),
              alPulsar: () => setState(() => _diasSemana.remove(i + 1) || _diasSemana.add(i + 1)),
            ),
        ],
      ),
      if (_diasSemana.length == 7)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Deja al menos un día libre.', style: nota.copyWith(color: aviso)),
        ),
      const SizedBox(height: 28),
      _apartado('Minutos por sesión'),
      Row(
        children: [
          for (final v in const [30, 45, 60, 75, 90])
            _Celda('$v', marcada: v == _minutos, alPulsar: () => setState(() => _minutos = v)),
        ],
      ),
    ],
    _Paso.persona => [
      ..._cabecera(
        'Sobre ti',
        'Fibra es para adultos sanos. ${hayIA ? 'Tu edad exacta y tu peso' : 'Tus datos'} se quedan en el móvil.',
      ),
      _apartado('Edad'),
      TextField(
        key: const Key('edad'),
        controller: _edad,
        keyboardType: TextInputType.number,
        maxLength: 3,
        style: cifra.copyWith(fontSize: 24),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          counterText: '',
          hintText: 'Años',
          errorText: _edad.text.length >= 2 && _edadValida == null ? 'Escribe una edad entre 18 y 100.' : null,
        ),
      ),
      const SizedBox(height: 24),
      _apartado('Peso en kg (opcional)'),
      TextField(
        key: const Key('peso'),
        controller: _peso,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: cifra.copyWith(fontSize: 24),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Kg',
          helperText: 'Sirve para calcular tu proteína diaria.',
          helperStyle: nota,
          errorText: _peso.text.length >= 2 && _pesoValido == null ? 'Escribe un peso entre 30 y 300.' : null,
        ),
      ),
      const SizedBox(height: 28),
      _apartado('¿Tienes dolor en el pecho, una enfermedad, un embarazo o una operación reciente?'),
      ..._unica(
        const [Opcion(false, 'No, nada de eso'), Opcion(true, 'Sí, alguna de esas')],
        _alerta,
        (v) => _alerta = v,
      ),
      if (_alerta == true) const _Aviso('Habla antes con tu médico. Fibra no puede adaptar la rutina a tu caso.'),
    ],
    _Paso.prioridad => [
      ..._cabecera('¿Qué quieres mejorar más?', 'Hasta 3 músculos. Tendrán más series y ejercicios.'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final m in musculos.entries)
            Pildora(
              m.value,
              marcada: _prioridad.contains(m.key),
              color: tarjeta,
              alPulsar: _prioridad.length == 3 && !_prioridad.contains(m.key)
                  ? null
                  : () => setState(() => _prioridad.remove(m.key) || _prioridad.add(m.key)),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text('${_prioridad.length} de 3', style: nota),
    ],
    _Paso.variedad => [
      ..._cabecera('¿Cómo prefieres entrenar?', 'Decide cuántos ejercicios distintos haces de cada músculo.'),
      ..._unica(_variedades, _variedad, (v) => _variedad = v),
    ],
    _Paso.material => [
      ..._cabecera('¿Qué material tienes?', 'Marca todo lo que uses. Sin nada, la rutina será en el suelo.'),
      Casilla(
        const Opcion(true, 'Gimnasio completo', 'Marca todo de una vez'),
        multiple: true,
        marcada: _conMaterial.length == _material.length,
        alPulsar: () => setState(() {
          final todo = _conMaterial.length == _material.length;
          _conMaterial.clear();
          if (!todo) _conMaterial.addAll(_material.map((o) => o.valor));
        }),
      ),
      const SizedBox(height: 16),
      ..._varias(_material, _conMaterial),
    ],
    _Paso.molestias => [
      ..._cabecera(
        '¿Te molesta alguna zona?',
        'Se quitan los ejercicios que suelen cargarla. Si no, sigue sin marcar.',
      ),
      ..._varias(_molestias, _conMolestias),
    ],
    _Paso.gustos => _pasoGustos(),
    _Paso.recuperacion => [
      ..._cabecera('¿Cómo te recuperas?', 'Si descansas poco, las series acaban más lejos del fallo.'),
      _apartado('Sueño por noche'),
      ..._unica(_suenos, _sueno, (v) => _sueno = v),
      const SizedBox(height: 20),
      _apartado('Movimiento fuera del gimnasio'),
      ..._unica(_actividades, _actividad, (v) => _actividad = v),
      if (hayIA) ...[const SizedBox(height: 28), const AjusteIA()],
    ],
    _Paso.marcas => [
      ..._cabecera(
        '¿Cuánto mueves ahora?',
        'Apunta tu mejor serie reciente, de 1 a 12 repeticiones. Da el peso de tu primer día.',
      ),
      for (final l in levantamientos.entries) ...[
        _apartado(l.value),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, campo) in const ['Kg', 'Reps'].indexed) ...[
              if (i == 1) const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _marcas[l.key]![i],
                  keyboardType: TextInputType.numberWithOptions(decimal: i == 0),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(hintText: campo, suffixText: const ['kg', 'reps'][i], suffixStyle: nota),
                ),
              ),
            ],
          ],
        ),
        if (_marcas[l.key]!.every((c) => c.text.isNotEmpty) && _marca(_marcas[l.key]!) == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Escribe de 1 a 500 kg y de 1 a 12 repeticiones.', style: nota.copyWith(color: aviso)),
          ),
        const SizedBox(height: 20),
      ],
    ],
  };

  List<Widget> _pasoGustos() {
    final posibles = widget.almacen.motor.candidatos({
      'material': _conMaterial.toList(),
      'molestias': _conMolestias.toList(),
      'nivel': _nivel,
    });
    final presentes = musculos.keys.where((m) => posibles.any((e) => e['musculo'] == m)).toList();
    final musculo = presentes.contains(_musculo) ? _musculo : presentes.first;
    void marcar(String id, Set<String> en, Set<String> otro) => setState(() {
      otro.remove(id);
      if (!en.remove(id)) en.add(id);
    });
    return [
      ..._cabecera('¿Qué ejercicios te gustan?', 'El corazón les da preferencia. La cruz los quita.'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final m in presentes)
            Pildora(musculos[m]!, marcada: m == musculo, color: tarjeta, alPulsar: () => setState(() => _musculo = m)),
        ],
      ),
      const SizedBox(height: 20),
      for (final e in posibles.where((e) => e['musculo'] == musculo).map(Ejercicio.new))
        Padding(
          key: ValueKey(e.id),
          padding: const EdgeInsets.only(bottom: 8),
          child: Tarjeta(
            relleno: const EdgeInsets.all(8),
            hijo: Row(
              children: [
                SizedBox.square(dimension: 76, child: Dibujo(e, animado: false)),
                const SizedBox(width: 12),
                Expanded(child: Text(e.nombre, style: fuerte)),
                IconButton(
                  tooltip: 'Me gusta ${e.nombre}',
                  isSelected: _favoritos.contains(e.id),
                  icon: const Icon(Icons.favorite_border, color: suave),
                  selectedIcon: const Icon(Icons.favorite, color: acento),
                  onPressed: () => marcar(e.id, _favoritos, _excluidos),
                ),
                IconButton(
                  tooltip: 'Evitar ${e.nombre}',
                  isSelected: _excluidos.contains(e.id),
                  icon: const Icon(Icons.close, color: suave),
                  selectedIcon: const Icon(Icons.cancel, color: aviso),
                  onPressed: () => marcar(e.id, _excluidos, _favoritos),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _varias(List<Opcion<String>> opciones, Set<String> marcadas) => [
    for (final o in opciones)
      Casilla(
        o,
        multiple: true,
        marcada: marcadas.contains(o.valor),
        alPulsar: () => setState(() => marcadas.remove(o.valor) || marcadas.add(o.valor)),
      ),
  ];
}

class Casilla extends StatelessWidget {
  const Casilla(this.opcion, {super.key, required this.marcada, required this.alPulsar, this.multiple = false});

  final Opcion<Object> opcion;
  final bool marcada, multiple;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    checked: marcada,
    inMutuallyExclusiveGroup: !multiple,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tarjeta(
        radio: 20,
        color: marcada ? elevada : tarjeta,
        borde: marcada ? acento : tarjeta,
        relleno: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        alPulsar: alPulsar,
        hijo: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(opcion.nombre, style: fuerte.copyWith(fontSize: 17)),
                  if (opcion.detalle != null) Text(opcion.detalle!, style: nota),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              marcada ? Icons.check_circle : (multiple ? Icons.add_circle_outline : Icons.circle_outlined),
              color: marcada ? acento : suave,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Casilla estrecha para días y minutos.
class _Celda extends StatelessWidget {
  const _Celda(this.nombre, {required this.marcada, required this.alPulsar, this.lectura});

  final String nombre;
  final String? lectura;
  final bool marcada;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Semantics(
        button: true,
        selected: marcada,
        child: Material(
          color: marcada ? acento : tarjeta,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: alPulsar,
            child: SizedBox(
              height: 60,
              child: Center(
                child: Text(
                  nombre,
                  semanticsLabel: lectura,
                  style: cifra.copyWith(fontSize: 20, color: marcada ? fondo : tinta),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.mensaje);
  final String mensaje;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Tarjeta(
      radio: 20,
      borde: aviso,
      hijo: Text(mensaje, style: fuerte),
    ),
  );
}

class _Creando extends StatelessWidget {
  const _Creando();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(margen),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Orbe(lado: 72, activo: true),
          const SizedBox(height: 28),
          Semantics(liveRegion: true, child: const Text('Creando tu rutina', style: titulo)),
          if (hayIA) ...[
            const SizedBox(height: 8),
            Text('Con IA puede tardar hasta un minuto y medio.', style: texto.copyWith(color: suave)),
          ],
        ],
      ),
    ),
  );
}
