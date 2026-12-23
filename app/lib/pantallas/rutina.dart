import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../almacen.dart';
import '../dibujo.dart';
import '../ia.dart';
import '../modelos.dart';
import '../tema.dart';
import 'cuestionario.dart';
import 'sesion.dart';

class PantallaRutina extends StatelessWidget {
  const PantallaRutina({super.key, required this.almacen, required this.crear});

  final Almacen almacen;
  final CrearRutina crear;

  void _abrir(BuildContext context, int n) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PantallaSesion(almacen: almacen, indice: n),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = almacen.rutina!;
    final maximo = r.series.values.fold(1.0, (a, b) => a > b ? a : b);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fibra'),
        actions: [
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PantallaCuestionario(almacen: almacen, crear: crear),
              ),
            ),
            child: const Text('Rehacer'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        children: [
          _Siguiente(sesion: r.sesiones[almacen.siguiente], alEmpezar: () => _abrir(context, almacen.siguiente)),
          for (final a in r.avisos)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: margen, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: linea)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 20, color: acento),
                  const SizedBox(width: 12),
                  Expanded(child: Text(a, style: texto.copyWith(fontSize: 15))),
                ],
              ),
            ),
          _Seccion('Tu semana', r.resumen),
          for (final (n, s) in r.sesiones.indexed) _FilaSesion(sesion: s, alPulsar: () => _abrir(context, n)),
          const _Seccion('Series por músculo', 'Cada semana. Si un músculo solo ayuda, cuenta media serie.'),
          for (final e in r.series.entries)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: margen, vertical: 5),
              child: Row(
                children: [
                  SizedBox(width: 96, child: Text(musculos[e.key]!, style: texto)),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: e.value / maximo,
                        child: const ColoredBox(color: tinta, child: SizedBox(height: 10)),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(numero(e.value), textAlign: TextAlign.right, style: cifra.copyWith(fontSize: 20)),
                  ),
                ],
              ),
            ),
          const _Seccion('Por qué esta rutina', 'Toca cada decisión para ver los estudios.'),
          for (final d in r.decisiones)
            Fila(
              alPulsar: () => _verEstudios(context, d, r),
              hijo: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(d.titulo, style: nota),
                  Text(d.valor, style: fuerte.copyWith(fontSize: 17)),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(margen, 28, margen, 40),
            child: Text(
              '${r.deIA ? 'La IA eligió los ejercicios. Las repeticiones, el esfuerzo y el descanso salen de los estudios.' : 'Rutina creada con las reglas de los estudios, sin IA.'} '
              'Fibra da información general y no sustituye a un profesional. Para si notas dolor.\n\n'
              'Dibujos: Everkinetic (Greg Priday), CC BY-SA 4.0, con el margen recortado.',
              style: nota,
            ),
          ),
        ],
      ),
    );
  }

  void _verEstudios(BuildContext context, Decision d, Rutina r) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (_, control) => ListView(
        controller: control,
        padding: const EdgeInsets.fromLTRB(margen, 28, margen, 32),
        children: [
          Text(d.titulo, style: nota),
          Text(d.valor, style: titulo.copyWith(fontSize: 28)),
          const SizedBox(height: 12),
          Text(d.explicacion, style: texto),
          for (final e in d.estudios.map((id) => r.estudios[id]!)) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider()),
            Text(e.cita, style: subtitulo),
            Text('${e.tipo}. ${e.revista}.', style: nota),
            const SizedBox(height: 10),
            Text(e.hallazgo, style: texto),
            const SizedBox(height: 10),
            Text('Límite: ${e.limite}', style: texto.copyWith(color: suave)),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => launchUrl(Uri.parse('https://doi.org/${e.doi}')),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Abrir el estudio'),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _Siguiente extends StatelessWidget {
  const _Siguiente({required this.sesion, required this.alEmpezar});

  final Sesion sesion;
  final VoidCallback alEmpezar;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: tinta,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 220, child: Dibujo(sesion.ejercicios.first.ejercicio)),
        Padding(
          padding: const EdgeInsets.all(margen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Te toca', style: nota.copyWith(color: linea)),
              Text(sesion.nombre, style: titulo.copyWith(color: Colors.white, fontSize: 40)),
              const SizedBox(height: 4),
              Text(
                '${sesion.ejercicios.length} ejercicios, unos ${sesion.minutos} minutos',
                style: texto.copyWith(color: linea),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: alEmpezar, child: const Text('Empezar')),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.nombre, this.detalle);
  final String nombre, detalle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(margen, 36, margen, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(nombre, style: titulo.copyWith(fontSize: 28))),
        const SizedBox(height: 4),
        Text(detalle, style: texto.copyWith(color: suave)),
      ],
    ),
  );
}

/// Fila pulsable con línea inferior.
class Fila extends StatelessWidget {
  const Fila({super.key, required this.hijo, required this.alPulsar});
  final Widget hijo;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => Material(
    color: fondo,
    shape: const Border(bottom: BorderSide(color: linea)),
    child: InkWell(
      onTap: alPulsar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: margen, vertical: 12),
        child: Row(
          children: [
            Expanded(child: hijo),
            const Icon(Icons.chevron_right, color: suave),
          ],
        ),
      ),
    ),
  );
}

class _FilaSesion extends StatelessWidget {
  const _FilaSesion({required this.sesion, required this.alPulsar});
  final Sesion sesion;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => Fila(
    alPulsar: alPulsar,
    hijo: Row(
      children: [
        SizedBox.square(dimension: 72, child: Dibujo(sesion.ejercicios.first.ejercicio, animado: false)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(sesion.nombre, style: subtitulo),
              Text('${sesion.ejercicios.length} ejercicios, ${sesion.minutos} min', style: nota),
            ],
          ),
        ),
      ],
    ),
  );
}
