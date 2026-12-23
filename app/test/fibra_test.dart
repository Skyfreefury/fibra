import 'dart:convert';
import 'dart:io';

import 'package:fibra/almacen.dart';
import 'package:fibra/ia.dart';
import 'package:fibra/main.dart';
import 'package:fibra/modelos.dart';
import 'package:fibra/motor.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Respuesta real del backend, guardada en test/datos.
final Json datos = jsonDecode(File('test/datos/rutina.json').readAsStringSync()) as Json;

/// El perfil con el que se creó: le faltan las preguntas de la 1.1.
const perfilGuardado = {
  'objetivo': 'hipertrofia', 'nivel': 2, 'dias': 4, 'minutos': 60, 'edad': 25, 'molestias': <String>[], //
  'material': ['barra', 'mancuernas', 'banco', 'poleas', 'maquinas', 'barra_dominadas', 'bandas'],
};

Future<Almacen> preparar(WidgetTester t, {bool conRutina = false, CrearRutina? crear}) async {
  t.view.physicalSize = const Size(375, 812);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({
    if (conRutina) ...{'rutina': jsonEncode(datos), 'perfil': jsonEncode(perfilGuardado)},
  });
  final a = await Almacen.abrir();
  await t.pumpWidget(Fibra(almacen: a, crear: crear ?? (_) async => datos));
  return a;
}

