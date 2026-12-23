import 'package:material_ui/material_ui.dart';

const fondo = Color(0xFFF6F8F7);
const tinta = Color(0xFF0F0E12);
const suave = Color(0xFF5C605E);
const linea = Color(0xFFD9DCDB);
const acento = Color(0xFFC93A05);
const margen = 20.0;

const titulo = TextStyle(
  fontFamily: 'BarlowCondensed',
  fontWeight: FontWeight.w600,
  fontSize: 34,
  height: 1.05,
  color: tinta,
);
final subtitulo = titulo.copyWith(fontSize: 24);
final cifra = titulo.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
const texto = TextStyle(fontFamily: 'Barlow', fontSize: 16, height: 1.4, color: tinta);
final fuerte = texto.copyWith(fontWeight: FontWeight.w600);
final nota = texto.copyWith(fontSize: 14, color: suave);

ThemeData tema() {
  const recto = RoundedRectangleBorder();
  return ThemeData(
    fontFamily: 'Barlow',
    scaffoldBackgroundColor: fondo,
    colorScheme: const ColorScheme.light(
      primary: acento,
      onPrimary: Colors.white,
      secondary: tinta,
      surface: fondo,
      onSurface: tinta,
      outline: linea,
    ),
    textTheme: TextTheme(bodyLarge: texto, bodyMedium: texto, titleLarge: subtitulo),
    appBarTheme: AppBarTheme(
      backgroundColor: fondo,
      foregroundColor: tinta,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: subtitulo,
      shape: const Border(bottom: BorderSide(color: linea)),
    ),
    dividerTheme: const DividerThemeData(color: linea, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: recto,
        minimumSize: const Size(64, 56),
        textStyle: fuerte.copyWith(fontSize: 17),
        disabledBackgroundColor: linea,
        disabledForegroundColor: suave,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: recto,
        foregroundColor: tinta,
        minimumSize: const Size(56, 56),
        side: const BorderSide(color: tinta),
        textStyle: fuerte,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: recto,
        foregroundColor: tinta,
        minimumSize: const Size(48, 48),
        textStyle: fuerte,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: fondo, shape: recto),
    dialogTheme: const DialogThemeData(backgroundColor: fondo, shape: recto),
  );
}
