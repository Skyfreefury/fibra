import 'dart:convert';
import 'dart:io';

import 'package:fibra/almacen.dart';
import 'package:fibra/ia.dart';
import 'package:fibra/main.dart';
import 'package:fibra/modelos.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Respuesta real del backend, guardada en test/datos.
final Json datos = jsonDecode(File('test/datos/rutina.json').readAsStringSync()) as Json;

Future<Almacen> preparar(WidgetTester t, {bool conRutina = false, CrearRutina? crear}) async {
  t.view.physicalSize = const Size(375, 812);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({if (conRutina) 'rutina': jsonEncode(datos)});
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
  await pulsar(t, 'Seguir');
  await t.enterText(find.byType(TextField), '25');
  await t.pump();
}

void main() {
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
    await pulsar(t, 'No, nada de eso');
    await pulsar(t, 'Seguir');
    await pulsar(t, 'Gimnasio completo');
    await pulsar(t, 'Seguir');
    await pulsar(t, 'Rodilla');
    await pulsar(t, 'Crear mi rutina');
    expect(enviado!['edad'], 25);
    expect(enviado!['material'], hasLength(7));
    expect(enviado!['molestias'], ['rodilla']);
    expect(find.text('Empezar'), findsOneWidget);
  });

  testWidgets('la clave de la IA se guarda y se quita', (t) async {
    await preparar(t);
    await hastaLaEdad(t);
    await pulsar(t, 'No, nada de eso');
    await pulsar(t, 'Seguir');
    await pulsar(t, 'Seguir');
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
    await pulsar(t, 'Seguir');
    await pulsar(t, 'Seguir');
    expect(find.text('Crear mi rutina'), findsOneWidget);
    expect(find.text('Activar la IA'), findsNothing);
  }, skip: hayIA);

  testWidgets('una alerta médica no deja seguir', (t) async {
    await preparar(t);
    await hastaLaEdad(t);
    await pulsar(t, 'Sí, alguna de esas');
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('un fallo al crear se muestra y conserva las respuestas', (t) async {
    await preparar(t, crear: (_) async => throw Exception('fallo'));
    await hastaLaEdad(t);
    await pulsar(t, 'No, nada de eso');
    await pulsar(t, 'Seguir');
    await pulsar(t, 'Seguir');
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
    expect(t.takeException(), isNull);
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
