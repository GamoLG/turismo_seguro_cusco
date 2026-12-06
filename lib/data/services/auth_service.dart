import '../../domain/models/usuario_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Excepción personalizada para errores del flujo de autenticación.
class AuthException implements Exception {
  final String mensaje;
  final String? codigo;

  AuthException(this.mensaje, {this.codigo});

  @override
  String toString() => mensaje;
}

/// Servicio de Autenticación de Turismo Seguro Cusco.
///
/// Gestiona operaciones con Firebase Authentication y Google Sign-In.
class AuthService {
  /// Las dependencias se inyectan para poder sustituirlas por dobles de prueba.
  /// Si se omiten, se usan las instancias reales de Firebase y Google.
  AuthService({FirebaseAuth? auth, GoogleSignIn? googleSignIn})
      : _authInyectado = auth,
        _googleSignInInyectado = googleSignIn;

  static AuthService _instancia = AuthService();

  /// Instancia compartida (Singleton) usada por las pantallas.
  static AuthService get instancia => _instancia;

  /// Permite a las pruebas reemplazar la instancia compartida.
  @visibleForTesting
  static set instancia(AuthService servicio) => _instancia = servicio;

  final FirebaseAuth? _authInyectado;
  final GoogleSignIn? _googleSignInInyectado;

  // Inicialización perezosa: Firebase solo se toca cuando realmente se usa.
  late final FirebaseAuth _auth = _authInyectado ?? FirebaseAuth.instance;
  late final GoogleSignIn _googleSignIn = _googleSignInInyectado ?? GoogleSignIn();

  /// Ahora Firebase está conectado y configurado en el proyecto.
  bool get tieneBackendConectado => true;

  /// Retorna el usuario actualmente autenticado en Firebase, si existe.
  User? get usuarioFirebaseActual => _auth.currentUser;

  /// ID token (JWT) de Firebase del usuario actual, usado para autorizar
  /// peticiones a Supabase. Retorna null si no hay sesión activa.
  Future<String?> obtenerTokenId() async => _auth.currentUser?.getIdToken();

  /// Stream para escuchar cambios en la sesión de autenticación.
  Stream<User?> get cambiosEstadoAuth => _auth.authStateChanges();

  /// Inicia sesión mediante selector nativo de Google y credenciales federadas de Firebase.
  Future<UsuarioModel> iniciarSesionConGoogle() async {
    try {
      // 1. Abrir diálogo de selección de cuentas de Google
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw AuthException('Operación cancelada por el usuario.', codigo: 'CANCELADO');
      }

      // 2. Obtener tokens de autenticación OAuth
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // 3. Crear la credencial federada para Firebase
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 4. Autenticar en Firebase con la credencial
      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      final User? firebaseUser = userCredential.user;

      if (firebaseUser == null) {
        throw AuthException('No se pudo obtener la información de la cuenta.', codigo: 'ERROR_USUARIO');
      }

      // 5. Mapear al modelo de dominio de la aplicación
      return UsuarioModel(
        id: firebaseUser.uid,
        nombreCompleto: firebaseUser.displayName ?? 'Turista',
        email: firebaseUser.email ?? googleUser.email,
        fechaRegistro: firebaseUser.metadata.creationTime ?? DateTime.now(),
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        throw AuthException('Sin conexión a internet. Verifica tu red e inténtalo de nuevo.', codigo: 'SIN_RED');
      }
      throw AuthException(
        e.message ?? 'Error de autenticación con los servicios de Firebase.',
        codigo: e.code,
      );
    } on PlatformException catch (e) {
      if (e.code == GoogleSignIn.kNetworkError) {
        throw AuthException('Sin conexión a internet. Verifica tu red e inténtalo de nuevo.', codigo: 'SIN_RED');
      }
      throw AuthException('Error de Google Sign-In (${e.code}): ${e.message ?? ''}', codigo: e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException('Error inesperado al conectar con Google: $e');
    }
  }

  /// Cierra la sesión activa tanto en Firebase como en Google.
  Future<void> cerrarSesion() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  /// Registra un nuevo usuario con nombre, correo y contraseña en Firebase Auth.
  Future<UsuarioModel> registrarUsuario({
    required String nombreCompleto,
    required String email,
    required String password,
  }) async {
    try {
      final UserCredential cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final User? user = cred.user;
      if (user != null) {
        await user.updateDisplayName(nombreCompleto);
      }

      return UsuarioModel(
        id: user?.uid ?? 'usr_${DateTime.now().millisecondsSinceEpoch}',
        nombreCompleto: nombreCompleto,
        email: email,
        fechaRegistro: DateTime.now(),
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Error al registrar usuario.', codigo: e.code);
    }
  }

  /// Valida el inicio de sesión tradicional con correo y contraseña.
  Future<UsuarioModel> iniciarSesion({
    required String email,
    required String password,
  }) async {
    try {
      final UserCredential cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final User? user = cred.user;
      return UsuarioModel(
        id: user?.uid ?? '',
        nombreCompleto: user?.displayName ?? 'Turista',
        email: email,
        fechaRegistro: user?.metadata.creationTime ?? DateTime.now(),
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Error al iniciar sesión.', codigo: e.code);
    }
  }
}