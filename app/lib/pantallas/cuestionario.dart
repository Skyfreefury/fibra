import 'package:material_ui/material_ui.dart';

import '../almacen.dart';
import '../ia.dart';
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
const _material = [
  Opcion('barra', 'Barra y discos'),
  Opcion('mancuernas', 'Mancuernas'),
  Opcion('banco', 'Banco'),
  Opcion('poleas', 'Poleas'),
  Opcion('maquinas', 'Máquinas'),
  Opcion('barra_dominadas', 'Barra de dominadas'),
  Opcion('bandas', 'Bandas elásticas'),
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

class _Estado extends State<PantallaCuestionario> {
  static const _pasos = 6;
  int _paso = 0;
  bool _creando = false;
  String? _error;

  late String? _objetivo = widget.almacen.perfil?['objetivo'] as String?;
  late int? _nivel = widget.almacen.perfil?['nivel'] as int?;
  late int _dias = widget.almacen.perfil?['dias'] as int? ?? 3;
  late int _minutos = widget.almacen.perfil?['minutos'] as int? ?? 60;
  late final _edad = TextEditingController(text: widget.almacen.perfil?['edad']?.toString() ?? '');
  late final Set<String> _conMaterial = {...?(widget.almacen.perfil?['material'] as List?)?.cast<String>()};
  late final Set<String> _conMolestias = {...?(widget.almacen.perfil?['molestias'] as List?)?.cast<String>()};
  bool? _alerta;

  @override
  void dispose() {
    _edad.dispose();
    super.dispose();
  }

  int? get _edadValida {
    final n = int.tryParse(_edad.text);
    return n != null && n >= 18 && n <= 100 ? n : null;
  }

  bool get _listo => switch (_paso) {
    0 => _objetivo != null,
    1 => _nivel != null,
    3 => _edadValida != null && _alerta == false,
    _ => true,
  };

  Future<void> _seguir() async {
    if (_paso < _pasos - 1) return setState(() => _paso++);
    final perfil = <String, dynamic>{
      'objetivo': _objetivo,
      'nivel': _nivel,
      'dias': _dias,
      'minutos': _minutos,
      'edad': _edadValida,
      'material': _conMaterial.toList(),
      'molestias': _conMolestias.toList(),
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
      canPop: _paso == 0,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) setState(() => _paso--);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: _paso > 0 || Navigator.canPop(context)
              ? IconButton(
                  tooltip: 'Atrás',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.maybePop(context),
                )
              : null,
          title: const Text('Fibra'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: margen),
              child: Center(child: Text('${_paso + 1} de $_pasos', style: nota)),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: LinearProgressIndicator(
              value: (_paso + 1) / _pasos,
              minHeight: 3,
              color: acento,
              backgroundColor: linea,
              semanticsLabel: 'Progreso del cuestionario',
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
            padding: const EdgeInsets.all(margen),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(_error!, style: fuerte.copyWith(color: acento)),
                    ),
                  ),
                FilledButton(
                  onPressed: _listo ? _seguir : null,
                  child: Text(_paso == _pasos - 1 ? 'Crear mi rutina' : 'Seguir'),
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
    Text(ayuda, style: texto.copyWith(color: suave)),
    const SizedBox(height: 24),
  ];

  List<Widget> _contenido() => switch (_paso) {
    0 => [
      ..._cabecera('¿Qué quieres conseguir?', 'Cambia las series, el peso y el descanso.'),
      for (final o in _objetivos)
        Casilla(o, marcada: _objetivo == o.valor, alPulsar: () => setState(() => _objetivo = o.valor)),
    ],
    1 => [
      ..._cabecera('¿Cuánto llevas entrenando?', 'Ajusta la dificultad de los ejercicios.'),
      for (final o in _niveles)
        Casilla(o, marcada: _nivel == o.valor, alPulsar: () => setState(() => _nivel = o.valor)),
    ],
    2 => [
      ..._cabecera('¿Cuánto tiempo tienes?', 'Elige lo que puedas mantener cada semana.'),
      Text('Días por semana', style: fuerte),
      const SizedBox(height: 10),
      _Fila(valores: const [2, 3, 4, 5, 6], elegido: _dias, alElegir: (v) => setState(() => _dias = v)),
      const SizedBox(height: 28),
      Text('Minutos por sesión', style: fuerte),
      const SizedBox(height: 10),
      _Fila(valores: const [30, 45, 60, 75, 90], elegido: _minutos, alElegir: (v) => setState(() => _minutos = v)),
    ],
    3 => [
      ..._cabecera('Sobre ti', 'Fibra es para adultos sanos.'),
      Text('Edad', style: fuerte),
      const SizedBox(height: 10),
      TextField(
        controller: _edad,
        keyboardType: TextInputType.number,
        maxLength: 3,
        style: cifra,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          counterText: '',
          hintText: 'Años',
          hintStyle: cifra.copyWith(color: suave, fontWeight: FontWeight.w400),
          filled: true,
          fillColor: Colors.white,
          border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
          errorText: _edad.text.length >= 2 && _edadValida == null ? 'Escribe una edad entre 18 y 100.' : null,
        ),
      ),
      const SizedBox(height: 28),
      Text('¿Tienes dolor en el pecho, una enfermedad, un embarazo o una operación reciente?', style: fuerte),
      const SizedBox(height: 10),
      Casilla(
        const Opcion(false, 'No, nada de eso'),
        marcada: _alerta == false,
        alPulsar: () => setState(() => _alerta = false),
      ),
      Casilla(
        const Opcion(true, 'Sí, alguna de esas'),
        marcada: _alerta == true,
        alPulsar: () => setState(() => _alerta = true),
      ),
      if (_alerta == true) ...[
        const SizedBox(height: 16),
        const _Aviso('Habla antes con tu médico. Fibra no puede adaptar la rutina a tu caso.'),
      ],
    ],
    4 => [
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
      const SizedBox(height: 20),
      ..._varias(_material, _conMaterial),
    ],
    _ => [
      ..._cabecera(
        '¿Te molesta alguna zona?',
        'Se quitan los ejercicios que suelen cargarla. Si no, sigue sin marcar.',
      ),
      ..._varias(_molestias, _conMolestias),
      if (hayIA) ...[const SizedBox(height: 28), const AjusteIA()],
    ],
  };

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
  Widget build(BuildContext context) {
    final color = marcada ? Colors.white : tinta;
    return Semantics(
      button: true,
      checked: marcada,
      inMutuallyExclusiveGroup: !multiple,
      child: Material(
        color: marcada ? tinta : Colors.white,
        shape: Border.all(color: marcada ? tinta : linea),
        child: InkWell(
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(opcion.nombre, style: fuerte.copyWith(color: color, fontSize: 17)),
                      if (opcion.detalle != null)
                        Text(opcion.detalle!, style: nota.copyWith(color: marcada ? linea : suave)),
                    ],
                  ),
                ),
                Icon(
                  multiple
                      ? (marcada ? Icons.check_box : Icons.check_box_outline_blank)
                      : (marcada ? Icons.radio_button_checked : Icons.radio_button_off),
                  color: color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.valores, required this.elegido, required this.alElegir});

  final List<int> valores;
  final int elegido;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final v in valores)
        Expanded(
          child: Semantics(
            button: true,
            selected: v == elegido,
            child: Material(
              color: v == elegido ? tinta : Colors.white,
              shape: Border.all(color: v == elegido ? tinta : linea),
              child: InkWell(
                onTap: () => alElegir(v),
                child: SizedBox(
                  height: 64,
                  child: Center(
                    child: Text('$v', style: cifra.copyWith(fontSize: 26, color: v == elegido ? Colors.white : tinta)),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.mensaje);
  final String mensaje;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: acento),
        color: Colors.white,
      ),
      child: Text(mensaje, style: fuerte),
    ),
  );
}

class _Creando extends StatelessWidget {
  const _Creando();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: tinta,
    body: Padding(
      padding: const EdgeInsets.all(margen),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text('Creando tu rutina', style: titulo.copyWith(color: Colors.white)),
          ),
          const SizedBox(height: 8),
          Text('Con IA puede tardar hasta un minuto y medio.', style: texto.copyWith(color: linea)),
          const SizedBox(height: 24),
          const LinearProgressIndicator(minHeight: 3, color: Colors.white, backgroundColor: suave),
        ],
      ),
    ),
  );
}
