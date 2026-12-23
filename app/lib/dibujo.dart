import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'modelos.dart';
import 'tema.dart';

/// Alterna los dibujos de inicio y fin del ejercicio, como un GIF.
class Dibujo extends StatefulWidget {
  const Dibujo(this.ejercicio, {super.key, this.animado = true});

  final Ejercicio ejercicio;
  final bool animado;

  @override
  State<Dibujo> createState() => _DibujoState();
}

class _DibujoState extends State<Dibujo> {
  Timer? _reloj;
  bool _fin = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reloj?.cancel();
    if (widget.animado && !MediaQuery.disableAnimationsOf(context)) {
      _reloj = Timer.periodic(const Duration(milliseconds: 1100), (_) => setState(() => _fin = !_fin));
    }
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Widget _pose(int n) => SvgPicture.asset('assets/ejercicios/${widget.ejercicio.id}_$n.svg', fit: BoxFit.contain);

  @override
  Widget build(BuildContext context) {
    final quieto = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      image: true,
      label: 'Dibujo de ${widget.ejercicio.nombre}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        // El blanco del dibujo toma el tono del papel.
        child: ColorFiltered(
          colorFilter: const ColorFilter.mode(papel, BlendMode.modulate),
          child: ColoredBox(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: widget.animado && quieto
                  ? Row(
                      children: [
                        Expanded(child: _pose(0)),
                        Expanded(child: _pose(1)),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        // Cambio seco: un fundido superpone las dos posturas y emborrona las líneas.
                        Opacity(opacity: _fin ? 0 : 1, child: _pose(0)),
                        if (widget.animado) Opacity(opacity: _fin ? 1 : 0, child: _pose(1)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
