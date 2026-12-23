import 'package:material_ui/material_ui.dart';

import '../ajustes.dart';
import '../almacen.dart';
import '../dibujo.dart';
import '../modelos.dart';
import '../piezas.dart';
import '../tema.dart';

/// Aplica los cambios y ofrece deshacerlos. Si no se puede, explica por qué.
Future<bool> aplicar(BuildContext context, Almacen a, List<Cambio> cambios) async {
  final avisos = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  try {
    final antes = a.rutina!.json;
    final (perfil, rutina) = ajustar(a.motor, a.perfil!, antes, cambios);
    await a.ajustar(perfil, rutina);
    avisos.showSnackBar(
      SnackBar(
        persist: false,
        content: Text(diferencias(antes, rutina).firstOrNull ?? 'Sin cambios.'),
        action: SnackBarAction(label: 'Deshacer', onPressed: a.deshacer),
      ),
    );
    return true;
  } on ErrorAjuste catch (e) {
    avisos.showSnackBar(SnackBar(content: Text(e.mensaje)));
    return false;
  }
}

/// Menú de un ejercicio dentro de su sesión.
class MenuEjercicio extends StatelessWidget {
  const MenuEjercicio({super.key, required this.almacen, required this.sesion, required this.pautado, this.alCambiar});

  final Almacen almacen;
  final int sesion;
  final Pautado pautado;
  final VoidCallback? alCambiar;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Cambiar ${pautado.ejercicio.nombre}',
    icon: const Icon(Icons.more_horiz, color: suave),
    onSelected: (accion) async {
      final id = pautado.ejercicio.id;
      Cambio? c;
      if (accion == 'cambiar') {
        final s = sesionesDe(almacen.rutina!.json)[sesion], e = almacen.motor.ejercicio(id);
        final nuevo = await elegirEjercicio(
          context,
          'Cambiar ${pautado.ejercicio.nombre}',
          alternativas(almacen.motor, almacen.perfil!, s, e, todas: true),
        );
        if (nuevo != null) c = {'tipo': 'cambiar', 'id': id, 'por': nuevo, 'sesion': sesion};
      } else {
        c = switch (accion) {
          'quitar' => {'tipo': 'quitar', 'id': id, 'sesion': sesion},
          'excluir' => {'tipo': 'excluir', 'id': id},
          _ => {'tipo': 'series', 'id': id, 'valor': accion == 'mas' ? 1 : -1, 'sesion': sesion},
        };
      }
      if (c != null && context.mounted && await aplicar(context, almacen, [c])) alCambiar?.call();
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'cambiar', child: Text('Cambiar por otro')),
      PopupMenuItem(value: 'mas', child: Text('Una serie más')),
      PopupMenuItem(value: 'menos', child: Text('Una serie menos')),
      PopupMenuItem(value: 'quitar', child: Text('Quitar de esta sesión')),
      PopupMenuItem(value: 'excluir', child: Text('No quiero verlo más')),
    ],
  );
}

Future<void> anadirEjercicio(BuildContext context, Almacen a, int sesion) async {
  final puestos = {for (final e in a.rutina!.sesiones[sesion].ejercicios) e.ejercicio.id};
  final libres = a.motor.candidatos(a.perfil!).where((e) => !puestos.contains(e['id'])).toList();
  final id = await elegirEjercicio(context, 'Añadir ejercicio', libres, filtro: true);
  if (id == null || !context.mounted) return;
  await aplicar(context, a, [
    {'tipo': 'anadir', 'id': id, 'sesion': sesion},
  ]);
}

/// Hoja con dibujos para elegir un ejercicio. Devuelve su id.
Future<String?> elegirEjercicio(BuildContext context, String nombre, List<Json> opciones, {bool filtro = false}) {
  final presentes = [
    for (final m in musculos.keys)
      if (opciones.any((e) => e['musculo'] == m)) m,
  ];
  var elegido = presentes.firstOrNull;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (_) => StatefulBuilder(
      builder: (context, cambiar) {
        final lista = filtro ? opciones.where((e) => e['musculo'] == elegido).toList() : opciones;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          maxChildSize: 0.95,
          builder: (_, control) => ListView(
            controller: control,
            padding: const EdgeInsets.fromLTRB(margen, 4, margen, 32),
            children: [
              Text(nombre, style: titulo.copyWith(fontSize: 26)),
              const SizedBox(height: 16),
              if (filtro)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in presentes)
                        Pildora(musculos[m]!, marcada: m == elegido, alPulsar: () => cambiar(() => elegido = m)),
                    ],
                  ),
                ),
              if (lista.isEmpty) const Text('No hay otro ejercicio parecido con tu material.', style: texto),
              for (final e in lista)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Tarjeta(
                    color: elevada,
                    relleno: const EdgeInsets.all(8),
                    alPulsar: () => Navigator.pop(context, e['id'] as String),
                    hijo: Row(
                      children: [
                        SizedBox.square(dimension: 76, child: Dibujo(Ejercicio(e), animado: false)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e['nombre'] as String, style: fuerte),
                              Text(musculos[e['musculo']]!, style: nota),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
