import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'tema.dart';

/// Tarjeta oscura con luz de color en los bordes.
class Resplandor extends StatelessWidget {
  const Resplandor({super.key, required this.color, required this.hijo, this.relleno = const EdgeInsets.all(20)});

  final Color color;
  final Widget hijo;
  final EdgeInsets relleno;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: CustomPaint(
      painter: _Luz(color),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: relleno, child: hijo),
      ),
    ),
  );
}

class _Luz extends CustomPainter {
  const _Luz(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final todo = Offset.zero & size;
    canvas
      ..drawRect(todo, Paint()..color = color)
      ..drawOval(
        Rect.fromCenter(
          center: Offset(size.width * .54, size.height * .46),
          width: size.width * .98,
          height: size.height * .92,
        ),
        Paint()
          ..color = const Color(0xF2060608)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.shortestSide * .16),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(todo.deflate(.5), const Radius.circular(27.5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x1FFFFFFF),
      );
  }

  @override
  bool shouldRepaint(_Luz antes) => antes.color != color;
}

/// Tarjeta lisa, pulsable si recibe [alPulsar].
class Tarjeta extends StatelessWidget {
  const Tarjeta({
    super.key,
    required this.hijo,
    this.alPulsar,
    this.relleno = const EdgeInsets.all(16),
    this.color = tarjeta,
    this.radio = 24,
    this.borde,
  });

  final Widget hijo;
  final VoidCallback? alPulsar;
  final EdgeInsets relleno;
  final Color color;
  final double radio;
  final Color? borde;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radio),
      side: borde == null ? BorderSide.none : BorderSide(color: borde!, width: 2),
    ),
    child: InkWell(
      onTap: alPulsar,
      child: Padding(padding: relleno, child: hijo),
    ),
  );
}

/// Filas de 5 bits de cada signo, de arriba abajo.
const _matriz = {
  '0': [14, 17, 17, 17, 17, 17, 14],
  '1': [4, 12, 4, 4, 4, 4, 14],
  '2': [14, 17, 1, 2, 4, 8, 31],
  '3': [31, 2, 4, 2, 1, 17, 14],
  '4': [2, 6, 10, 18, 31, 2, 2],
  '5': [31, 16, 30, 1, 1, 17, 14],
  '6': [6, 8, 16, 30, 17, 17, 14],
  '7': [31, 1, 2, 4, 8, 8, 8],
  '8': [14, 17, 17, 14, 17, 17, 14],
  '9': [14, 17, 17, 15, 1, 2, 12],
  ':': [0, 4, 4, 0, 4, 4, 0],
};

/// Cifras dibujadas con puntos, como un marcador.
class Puntos extends StatelessWidget {
  const Puntos(this.valor, {super.key, this.alto = 44, this.color = tinta, this.lectura});

  final String valor;
  final double alto;
  final Color color;

  /// Lo que dice el lector de pantalla.
  final String? lectura;

  @override
  Widget build(BuildContext context) {
    final paso = alto / 7;
    return Semantics(
      label: lectura ?? valor,
      child: CustomPaint(size: Size((valor.length * 6 - 1) * paso, alto), painter: _Matriz(valor, color)),
    );
  }
}

class _Matriz extends CustomPainter {
  const _Matriz(this.valor, this.color);
  final String valor;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paso = size.height / 7;
    final luz = Paint()..color = color, apagado = Paint()..color = color.withValues(alpha: .12);
    for (var i = 0; i < valor.length; i++) {
      final filas = _matriz[valor[i]]!;
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 5; x++) {
          final vivo = filas[y] >> (4 - x) & 1 == 1;
          canvas.drawCircle(
            Offset((i * 6 + x + .5) * paso, (y + .5) * paso),
            paso * (vivo ? .4 : .24),
            vivo ? luz : apagado,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Matriz antes) => antes.valor != valor || antes.color != color;
}

/// Arco de rayas: las encendidas marcan el avance de 0 a 1.
class Dial extends StatelessWidget {
  const Dial({super.key, required this.avance, required this.lado, this.hijo, this.color = tinta, this.rayas = 44});

  final double avance, lado;
  final int rayas;
  final Color color;
  final Widget? hijo;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Rayas(avance.clamp(0, 1), rayas, color),
    child: SizedBox.square(
      dimension: lado,
      child: Center(child: hijo),
    ),
  );
}

class _Rayas extends CustomPainter {
  const _Rayas(this.avance, this.rayas, this.color);
  final double avance;
  final int rayas;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero), radio = size.shortestSide / 2;
    final encendidas = (avance * rayas).round();
    for (var i = 0; i < rayas; i++) {
      final a = pi * .75 + pi * 1.5 * i / (rayas - 1), d = Offset(cos(a), sin(a));
      final viva = i < encendidas;
      canvas.drawLine(
        centro + d * radio * (viva ? .82 : .87),
        centro + d * radio * .98,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = max(1.5, radio * .028)
          ..color = viva ? color : color.withValues(alpha: .22),
      );
    }
  }

  @override
  bool shouldRepaint(_Rayas antes) => antes.avance != avance || antes.color != color || antes.rayas != rayas;
}

/// Esfera de luz que identifica al chat. Late mientras piensa.
class Orbe extends StatefulWidget {
  const Orbe({super.key, this.lado = 36, this.activo = false});
  final double lado;
  final bool activo;

  @override
  State<Orbe> createState() => _OrbeState();
}

class _OrbeState extends State<Orbe> with SingleTickerProviderStateMixin {
  late final _latido = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  void _ajustar() {
    if (widget.activo && !MediaQuery.disableAnimationsOf(context)) {
      _latido.repeat(reverse: true);
    } else {
      _latido.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(Orbe antes) {
    super.didUpdateWidget(antes);
    _ajustar();
  }

  @override
  void dispose() {
    _latido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ScaleTransition(
      scale: Tween(begin: 1.0, end: .8).animate(CurvedAnimation(parent: _latido, curve: Curves.easeInOut)),
      child: SizedBox.square(
        dimension: widget.lado,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: Alignment(-.2, -.25),
              radius: .62,
              colors: [Color(0xFFFFFFFF), acento, Color(0xFF6F8A12), Color(0xFF1D2406)],
              stops: [0, .34, .72, 1],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Botón pequeño con forma de píldora.
class Pildora extends StatelessWidget {
  const Pildora(this.nombre, {super.key, required this.alPulsar, this.marcada, this.icono, this.color = elevada});

  final String nombre;
  final VoidCallback? alPulsar;

  /// Con valor se comporta como una opción que se marca.
  final bool? marcada;
  final IconData? icono;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final elegida = marcada ?? false, letra = elegida ? fondo : tinta;
    return Semantics(
      button: true,
      selected: marcada,
      child: Material(
        color: elegida ? acento : color,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alPulsar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icono != null) ...[Icon(icono, size: 18, color: letra), const SizedBox(width: 8)],
                  Flexible(
                    child: Text(nombre, style: fuerte.copyWith(fontSize: 15, color: letra)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
