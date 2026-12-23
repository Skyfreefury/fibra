import 'package:material_ui/material_ui.dart';

import '../almacen.dart';
import '../dibujo.dart';
import '../modelos.dart';
import '../tema.dart';
import 'ejercicio.dart';

class PantallaSesion extends StatelessWidget {
  const PantallaSesion({super.key, required this.almacen, required this.indice});

  final Almacen almacen;
  final int indice;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final s = almacen.rutina!.sesiones[indice];
      final hechas = [for (final e in s.ejercicios) almacen.deHoy(e.ejercicio.id).length];
      return Scaffold(
        appBar: AppBar(title: Text(s.nombre)),
        body: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(margen),
              child: Text('Calienta 5 minutos y haz una serie ligera antes del primer ejercicio.', style: texto),
            ),
            const Divider(),
            for (final (n, p) in s.ejercicios.indexed)
              _Tarjeta(
                pautado: p,
                hechas: hechas[n],
                alPulsar: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaEjercicio(almacen: almacen, sesion: s, inicio: n),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(margen),
            child: FilledButton(
              onPressed: hechas.every((h) => h == 0)
                  ? null
                  : () async {
                      await almacen.terminar(indice);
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

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.pautado, required this.hechas, required this.alPulsar});

  final Pautado pautado;
  final int hechas;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final p = pautado;
    final completo = hechas >= p.series;
    return Material(
      color: fondo,
      shape: const Border(bottom: BorderSide(color: linea)),
      child: InkWell(
        onTap: alPulsar,
        child: Row(
          children: [
            SizedBox.square(dimension: 128, child: Dibujo(p.ejercicio)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.ejercicio.nombre, style: subtitulo.copyWith(fontSize: 21)),
                    const SizedBox(height: 4),
                    Text(p.pauta, style: fuerte),
                    Text(
                      completo ? 'Hecho' : (hechas > 0 ? '$hechas de ${p.series} series' : 'Descanso ${p.descanso} s'),
                      style: nota.copyWith(color: hechas > 0 ? acento : suave),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Icon(completo ? Icons.check : Icons.chevron_right, color: completo ? acento : suave),
            ),
          ],
        ),
      ),
    );
  }
}
