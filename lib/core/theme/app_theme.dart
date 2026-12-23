import 'package:flutter/material.dart';
import '../../domain/models/nivel_aforo.dart';

/// Paleta visual y tema centralizado de Turismo Seguro Cusco.
///
/// Usa una base Azul Noche Andino (`#0F1E2E`) coherente con el ícono oficial,
/// acento azul moderno (`#1E40AF`), fondos claros suaves (`#F4F7FB`) y
/// tipografía Slate de alto contraste (`#0F172A` / `#475569`).
class AppTheme {
  AppTheme._();

  // --- Colores de marca y superficie ---
  static const Color colorPrimario = Color(0xFF0F1E2E);
  static const Color colorAcento = Color(0xFF1E40AF);
  static const Color colorOscuroSplash = Color(0xFF0F1E2E);
  static const Color fondoClaro = Color(0xFFF4F7FB);
  static const Color superficieBlanca = Color(0xFFFFFFFF);
  static const Color bordeSuave = Color(0xFFE2E8F0);
  static const Color bordeInput = Color(0xFFCBD5E1);

  // --- Tipografía ---
  static const Color textoPrincipal = Color(0xFF0F172A);
  static const Color textoSecundario = Color(0xFF475569);
  static const Color textoTerciario = Color(0xFF64748B);

  // --- Semáforo de aforo ---
  static const Color colorOptimo = Color(0xFF15803D);
  static const Color colorModerado = Color(0xFFD97706);
  static const Color colorSaturado = Color(0xFFDC2626);

  /// Devuelve el color semafórico asociado a un [NivelAforo].
  static Color colorPorNivelAforo(NivelAforo nivel) {
    switch (nivel) {
      case NivelAforo.saturado:
        return Colors.red;
      case NivelAforo.moderado:
        return Colors.orange;
      case NivelAforo.optimo:
        return Colors.green;
    }
  }

  /// Tema Material 3 moderno compartido por toda la aplicación.
  static ThemeData get temaClaro {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: colorAcento,
      primary: colorPrimario,
      secondary: colorAcento,
      surface: superficieBlanca,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: fondoClaro,
      appBarTheme: const AppBarTheme(
        backgroundColor: colorPrimario,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: superficieBlanca,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: bordeSuave),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: superficieBlanca,
        labelStyle: const TextStyle(color: textoSecundario, fontSize: 14),
        hintStyle: const TextStyle(color: textoTerciario, fontSize: 13.5),
        prefixIconColor: textoSecundario,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: bordeInput),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: bordeInput),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: colorAcento, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: colorSaturado),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorPrimario,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorPrimario,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textoPrincipal,
          backgroundColor: superficieBlanca,
          side: const BorderSide(color: bordeInput),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorAcento,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
