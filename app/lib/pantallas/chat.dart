import 'package:material_ui/material_ui.dart';

import '../ajustes.dart';
import '../almacen.dart';
import '../entrenador.dart';
import '../ia.dart';
import '../modelos.dart';
import '../piezas.dart';
import '../tema.dart';
import 'clave.dart';
import 'estudios.dart';

Future<void> abrirChat(BuildContext context, Almacen a, {String? pregunta}) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => PantallaChat(almacen: a, pregunta: pregunta),
  ),
);

/// Barra que abre el chat desde otras pantallas.
class BarraChat extends StatelessWidget {
  const BarraChat({super.key, required this.almacen});
  final Almacen almacen;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: elevada,
      shape: const StadiumBorder(side: BorderSide(color: linea)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => abrirChat(context, almacen),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              const Orbe(),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Pregunta o cambia algo', style: texto.copyWith(color: suave)),
              ),
              const Icon(Icons.arrow_upward, color: tinta, size: 20),
              const SizedBox(width: 10),
            ],
          ),
        ),
      ),
    ),
  );
}

class PantallaChat extends StatefulWidget {
  const PantallaChat({super.key, required this.almacen, this.pregunta, this.contestar = conversar});

  final Almacen almacen;

  /// Se envía al abrir.
  final String? pregunta;
  final Conversar contestar;

  @override
  State<PantallaChat> createState() => _Estado();
}

class _Estado extends State<PantallaChat> {
  final _campo = TextEditingController();
  final _lista = ScrollController();
  late final List<Json> _mensajes = [...widget.almacen.chat];
  Respuesta? _ultima;
  List<String> _efectos = const [];
  bool _pensando = false, _conClave = false;

  Almacen get _a => widget.almacen;

  @override
  void initState() {
    super.initState();
    _mirarClave();
    if (widget.pregunta != null) WidgetsBinding.instance.addPostFrameCallback((_) => _enviar(widget.pregunta!));
  }

  @override
  void dispose() {
    _campo.dispose();
    _lista.dispose();
    super.dispose();
  }

  Future<void> _mirarClave() async {
    final hay = await Clave.leer() != null;
    if (mounted) setState(() => _conClave = hay);
  }

  Future<void> _enviar(String escrito) async {
    final t = escrito.trim();
    if (t.isEmpty || _pensando) return;
    _campo.clear();
    final previos = [..._mensajes];
    setState(() {
      _mensajes.add({'yo': true, 'texto': t});
      _ultima = null;
      _pensando = true;
    });
    final r = await widget.contestar(_a.motor, _a.perfil!, _a.rutina!.json, previos, t);
    if (!mounted) return;
    var texto = r.texto, cambios = r.cambios, efectos = const <String>[];
    if (cambios.isNotEmpty) {
      try {
        efectos = diferencias(_a.rutina!.json, ajustar(_a.motor, _a.perfil!, _a.rutina!.json, cambios).$2);
        if (efectos.isEmpty) (texto, cambios) = ('$texto\n\nTu rutina ya está así.', const []);
      } on ErrorAjuste catch (e) {
        (texto, cambios) = (e.mensaje, const []);
      }
    }
    _decir(Respuesta(texto, cambios: cambios, sugerencias: r.sugerencias, estudios: r.estudios), efectos);
  }

  void _decir(Respuesta r, [List<String> efectos = const []]) {
    setState(() {
      _mensajes.add({'yo': false, 'texto': r.texto});
      _ultima = r;
      _efectos = efectos;
      _pensando = false;
    });
    _a.guardarChat(_mensajes);
    if (_lista.hasClients) _lista.jumpTo(0);
  }

  Future<void> _aceptar() async {
    final (perfil, rutina) = ajustar(_a.motor, _a.perfil!, _a.rutina!.json, _ultima!.cambios);
    await _a.ajustar(perfil, rutina);
    if (mounted) _decir(const Respuesta('Hecho. Tu rutina ya tiene el cambio.', sugerencias: ['Deshacer']));
  }

