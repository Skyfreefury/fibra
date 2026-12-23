import 'package:material_ui/material_ui.dart';

import 'almacen.dart';
import 'ia.dart';
import 'pantallas/cuestionario.dart';
import 'pantallas/rutina.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(Fibra(almacen: await Almacen.abrir()));
}

class Fibra extends StatelessWidget {
  const Fibra({super.key, required this.almacen, this.crear = crearRutina});

  final Almacen almacen;
  final CrearRutina crear;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fibra',
      debugShowCheckedModeBanner: false,
      theme: tema(),
      // En pantallas anchas la app conserva el ancho de un móvil.
      builder: (_, hijo) => ColoredBox(
        color: Colors.black,
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: hijo),
        ),
      ),
      home: ListenableBuilder(
        listenable: almacen,
        builder: (_, _) => almacen.rutina == null
            ? PantallaCuestionario(almacen: almacen, crear: crear)
            : PantallaRutina(almacen: almacen, crear: crear),
      ),
    );
  }
}
