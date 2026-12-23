import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/l10n/app_localizations.dart';
import 'core/theme/app_theme.dart';
import 'data/services/auth_service.dart';
import 'presentation/screens/aforo_screen.dart';
import 'presentation/screens/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(TurismoSeguroApp(sesionIniciada: await _haySesionGuardada()));
}

/// Firebase restaura la sesión guardada en el dispositivo; se espera su primer
/// estado (con un límite de tiempo) para decidir la pantalla inicial.
Future<bool> _haySesionGuardada() async {
  try {
    final usuario = await AuthService.instancia.cambiosEstadoAuth.first
        .timeout(const Duration(seconds: 3));
    return usuario != null;
  } catch (_) {
    return false;
  }
}

class TurismoSeguroApp extends StatelessWidget {
  /// Si hay una sesión guardada se abre directamente el mapa.
  final bool sesionIniciada;

  const TurismoSeguroApp({super.key, this.sesionIniciada = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: IdiomaController.localeActual,
      builder: (context, locale, _) {
        return MaterialApp(
          title: 'Turismo Seguro Cusco',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.temaClaro,
          home: sesionIniciada ? const AforoScreen() : const LoginScreen(),
        );
      },
    );
  }
}
