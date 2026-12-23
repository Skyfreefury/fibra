# Fibra

App móvil que crea una rutina de gimnasio a partir de un cuestionario. Cada decisión (series, repeticiones, descanso, esfuerzo) enlaza al estudio que la respalda y cada ejercicio se ve animado.

- `app/`: Flutter (Android, iOS y web). Funciona sola, sin servidor y sin conexión: el motor de reglas, los ejercicios y los estudios van dentro. La rutina y las series se guardan en el dispositivo.
- `backend/`: FastAPI con el mismo motor en Python. La app no lo necesita. Sirve de referencia: `test/motor_test.dart` comprueba que los dos dan la misma rutina.

La IA es opcional, solo está en el móvil y la APK publicada no la incluye. Se activa al compilar con `--dart-define=FIBRA_IA=true`, para uso propio. Con una clave gratuita de Gemini, elige ejercicios, orden y series. La app valida la propuesta y, si falla, usa las reglas y lo avisa. La clave se guarda cifrada en el teléfono.

## Compilar la APK

En `app/`, con el SDK de Android 36:

```
flutter build apk --release --target-platform android-arm,android-arm64
```

El resultado queda en `app/build/app/outputs/flutter-apk/app-release.apk`. Va firmada con la clave de depuración del equipo que compila. Para actualizar la app sin perder datos hay que compilar siempre con la misma clave.

## Backend

En `backend/`:

```
uv sync
copy .env.example .env
uv run uvicorn app.main:app --port 8010
```

## Pruebas

```
uv run pytest                              # en backend/
flutter test                               # en app/
flutter test --dart-define=FIBRA_IA=true   # en app/, versión con IA
uv run python -m scripts.crear_muestras    # en backend/, tras cambiar el motor de Python
```

## Límites

- Información general para adultos sanos. No sustituye a un médico ni a un entrenador.
- Los resúmenes de `backend/app/datos/estudios.json` salen de los abstracts de PubMed, no del texto completo.
- La capa gratuita de Gemini no permite ofrecer la app a usuarios del EEE, Suiza o Reino Unido. La versión web y la APK publicada van sin IA, y el backend público debe llevar `FIBRA_IA=false`.

## Créditos

- Dibujos: Everkinetic (Greg Priday), vía [kaplanz/kinase](https://github.com/kaplanz/kinase), CC BY-SA 4.0. Modificados: margen recortado.
- Tipografía Barlow: SIL Open Font License.