  Future<void> _sugerir(String s) async {
    if (s != 'Deshacer') return _enviar(s);
    if (!_a.puedeDeshacer) return;
    await _a.deshacer();
    if (mounted) _decir(const Respuesta('Deshecho. Vuelves a la rutina de antes.'));
  }

  @override
  Widget build(BuildContext context) {
    final r = _ultima ?? (_mensajes.isEmpty ? inicio : null);
    // La lista va al revés: lo último queda siempre junto al teclado.
    final filas = [
      if (_pensando) const Align(alignment: Alignment.centerLeft, child: Orbe(lado: 28, activo: true)),
      if (r != null && !_pensando) ...[
        if (r.sugerencias.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final s in r.sugerencias) Pildora(s, alPulsar: () => _sugerir(s))],
          ),
        if (r.cambios.isNotEmpty)
          _Propuesta(
            efectos: _efectos,
            alAceptar: _aceptar,
            alRechazar: () => _decir(const Respuesta('Vale, la rutina sigue igual.')),
          ),
        if (r.estudios.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Pildora(
              'Ver los ${r.estudios.length > 1 ? '${r.estudios.length} estudios' : 'datos del estudio'}',
              icono: Icons.menu_book_outlined,
              color: tarjeta,
              alPulsar: () => verEstudios(context, 'En qué se basa', 'Estudios', r.texto, [
                for (final id in r.estudios) Estudio(_a.motor.estudios[id]!),
              ]),
            ),
          ),
      ],
      if (_mensajes.isEmpty) _Mensaje(yo: false, dicho: inicio.texto),
      for (final m in _mensajes.reversed) _Mensaje(yo: m['yo'] as bool, dicho: m['texto'] as String),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Orbe(lado: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tu entrenador', style: subtitulo.copyWith(fontSize: 18)),
                  Text(
                    _conClave ? 'Con IA: tus mensajes van a Google' : 'Sin IA ni conexión: contesta con reglas',
                    style: nota,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (hayIA)
            IconButton(
              tooltip: 'Ajustes de la IA',
              icon: const Icon(Icons.tune),
              onPressed: () async {
                await showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => const SafeArea(
                    child: Padding(padding: EdgeInsets.fromLTRB(margen, 0, margen, margen), child: AjusteIA()),
                  ),
                );
                await _mirarClave();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              controller: _lista,
              reverse: true,
              padding: const EdgeInsets.fromLTRB(margen, 20, margen, 12),
              itemCount: filas.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, n) => filas[n],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(margen, 4, margen, 16),
              child: TextField(
                controller: _campo,
                minLines: 1,
                maxLines: 4,
                maxLength: 400,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: _enviar,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Escribe tu duda o un cambio',
                  fillColor: elevada,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                  suffixIcon: Padding(
                    padding: const EdgeInsets.all(5),
                    child: IconButton.filled(
                      tooltip: 'Enviar',
                      style: IconButton.styleFrom(backgroundColor: tinta, foregroundColor: fondo),
                      onPressed: _pensando ? null : () => _enviar(_campo.text),
                      icon: const Icon(Icons.arrow_upward),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.yo, required this.dicho});
  final bool yo;
  final String dicho;

  @override
  Widget build(BuildContext context) => yo
      ? Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(left: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(color: elevada, borderRadius: BorderRadius.circular(22)),
            child: Text(dicho, style: texto),
          ),
        )
      : Semantics(liveRegion: true, child: Text(dicho, style: texto));
}

class _Propuesta extends StatelessWidget {
  const _Propuesta({required this.efectos, required this.alAceptar, required this.alRechazar});
  final List<String> efectos;
  final VoidCallback alAceptar, alRechazar;

  @override
  Widget build(BuildContext context) => Resplandor(
    color: const Color(0xFF66751A),
    hijo: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Qué cambia', style: subtitulo),
        for (final e in efectos)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(e, style: texto),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FilledButton(onPressed: alAceptar, child: const Text('Aplicar')),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: alRechazar, child: const Text('Dejarlo así')),
          ],
        ),
      ],
    ),
  );
}
