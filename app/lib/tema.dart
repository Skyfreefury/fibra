import 'package:material_ui/material_ui.dart';

const fondo = Color(0xFF0A0A0C);
const tarjeta = Color(0xFF17171B);
const elevada = Color(0xFF24242A);
const tinta = Color(0xFFF5F5F7);
const suave = Color(0xFFA6A6AF);
const linea = Color(0xFF2E2E35);
const papel = Color(0xFFECEDE8);
const acento = Color(0xFFDDF45B);
const aviso = Color(0xFFFF9A7A);
const margen = 20.0;

const titulo = TextStyle(
  fontFamily: 'Barlow',
  fontWeight: FontWeight.w600,
  fontSize: 32,
  height: 1.08,
  letterSpacing: -0.64,
  color: tinta,
);
final subtitulo = titulo.copyWith(fontSize: 20, letterSpacing: -0.3, height: 1.2);
final cifra = titulo.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
const texto = TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w400, fontSize: 16, height: 1.42, color: tinta);
final fuerte = texto.copyWith(fontWeight: FontWeight.w600);
final nota = texto.copyWith(fontSize: 14, color: suave);

/// Color del resplandor de una sesión.
Color colorSesion(String nombre) => switch (nombre) {
  _ when nombre.startsWith('Torso') => const Color(0xFF1C63C4),
  _ when nombre.startsWith('Pierna') => const Color(0xFF14805C),
  _ when nombre.startsWith('Empuje') => const Color(0xFFB92D28),
  _ when nombre.startsWith('Tracción') => const Color(0xFF6B36C2),
  _ when nombre.endsWith('B') => const Color(0xFF1C63C4),
  _ when nombre.endsWith('C') => const Color(0xFFB5491A),
  _ => const Color(0xFF14805C),
};

ThemeData tema() {
  const pildora = StadiumBorder();
  final redondo = RoundedRectangleBorder(borderRadius: BorderRadius.circular(28));
  return ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Barlow',
    scaffoldBackgroundColor: fondo,
    colorScheme: const ColorScheme.dark(
      primary: acento,
      onPrimary: fondo,
      secondary: tinta,
      surface: fondo,
      onSurface: tinta,
      onSurfaceVariant: suave,
      error: aviso,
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
    ),
    dividerTheme: const DividerThemeData(color: linea, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: pildora,
        minimumSize: const Size(64, 56),
        backgroundColor: tinta,
        foregroundColor: fondo,
        textStyle: fuerte.copyWith(fontSize: 17),
        disabledBackgroundColor: elevada,
        disabledForegroundColor: suave,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: pildora,
        foregroundColor: tinta,
        minimumSize: const Size(56, 56),
        side: const BorderSide(color: linea),
        textStyle: fuerte,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: pildora,
        foregroundColor: tinta,
        minimumSize: const Size(48, 48),
        textStyle: fuerte,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tarjeta,
      hintStyle: texto.copyWith(color: suave),
      labelStyle: texto.copyWith(color: suave),
      errorStyle: nota.copyWith(color: aviso),
      errorMaxLines: 2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: acento, width: 2),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: tarjeta,
      showDragHandle: true,
      dragHandleColor: suave,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: tarjeta, shape: redondo),
    popupMenuTheme: PopupMenuThemeData(
      color: elevada,
      textStyle: texto,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: elevada,
      contentTextStyle: texto,
      actionTextColor: acento,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
