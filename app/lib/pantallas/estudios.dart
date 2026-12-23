import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../modelos.dart';
import '../tema.dart';

/// Hoja con la explicación de una decisión y sus estudios.
void verEstudios(BuildContext context, String nombre, String valor, String explicacion, List<Estudio> estudios) =>
    showModalBottomSheet<void>(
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
          padding: const EdgeInsets.fromLTRB(margen, 4, margen, 32),
          children: [
            Text(nombre, style: nota),
            Text(valor, style: titulo.copyWith(fontSize: 26)),
            const SizedBox(height: 12),
            Text(explicacion, style: texto),
            for (final e in estudios) ...[
              const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider()),
              Text(e.cita, style: subtitulo),
              Text('${e.tipo}. ${e.revista}.', style: nota),
              const SizedBox(height: 10),
              Text(e.hallazgo, style: texto),
              const SizedBox(height: 10),
              Text('Límite: ${e.limite}', style: texto.copyWith(color: suave)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: acento),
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
