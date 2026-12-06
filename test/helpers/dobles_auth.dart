import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_mocks/google_sign_in_mocks.dart';

/// Doble de Google Sign-In que, a diferencia de [MockGoogleSignIn],
/// también simula el cierre de sesión.
class GoogleSignInDePrueba extends MockGoogleSignIn {
  bool sesionCerrada = false;

  @override
  Future<GoogleSignInAccount?> signOut() async {
    sesionCerrada = true;
    return null;
  }
}

/// Doble de Google Sign-In cuyo selector de cuentas falla con [error].
class GoogleSignInQueFalla extends GoogleSignInDePrueba {
  final Object error;
  GoogleSignInQueFalla(this.error);

  @override
  Future<GoogleSignInAccount?> signIn() async => throw error;
}
