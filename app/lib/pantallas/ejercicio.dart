import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../almacen.dart';
import '../dibujo.dart';
import '../modelos.dart';
import '../piezas.dart';
import '../tema.dart';
import 'chat.dart';
import 'editar.dart';
import 'sesion.dart';

class PantallaEjercicio extends StatefulWidget {
  const PantallaEjercicio({super.key, required this.almacen, required this.sesion, required this.inicio});

  final Almacen almacen;

  /// Posición de la sesión y del primer ejercicio que se abre.
  final int sesion, inicio;

  @override
  State<PantallaEjercicio> createState() => _Estado();
}

class _Estado extends State<PantallaEjercicio> {
  late int _n = widget.inicio;
  late String _preparado;
  late double _peso;
  late int _reps;
  DateTime? _finDescanso;
  Timer? _reloj;

  // La rutina puede cambiar desde el menú o el chat con esta pantalla abierta.
  int get _indice => min(widget.sesion, widget.almacen.rutina!.sesiones.length - 1);
  Sesion get _sesion => widget.almacen.rutina!.sesiones[_indice];
  Pautado get _p => _sesion.ejercicios[_n];
  String get _id => _p.ejercicio.id;

  @override
  void initState() {
    super.initState();
    _preparar();
    widget.almacen.addListener(_revisar);
  }

  @override
  void dispose() {
    widget.almacen.removeListener(_revisar);
    _reloj?.cancel();
    super.dispose();
  }

  void _revisar() {
    _n = min(_n, _sesion.ejercicios.length - 1);
    if (_id != _preparado) _preparar();
  }

  void _preparar() {
    _preparado = _id;
    final hoy = widget.almacen.deHoy(_id);
    _peso = hoy.isNotEmpty
        ? hoy.last.peso
        : pesoSugerido(_p, widget.almacen.anterior(_id)) ?? pesoInicial(_p, widget.almacen.perfil) ?? 0;
    _reps = hoy.isNotEmpty ? hoy.last.reps : _p.repsMin;
  }

