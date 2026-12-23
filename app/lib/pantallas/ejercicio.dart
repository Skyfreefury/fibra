import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../almacen.dart';
import '../dibujo.dart';
import '../modelos.dart';
import '../tema.dart';

class PantallaEjercicio extends StatefulWidget {
  const PantallaEjercicio({super.key, required this.almacen, required this.sesion, required this.inicio});

  final Almacen almacen;
  final Sesion sesion;
  final int inicio;

  @override
  State<PantallaEjercicio> createState() => _Estado();
}

class _Estado extends State<PantallaEjercicio> {
  late int _n = widget.inicio;
  late double _peso;
  late int _reps;
  DateTime? _finDescanso;
  Timer? _reloj;

  Pautado get _p => widget.sesion.ejercicios[_n];
  String get _id => _p.ejercicio.id;

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  void _preparar() {
    final hoy = widget.almacen.deHoy(_id);
    _peso = hoy.isNotEmpty ? hoy.last.peso : pesoSugerido(_p, widget.almacen.anterior(_id)) ?? 0;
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
          backgroundColor: fondo,
          shape: const RoundedRectangleBorder(),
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
    if (_n == widget.sesion.ejercicios.length - 1) return Navigator.pop(context);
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
      final ultimo = _n == widget.sesion.ejercicios.length - 1;
      return Scaffold(
        appBar: AppBar(title: Text('${_n + 1} de ${widget.sesion.ejercicios.length}')),
        body: ListView(
          key: ValueKey(_id),
          children: [
            SizedBox(height: 260, child: Dibujo(e, key: ValueKey(_id))),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(margen, 20, margen, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(e.nombre, style: titulo)),
                  const SizedBox(height: 6),
                  Text(p.motivo, style: texto.copyWith(color: suave)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: margen, vertical: 20),
              child: Row(
                children: [
                  _Dato('${p.series}', 'series'),
                  _Dato('${p.repsMin} a ${p.repsMax}', p.ejercicio.porTiempo ? 'segundos' : 'reps'),
                  _Dato('${p.rir}', 'en reserva'),
                  _Dato('${p.descanso} s', 'descanso'),
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(margen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(completo ? 'Series hechas' : 'Serie ${hoy.length + 1} de ${p.series}', style: subtitulo),
                  if (antes.isNotEmpty)
                    Text('Último día: ${antes.map((s) => _serie(p, s)).join(', ')}', style: nota)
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
                    const SizedBox(height: 16),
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
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(margen, 20, margen, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Cómo se hace', style: subtitulo),
                  for (final (i, paso) in e.pasos.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 28, child: Text('${i + 1}', style: cifra.copyWith(fontSize: 22))),
                          Expanded(child: Text(paso, style: texto)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_finDescanso != null) _Descanso(restante: _restante, total: p.descanso, saltar: _pararReloj),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(margen),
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
        Text(valor, style: cifra.copyWith(fontSize: 26)),
        Text(nombre, style: nota.copyWith(fontSize: 14)),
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
  const _Descanso({required this.restante, required this.total, required this.saltar});
  final int restante, total;
  final VoidCallback saltar;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: tinta,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LinearProgressIndicator(
          value: (restante / total).clamp(0, 1),
          minHeight: 3,
          color: Colors.white,
          backgroundColor: suave,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(margen, 8, 8, 8),
          child: Row(
            children: [
              Text('Descanso', style: texto.copyWith(color: linea)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${restante ~/ 60}:${(restante % 60).toString().padLeft(2, '0')}',
                  style: cifra.copyWith(color: Colors.white),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: saltar,
                child: const Text('Saltar'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