Future<void> pulsar(WidgetTester t, String texto) async {
  final f = find.text(texto).first;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> hastaLaEdad(WidgetTester t) async {
  await pulsar(t, 'Ganar músculo');
  await pulsar(t, 'Seguir');
  await pulsar(t, 'Empiezo ahora');
  await pulsar(t, 'Seguir');
  await pulsar(t, 'L');
  await pulsar(t, 'J');
  await pulsar(t, 'Seguir');
  await t.enterText(find.byKey(const Key('edad')), '25');
  await t.pump();
}

Future<void> seguir(WidgetTester t, int veces) async {
  for (var i = 0; i < veces; i++) {
    await pulsar(t, 'Seguir');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Fuera de testWidgets, donde los archivos sí se pueden leer.
  setUpAll(Motor.abrir);

  testWidgets('el cuestionario envía el perfil y abre la rutina', (t) async {
    Json? enviado;
    await preparar(
      t,
      crear: (p) async {
        enviado = p;
        return datos;
      },
    );
    await hastaLaEdad(t);
    await t.enterText(find.byKey(const Key('peso')), '72,5');
    await pulsar(t, 'No, nada de eso');
    await seguir(t, 1);
    await pulsar(t, 'Bíceps');
    await seguir(t, 1);
    await pulsar(t, 'Más ejercicios');
    await seguir(t, 1);
    await pulsar(t, 'Gimnasio completo');
    await seguir(t, 1);
    await pulsar(t, 'Rodilla');
    await seguir(t, 1);
    final evitar = find.byTooltip('Evitar Press inclinado con mancuernas');
    await t.scrollUntilVisible(evitar, 200, scrollable: find.byType(Scrollable).first);
    await t.tap(evitar);
    await t.pump();
    await seguir(t, 1);
    await pulsar(t, 'Menos de 6 horas');
    await pulsar(t, 'Crear mi rutina');
    expect(enviado, {
      ...perfilGuardado,
      'nivel': 1,
      'dias': 2,
      'dias_semana': [1, 4],
      'peso': 72.5,
      'prioridad': ['biceps'],
      'variedad': 'variado',
      'molestias': ['rodilla'],
      'favoritos': <String>[],
      'excluidos': ['0080'],
      'sueno': 'menos6',
      'actividad': 'media',
      'alerta_medica': false,
    });
    expect(find.text('Empezar'), findsOneWidget);
  });

  testWidgets('la clave de la IA se guarda y se quita', (t) async {
    await preparar(t);
    await hastaLaEdad(t);
    await pulsar(t, 'No, nada de eso');
    await seguir(t, 6);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await t.pump();
    await pulsar(t, 'Activar la IA');
    await t.enterText(find.byType(TextField), ' clave-de-prueba ');
    await pulsar(t, 'Guardar');
    expect(await Clave.leer(), 'clave-de-prueba');
    expect(find.text('IA activada'), findsOneWidget);
    await pulsar(t, 'Quitar la clave');
    expect(await Clave.leer(), isNull);
  }, skip: !hayIA);

  testWidgets('la versión pública no ofrece la IA', (t) async {
    await preparar(t);
    await hastaLaEdad(t);
    await pulsar(t, 'No, nada de eso');
    await seguir(t, 6);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await t.pump();
    expect(find.text('Mucho'), findsOneWidget);
    expect(find.text('Crear mi rutina'), findsOneWidget);
    expect(find.text('Activar la IA'), findsNothing);
  }, skip: hayIA);

  testWidgets('una alerta médica no deja seguir', (t) async {
    await preparar(t);
    await hastaLaEdad(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await t.pump();
    await pulsar(t, 'Sí, alguna de esas');
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('un fallo al crear se muestra y conserva las respuestas', (t) async {
    await preparar(t, crear: (_) async => throw Exception('fallo'));
    await hastaLaEdad(t);
    await pulsar(t, 'No, nada de eso');
    await seguir(t, 6);
    await pulsar(t, 'Crear mi rutina');
    expect(find.textContaining('No se ha podido'), findsOneWidget);
    expect(find.text('Crear mi rutina'), findsOneWidget);
  });

  testWidgets('apuntar series guarda, descansa y pasa al siguiente ejercicio', (t) async {
    final a = await preparar(t, conRutina: true);
    await pulsar(t, 'Empezar');
    final p = a.rutina!.sesiones.first.ejercicios.first;
    await pulsar(t, p.ejercicio.nombre);
    for (var i = 0; i < p.series; i++) {
      await pulsar(t, 'Apuntar serie');
    }
    expect(a.deHoy(p.ejercicio.id), hasLength(p.series));
    expect(find.text('Saltar'), findsOneWidget);
    await pulsar(t, 'Saltar');
    await pulsar(t, 'Siguiente ejercicio');
    expect(find.text('2 de ${a.rutina!.sesiones.first.ejercicios.length}'), findsOneWidget);
    // Lo apuntado sobrevive a cerrar la app.
    expect((await Almacen.abrir()).deHoy(p.ejercicio.id), hasLength(p.series));
  });

  testWidgets('el peso se puede escribir con coma', (t) async {
    final a = await preparar(t, conRutina: true);
    await pulsar(t, 'Empezar');
    final p = a.rutina!.sesiones.first.ejercicios.firstWhere((e) => e.ejercicio.conCarga);
    await pulsar(t, p.ejercicio.nombre);
    await pulsar(t, '0');
    await t.enterText(find.byType(TextField), '82,5');
    await pulsar(t, 'Guardar');
    await pulsar(t, 'Apuntar serie');
    expect(a.deHoy(p.ejercicio.id).single.peso, 82.5);
  });

  testWidgets('cada decisión enseña sus estudios', (t) async {
    await preparar(t, conRutina: true);
    await t.scrollUntilVisible(find.text('Volumen semanal'), 300, scrollable: find.byType(Scrollable).first);
    await pulsar(t, 'Volumen semanal');
    expect(find.text('Currier et al., 2026'), findsOneWidget);
  });

  testWidgets('con texto grande no se desborda nada', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final a = await preparar(t, conRutina: true);
    await pulsar(t, 'Empezar');
    await pulsar(t, a.rutina!.sesiones.first.ejercicios.first.ejercicio.nombre);
    await pulsar(t, 'Apuntar serie');
    expect(t.takeException(), isNull);
    await pulsar(t, 'Saltar');
    await t.tap(find.byTooltip('Preguntar al entrenador'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await pulsar(t, 'Añade un ejercicio de bíceps');
    expect(find.text('Aplicar'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('las marcas solo se piden a quien ya entrena con barra', (t) async {
    Json? enviado;
    await preparar(
      t,
      crear: (p) async {
        enviado = p;
        return datos;
      },
    );
    await pulsar(t, 'Ganar fuerza');
    await seguir(t, 1);
    await pulsar(t, 'Llevo años');
    await seguir(t, 1);
    await pulsar(t, 'L');
    await pulsar(t, 'V');
    await seguir(t, 1);
    await t.enterText(find.byKey(const Key('edad')), '30');
    await pulsar(t, 'No, nada de eso');
    await seguir(t, 3);
    await pulsar(t, 'Barra y discos');
    await seguir(t, 4);
    await t.enterText(find.byType(TextField).at(0), '100');
    await t.pump();
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await t.enterText(find.byType(TextField).at(1), '5');
    await pulsar(t, 'Crear mi rutina');
    expect(enviado!['marcas'], {
      '0042': {'peso': 100.0, 'reps': 5},
    });
  });

  testWidgets('el chat explica, propone, aplica y deshace', (t) async {
    final a = await preparar(t, conRutina: true);
    final antes = a.rutina!.series['biceps']!;
    await pulsar(t, 'Pregunta o cambia algo');
    await t.enterText(find.byType(TextField), 'xq solo un ejercicio de bicep');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Ejercicios directos de bíceps'), findsOneWidget);
    await pulsar(t, 'Añade un ejercicio de bíceps');
    expect(a.rutina!.series['biceps'], antes);
    await pulsar(t, 'Aplicar');
    expect(a.rutina!.series['biceps'], antes + 3);
    expect((await Almacen.abrir()).rutina!.series['biceps'], antes + 3);
    await pulsar(t, 'Deshacer');
    expect(a.rutina!.series['biceps'], antes);
    expect((await Almacen.abrir()).chat, isNotEmpty);
  });

  testWidgets('el menú cambia un ejercicio con la pantalla abierta', (t) async {
    final a = await preparar(t, conRutina: true);
    await pulsar(t, 'Empezar');
    final p = a.rutina!.sesiones.first.ejercicios.first.ejercicio;
    await pulsar(t, p.nombre);
    await t.tap(find.byTooltip('Cambiar ${p.nombre}'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await pulsar(t, 'No quiero verlo más');
    final nuevo = a.rutina!.sesiones.first.ejercicios.first.ejercicio;
    expect(nuevo.id, isNot(p.id));
    expect(find.text(nuevo.nombre), findsWidgets);
    expect(a.perfil!['excluidos'], [p.id]);
  });

  testWidgets('se puede añadir un ejercicio a la sesión', (t) async {
    final a = await preparar(t, conRutina: true);
    await pulsar(t, 'Empezar');
    final n = a.rutina!.sesiones.first.ejercicios.length;
    await t.scrollUntilVisible(find.text('Añadir ejercicio'), 300, scrollable: find.byType(Scrollable).first);
    await pulsar(t, 'Añadir ejercicio');
    await pulsar(t, 'Bíceps');
    await pulsar(t, 'Curl martillo');
    expect(a.rutina!.sesiones.first.ejercicios, hasLength(n + 1));
  });

  test('el peso sube solo si se completa todo', () {
    final p = Rutina(datos).sesiones.first.ejercicios.firstWhere((e) => e.ejercicio.conCarga);
    final llenas = List.filled(p.series, Serie(40, p.repsMax));
    expect(pesoSugerido(p, llenas), 42.5);
    expect(pesoSugerido(p, [...llenas.skip(1), Serie(40, p.repsMax - 1)]), 40);
    expect(pesoSugerido(p, llenas.sublist(1)), 40);
    expect(pesoSugerido(p, const []), isNull);
  });
}
