import 'package:material_ui/material_ui.dart';

import '../almacen.dart';
import '../dibujo.dart';
import '../ia.dart';
import '../modelos.dart';
import '../piezas.dart';
import '../tema.dart';
import 'chat.dart';
import 'cuestionario.dart';
import 'estudios.dart';
import 'sesion.dart';

const diasSemana = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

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

  void _rehacer(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PantallaCuestionario(almacen: almacen, crear: crear),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = almacen.rutina!, perfil = almacen.perfil!;
    final maximo = r.series.values.fold(1.0, (a, b) => a > b ? a : b);
    final dias = (perfil['dias_semana'] as List?)?.cast<int>() ?? const [];
    final previstas = r.sesiones.expand((s) => s.ejercicios).fold(0, (t, e) => t + e.series);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: margen,
        title: Text('Fibra', style: titulo.copyWith(fontSize: 24)),
        actions: [
          Pildora('Mis datos', icono: Icons.tune, color: tarjeta, alPulsar: () => _rehacer(context)),
          const SizedBox(width: margen),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(margen, 8, margen, 24),
        children: [
          _Siguiente(sesion: r.sesiones[almacen.siguiente], alEmpezar: () => _abrir(context, almacen.siguiente)),
          const SizedBox(height: 12),
          _Semana(
            entrenados: almacen.diasEntrenados.length,
            dias: r.sesiones.length,
            series: almacen.seriesSemana,
            previstas: previstas,
          ),
          if (perfil['variedad'] == null) ...[
            const SizedBox(height: 12),
            Tarjeta(
              alPulsar: () => _rehacer(context),
              hijo: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hay preguntas nuevas', style: fuerte.copyWith(color: acento)),
                        const SizedBox(height: 2),
                        const Text('Músculos prioritarios, gustos, descanso y marcas para afinar tu rutina.'),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right, color: suave),
                ],
              ),
            ),
          ],
          for (final a in r.avisos)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 20, color: aviso),
                  const SizedBox(width: 12),
                  Expanded(child: Text(a, style: texto.copyWith(fontSize: 15))),
                ],
              ),
            ),
          _Seccion('Tu semana', r.resumen),
          for (final (n, s) in r.sesiones.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _FilaSesion(
                sesion: s,
                dia: dias.length == r.sesiones.length ? diasSemana[dias[n] - 1] : null,
                alPulsar: () => _abrir(context, n),
              ),
            ),
          const _Seccion('Series por músculo', 'Cada semana. Toca un músculo para saber por qué.'),
          Tarjeta(
            relleno: const EdgeInsets.symmetric(vertical: 8),
            radio: 28,
            hijo: Column(
              children: [
                for (final e in r.series.entries)
                  InkWell(
                    onTap: () => abrirChat(
                      context,
                      almacen,
                      pregunta: '¿Por qué tengo ese trabajo de ${musculos[e.key]!.toLowerCase()}?',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      child: Row(
                        children: [
                          SizedBox(width: 92, child: Text(musculos[e.key]!, style: texto)),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: LinearProgressIndicator(
                                value: e.value / maximo,
                                minHeight: 10,
                                color: _prioridad(perfil).contains(e.key) ? acento : tinta,
                                backgroundColor: linea,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 46,
                            child: Text(
                              numero(e.value),
                              textAlign: TextAlign.right,
                              style: cifra.copyWith(fontSize: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const _Seccion('Por qué esta rutina', 'Toca cada decisión para ver los estudios.'),
          for (final d in r.decisiones)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Tarjeta(
                alPulsar: () => verEstudios(context, d.titulo, d.valor, d.explicacion, [
                  for (final id in d.estudios) r.estudios[id]!,
                ]),
                hijo: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.titulo, style: nota),
                          Text(d.valor, style: fuerte.copyWith(fontSize: 17)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: suave),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 24, 4, 16),
            child: Text(
              '${r.deIA ? 'La IA eligió los ejercicios. Las repeticiones, el esfuerzo y el descanso salen de los estudios.' : 'Rutina creada con las reglas de los estudios, sin IA.'} '
              'Fibra da información general y no sustituye a un profesional. Para si notas dolor.\n\n'
              'Dibujos: Everkinetic (Greg Priday), CC BY-SA 4.0, con el margen recortado y el tono cambiado.',
              style: nota,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(margen, 8, margen, 16),
          child: BarraChat(almacen: almacen),
        ),
      ),
    );
  }

  static List<String> _prioridad(Json perfil) => (perfil['prioridad'] as List?)?.cast<String>() ?? const [];
}

class _Siguiente extends StatelessWidget {
  const _Siguiente({required this.sesion, required this.alEmpezar});

  final Sesion sesion;
  final VoidCallback alEmpezar;

  @override
  Widget build(BuildContext context) => Resplandor(
    color: colorSesion(sesion.nombre),
    hijo: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Te toca', style: nota.copyWith(color: tinta)),
        Text(sesion.nombre, style: titulo.copyWith(fontSize: 34)),
        const SizedBox(height: 16),
        SizedBox(height: 170, child: Dibujo(sesion.ejercicios.first.ejercicio)),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Puntos('${sesion.minutos}', lectura: '${sesion.minutos} minutos,'),
            const SizedBox(width: 12),
            Expanded(
              child: Text('min\n${sesion.ejercicios.length} ejercicios', style: nota.copyWith(color: tinta)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(onPressed: alEmpezar, child: const Text('Empezar')),
      ],
    ),
  );
}

/// Días entrenados y series apuntadas desde el lunes.
class _Semana extends StatelessWidget {
  const _Semana({required this.entrenados, required this.dias, required this.series, required this.previstas});
  final int entrenados, dias, series, previstas;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (hecho, total, nombre, que) in [
          (entrenados, dias, 'Días', 'días entrenados'),
          (series, previstas, 'Series', 'series hechas'),
        ]) ...[
          if (nombre == 'Series') const SizedBox(width: 12),
          Expanded(
            child: Tarjeta(
              radio: 28,
              hijo: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(nombre, style: fuerte.copyWith(fontSize: 15)),
                  ),
                  const SizedBox(height: 8),
                  Dial(
                    avance: hecho / total,
                    lado: 108,
                    rayas: 32,
                    color: acento,
                    hijo: Puntos('$hecho', alto: 30, lectura: '$hecho de $total $que esta semana'),
                  ),
                  ExcludeSemantics(
                    child: Text('de $total esta semana', textAlign: TextAlign.center, style: nota),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.nombre, this.detalle);
  final String nombre, detalle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 36, 4, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(nombre, style: titulo.copyWith(fontSize: 26))),
        const SizedBox(height: 4),
        Text(detalle, style: texto.copyWith(color: suave)),
      ],
    ),
  );
}

class _FilaSesion extends StatelessWidget {
  const _FilaSesion({required this.sesion, required this.alPulsar, this.dia});
  final Sesion sesion;
  final String? dia;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => Tarjeta(
    alPulsar: alPulsar,
    relleno: const EdgeInsets.all(8),
    radio: 28,
    hijo: Row(
      children: [
        SizedBox.square(dimension: 76, child: Dibujo(sesion.ejercicios.first.ejercicio, animado: false)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (dia != null) Text(dia!, style: nota),
              Text(sesion.nombre, style: subtitulo),
              Text('${sesion.ejercicios.length} ejercicios, ${sesion.minutos} min', style: nota),
            ],
          ),
        ),
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: Color.lerp(colorSesion(sesion.nombre), tinta, .25), shape: BoxShape.circle),
        ),
        const SizedBox(width: 12),
      ],
    ),
  );
}