  Future<void> _apuntar() async {
    final guardar = widget.almacen.apuntar(_id, Serie(_p.ejercicio.conCarga ? _peso : 0, _reps));
    _finDescanso = DateTime.now().add(Duration(seconds: _p.descanso));
    _reloj?.cancel();
    _reloj = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_restante <= 0) {
        _pararReloj();
        unawaited(HapticFeedback.heavyImpact());
      } else {
        setState(() {});
      }
    });
    await guardar;
  }

  int get _restante {
    final fin = _finDescanso;
    return fin == null ? 0 : (fin.difference(DateTime.now()).inMilliseconds / 1000).ceil();
  }

  void _pararReloj() {
    _reloj?.cancel();
    setState(() => _finDescanso = null);
  }

  Future<void> _escribirPeso() async {
    var escrito = '';
    final peso = await showDialog<double>(
      context: context,
      builder: (context) {
        void guardar() => Navigator.pop(context, double.tryParse(escrito.replaceAll(',', '.')));
        return AlertDialog(
          title: Text('Peso (kg)', style: subtitulo),
          content: TextField(
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: cifra,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
            decoration: InputDecoration(
              hintText: numero(_peso),
              hintStyle: cifra.copyWith(color: suave),
            ),
            onChanged: (v) => escrito = v,
            onSubmitted: (_) => guardar(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            TextButton(onPressed: guardar, child: const Text('Guardar')),
          ],
        );
      },
    );
    if (peso != null && mounted) setState(() => _peso = peso.clamp(0, 500));
  }

  void _siguiente() {
    if (_n == _sesion.ejercicios.length - 1) return Navigator.pop(context);
    setState(() {
      _n++;
      _preparar();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.almacen,
    builder: (context, _) {
      final p = _p, e = p.ejercicio;
      final hoy = widget.almacen.deHoy(_id), antes = widget.almacen.anterior(_id);
      final completo = hoy.length >= p.series;
      final ultimo = _n == _sesion.ejercicios.length - 1;
      final conMarca = antes.isEmpty && pesoInicial(p, widget.almacen.perfil) != null;
      return Scaffold(
        appBar: AppBar(
          title: Text('${_n + 1} de ${_sesion.ejercicios.length}'),
          actions: [
            IconButton(
              tooltip: 'Preguntar al entrenador',
              icon: const Orbe(lado: 28),
              onPressed: () => abrirChat(context, widget.almacen),
            ),
            MenuEjercicio(almacen: widget.almacen, sesion: _indice, pautado: p),
            const SizedBox(width: 8),
          ],
        ),
        body: ListView(
          key: ValueKey(_id),
          padding: const EdgeInsets.fromLTRB(margen, 4, margen, 32),
          children: [
            SizedBox(height: 200, child: Dibujo(e, key: ValueKey(_id))),
            const SizedBox(height: 20),
            Semantics(header: true, child: Text(e.nombre, style: titulo.copyWith(fontSize: 30))),
            const SizedBox(height: 6),
            Text(p.motivo, style: texto.copyWith(color: suave)),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Dato('${p.series}', 'series'),
                _Dato('${p.repsMin} a ${p.repsMax}', p.ejercicio.porTiempo ? 'segundos' : 'reps'),
                _Dato('${p.rir}', 'en reserva'),
                _Dato('${p.descanso} s', 'descanso'),
              ],
            ),
            const SizedBox(height: 20),
            Tarjeta(
              radio: 28,
              relleno: const EdgeInsets.all(18),
              hijo: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(completo ? 'Series hechas' : 'Serie ${hoy.length + 1} de ${p.series}', style: subtitulo),
                  const SizedBox(height: 10),
                  Series(hechas: hoy.length, total: p.series),
                  const SizedBox(height: 10),
                  if (antes.isNotEmpty)
                    Text('Último día: ${antes.map((s) => _serie(p, s)).join(', ')}', style: nota)
                  else if (conMarca)
                    Text('Peso calculado con tu marca. Bájalo si no te quedan ${p.rir} en reserva.', style: nota)
                  else if (e.conCarga)
                    Text('Primer día: elige un peso con el que te queden ${p.rir} en reserva.', style: nota),
                  for (final (i, s) in hoy.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.check, size: 20, color: acento),
                          const SizedBox(width: 10),
                          Expanded(child: Text('Serie ${i + 1}: ${_serie(p, s)}', style: fuerte)),
                        ],
                      ),
                    ),
                  if (hoy.isNotEmpty)
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () {
                        _pararReloj();
                        widget.almacen.borrarUltima(_id);
                      },
                      child: const Text('Borrar la última'),
                    ),
                  if (!completo) ...[
                    const SizedBox(height: 12),
                    if (e.conCarga)
                      _Contador(
                        nombre: 'Peso (kg)',
                        valor: numero(_peso),
                        menos: _peso > 0 ? () => setState(() => _peso = (_peso - 2.5).clamp(0, 500)) : null,
                        mas: () => setState(() => _peso = (_peso + 2.5).clamp(0, 500)),
                        alEscribir: _escribirPeso,
                      ),
                    _Contador(
                      nombre: e.porTiempo ? 'Segundos' : 'Repeticiones',
                      valor: '$_reps',
                      menos: _reps > 1 ? () => setState(() => _reps = (_reps - _salto).clamp(1, 300)) : null,
                      mas: () => setState(() => _reps = (_reps + _salto).clamp(1, 300)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 28),
            Semantics(header: true, child: Text('Cómo se hace', style: subtitulo)),
            for (final (i, paso) in e.pasos.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text('${i + 1}', style: fuerte.copyWith(color: acento)),
                    ),
                    Expanded(child: Text(paso, style: texto)),
                  ],
                ),
              ),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_finDescanso != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(margen, 8, margen, 0),
                child: _Descanso(
                  restante: _restante,
                  total: p.descanso,
                  color: colorSesion(_sesion.nombre),
                  saltar: _pararReloj,
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(margen, 12, margen, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: completo ? _siguiente : _apuntar,
                    child: Text(!completo ? 'Apuntar serie' : (ultimo ? 'Volver a la sesión' : 'Siguiente ejercicio')),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  int get _salto => _p.ejercicio.porTiempo ? 5 : 1;

  String _serie(Pautado p, Serie s) =>
      p.ejercicio.conCarga ? '${numero(s.peso)} kg × ${s.reps}' : '${s.reps} ${p.unidad}';
}

class _Dato extends StatelessWidget {
  const _Dato(this.valor, this.nombre);
  final String valor, nombre;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(valor, style: cifra.copyWith(fontSize: 21)),
        Text(nombre, style: nota),
      ],
    ),
  );
}

class _Contador extends StatelessWidget {
  const _Contador({required this.nombre, required this.valor, required this.menos, required this.mas, this.alEscribir});
  final String nombre, valor;
  final VoidCallback? menos, alEscribir;
  final VoidCallback mas;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(nombre, style: fuerte)),
        OutlinedButton(
          style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: menos,
          child: Icon(Icons.remove, semanticLabel: 'Bajar $nombre'),
        ),
        SizedBox(
          width: 84,
          child: alEscribir == null
              ? Text(valor, textAlign: TextAlign.center, style: cifra.copyWith(fontSize: 32))
              : TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: alEscribir,
                  child: Text(
                    valor,
                    semanticsLabel: '$nombre: $valor. Escribir',
                    style: cifra.copyWith(fontSize: 32, decoration: TextDecoration.underline),
                  ),
                ),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: mas,
          child: Icon(Icons.add, semanticLabel: 'Subir $nombre'),
        ),
      ],
    ),
  );
}

class _Descanso extends StatelessWidget {
  const _Descanso({required this.restante, required this.total, required this.color, required this.saltar});
  final int restante, total;
  final Color color;
  final VoidCallback saltar;

  @override
  Widget build(BuildContext context) => Resplandor(
    color: color,
    relleno: const EdgeInsets.fromLTRB(16, 12, 12, 12),
    hijo: Row(
      children: [
        Dial(
          avance: restante / total,
          lado: 72,
          rayas: 28,
          hijo: const Icon(Icons.timer_outlined, color: tinta, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Descanso', style: nota.copyWith(color: tinta)),
              const SizedBox(height: 6),
              FittedBox(
                child: Puntos(
                  '${restante ~/ 60}:${(restante % 60).toString().padLeft(2, '0')}',
                  alto: 34,
                  lectura: '$restante segundos',
                ),
              ),
            ],
          ),
        ),
        TextButton(onPressed: saltar, child: const Text('Saltar')),
      ],
    ),
  );
}
