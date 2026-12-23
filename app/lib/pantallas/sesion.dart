import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../almacen.dart';
import '../dibujo.dart';
import '../modelos.dart';
import '../piezas.dart';
import '../tema.dart';
import 'chat.dart';
import 'editar.dart';
import 'ejercicio.dart';

class PantallaSesion extends StatelessWidget {
  const PantallaSesion({super.key, required this.almacen, required this.indice});

  final Almacen almacen;
  final int indice;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      // El chat puede dejar la rutina con menos sesiones.
      final i = min(indice, almacen.rutina!.sesiones.length - 1), s = almacen.rutina!.sesiones[i];
      final hechas = [for (final e in s.ejercicios) almacen.deHoy(e.ejercicio.id).length];
      return Scaffold(
        appBar: AppBar(
          title: Text(s.nombre),
          actions: [
            IconButton(
              tooltip: 'Preguntar al entrenador',
              icon: const Orbe(lado: 28),
              onPressed: () => abrirChat(context, almacen),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(margen, 4, margen, 24),
          children: [
            Text(
              '${s.minutos} minutos. Calienta 5 y haz una serie ligera antes del primer ejercicio.',
              style: texto.copyWith(color: suave),
            ),
            const SizedBox(height: 20),
            for (final (n, p) in s.ejercicios.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _FilaEjercicio(
                  pautado: p,
                  hechas: hechas[n],
                  menu: MenuEjercicio(almacen: almacen, sesion: i, pautado: p),
                  alPulsar: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PantallaEjercicio(almacen: almacen, sesion: i, inicio: n),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => anadirEjercicio(context, almacen, i),
              icon: const Icon(Icons.add),
              label: const Text('Añadir ejercicio'),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(margen, 8, margen, 16),
            child: FilledButton(
              onPressed: hechas.every((h) => h == 0)
                  ? null
                  : () async {
                      await almacen.terminar(i);
                      if (context.mounted) Navigator.pop(context);
                    },
              child: const Text('Terminar sesión'),
            ),
          ),
        ),
      );
    },
  );
}

class _FilaEjercicio extends StatelessWidget {
  const _FilaEjercicio({required this.pautado, required this.hechas, required this.menu, required this.alPulsar});

  final Pautado pautado;
  final int hechas;
  final Widget menu;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final p = pautado, completo = hechas >= pautado.series;
    return Tarjeta(
      alPulsar: alPulsar,
      relleno: const EdgeInsets.all(8),
      radio: 28,
      hijo: Row(
        children: [
          SizedBox.square(dimension: 104, child: Dibujo(p.ejercicio)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.ejercicio.nombre, style: fuerte.copyWith(fontSize: 17, height: 1.2)),
                const SizedBox(height: 4),
                Text(p.pauta, style: texto.copyWith(fontSize: 15)),
                const SizedBox(height: 8),
                Series(hechas: hechas, total: p.series),
              ],
            ),
          ),
          if (completo) const Icon(Icons.check_circle, color: acento, semanticLabel: 'Hecho'),
          menu,
        ],
      ),
    );
  }
}

/// Una raya por serie. Las hechas se encienden.
class Series extends StatelessWidget {
  const Series({super.key, required this.hechas, required this.total});
  final int hechas, total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$hechas de $total series hechas',
    child: Row(
      children: [
        for (var i = 0; i < max(total, hechas); i++)
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 22),
              height: 6,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(color: i < hechas ? acento : linea, borderRadius: BorderRadius.circular(3)),
            ),
          ),
      ],
    ),
  );
}
