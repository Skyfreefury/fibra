import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ia.dart';
import '../tema.dart';

/// Activa o quita la IA. Sin clave, la rutina sale de las reglas.
class AjusteIA extends StatefulWidget {
  const AjusteIA({super.key});

  @override
  State<AjusteIA> createState() => _Estado();
}

class _Estado extends State<AjusteIA> {
  bool _activa = false;

  @override
  void initState() {
    super.initState();
    _leer();
  }

  Future<void> _leer() async {
    final clave = await Clave.leer();
    if (mounted) setState(() => _activa = clave != null);
  }

  Future<void> _pedir() async {
    var escrita = '';
    final clave = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Clave de Gemini', style: subtitulo),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Es gratis con una cuenta de Google. Se guarda cifrada en este móvil.', style: texto),
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () =>
                    launchUrl(Uri.parse('https://aistudio.google.com/api-keys'), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Crear la clave'),
              ),
              TextField(
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Pega aquí la clave'),
                onChanged: (v) => escrita = v.trim(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, escrita), child: const Text('Guardar')),
        ],
      ),
    );
    if (clave == null || clave.isEmpty) return;
    await Clave.guardar(clave);
    await _leer();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(_activa ? 'IA activada' : 'IA sin activar', style: fuerte),
      const SizedBox(height: 4),
      Text(
        _activa
            ? 'Gemini elige los ejercicios y contesta en el chat. Recibe tu objetivo, nivel, tramo de edad, minutos, rutina y lo que escribas. No recibe tu peso ni tus molestias.'
            : 'La rutina y el chat salen de las reglas de los estudios. Con una clave gratuita, Gemini los personaliza.',
        style: nota,
      ),
      TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: _activa
            ? () async {
                await Clave.borrar();
                await _leer();
              }
            : _pedir,
        child: Text(_activa ? 'Quitar la clave' : 'Activar la IA'),
      ),
    ],
  );
}
