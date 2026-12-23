import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_mocks/google_sign_in_mocks.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:turismo_inteligente_cusco_app/data/services/auth_service.dart';

import 'helpers/dobles_auth.dart';

/// Doble de FirebaseAuth cuyo método [metodo] lanza [error] (sin importar parámetros).
MockFirebaseAuth _authQueFalla(Symbol metodo, FirebaseAuthException error, {MockUser? mockUser}) {
  final auth = MockFirebaseAuth(mockUser: mockUser);
  whenCalling(Invocation.method(metodo, null)).on(auth).thenThrow(error);
  return auth;
}

final _usuarioGoogle = MockUser(
  uid: 'uid-google-001',
  email: 'turista@gmail.com',
  displayName: 'Turista Google',
);

AuthService _servicio({
  MockFirebaseAuth? auth,
  GoogleSignIn? googleSignIn,
}) =>
    AuthService(
      auth: auth ?? MockFirebaseAuth(mockUser: _usuarioGoogle),
      googleSignIn: googleSignIn ?? GoogleSignInDePrueba(),
    );

void main() {
  group('AuthService - Singleton e inyección', () {
    test('instancia compartida es única y reemplazable en pruebas', () {
      final original = AuthService.instancia;
      expect(identical(AuthService.instancia, original), isTrue);

      final reemplazo = _servicio();
      AuthService.instancia = reemplazo;
      expect(identical(AuthService.instancia, reemplazo), isTrue);

      AuthService.instancia = original;
    });

    test('reporta backend de Firebase conectado', () {
      expect(_servicio().tieneBackendConectado, isTrue);
    });
  });

  group('AuthService - iniciarSesionConGoogle', () {
    test('autentica en Firebase y mapea el usuario al modelo de dominio', () async {
      final auth = MockFirebaseAuth(mockUser: _usuarioGoogle);
      final servicio = _servicio(auth: auth);

      final usuario = await servicio.iniciarSesionConGoogle();

      expect(usuario.id, 'uid-google-001');
      expect(usuario.nombreCompleto, 'Turista Google');
      expect(usuario.email, 'turista@gmail.com');
      expect(servicio.usuarioFirebaseActual?.uid, 'uid-google-001');
    });

    test('si el usuario cierra el selector de cuentas lanza CANCELADO', () async {
      final google = MockGoogleSignIn()..setIsCancelled(true);

      await expectLater(
        _servicio(googleSignIn: google).iniciarSesionConGoogle(),
        throwsA(isA<AuthException>().having((e) => e.codigo, 'codigo', 'CANCELADO')),
      );
    });

    test('sin red en Firebase lanza SIN_RED con mensaje claro', () async {
      final auth = _authQueFalla(
        #signInWithCredential,
        FirebaseAuthException(code: 'network-request-failed'),
        mockUser: _usuarioGoogle,
      );

      await expectLater(
        _servicio(auth: auth).iniciarSesionConGoogle(),
        throwsA(isA<AuthException>()
            .having((e) => e.codigo, 'codigo', 'SIN_RED')
            .having((e) => e.mensaje, 'mensaje', contains('Sin conexión'))),
      );
    });

    test('otros errores de Firebase conservan su código', () async {
      final auth = _authQueFalla(
        #signInWithCredential,
        FirebaseAuthException(code: 'user-disabled', message: 'Cuenta deshabilitada'),
        mockUser: _usuarioGoogle,
      );

      await expectLater(
        _servicio(auth: auth).iniciarSesionConGoogle(),
        throwsA(isA<AuthException>()
            .having((e) => e.codigo, 'codigo', 'user-disabled')
            .having((e) => e.mensaje, 'mensaje', 'Cuenta deshabilitada')),
      );
    });

    test('sin red en Google Sign-In lanza SIN_RED', () async {
      final google = GoogleSignInQueFalla(PlatformException(code: GoogleSignIn.kNetworkError));

      await expectLater(
        _servicio(googleSignIn: google).iniciarSesionConGoogle(),
        throwsA(isA<AuthException>().having((e) => e.codigo, 'codigo', 'SIN_RED')),
      );
    });

    test('otros errores de plataforma de Google incluyen su código', () async {
      final google = GoogleSignInQueFalla(PlatformException(code: 'sign_in_failed', message: 'ApiException: 10'));

      await expectLater(
        _servicio(googleSignIn: google).iniciarSesionConGoogle(),
        throwsA(isA<AuthException>()
            .having((e) => e.codigo, 'codigo', 'sign_in_failed')
            .having((e) => e.mensaje, 'mensaje', contains('ApiException: 10'))),
      );
    });

    test('errores no previstos se envuelven en AuthException', () async {
      final google = GoogleSignInQueFalla(StateError('fallo interno'));

      await expectLater(
        _servicio(googleSignIn: google).iniciarSesionConGoogle(),
        throwsA(isA<AuthException>().having((e) => e.mensaje, 'mensaje', contains('Error inesperado'))),
      );
    });
  });

  group('AuthService - sesión activa', () {
    test('obtenerTokenId devuelve el JWT con sesión y null sin sesión', () async {
      final servicio = _servicio();
      expect(await servicio.obtenerTokenId(), isNull);

      await servicio.iniciarSesionConGoogle();
      expect(await servicio.obtenerTokenId(), isNotEmpty);
    });

    test('cerrarSesion elimina la sesión de Firebase y de Google', () async {
      final google = GoogleSignInDePrueba();
      final servicio = _servicio(googleSignIn: google);
      await servicio.iniciarSesionConGoogle();

      await servicio.cerrarSesion();

      expect(servicio.usuarioFirebaseActual, isNull);
      expect(google.sesionCerrada, isTrue);
    });

    test('cambiosEstadoAuth emite el usuario al iniciar sesión', () async {
      final servicio = _servicio();
      final emisiones = servicio.cambiosEstadoAuth.map((u) => u?.uid);

      final esperado = expectLater(emisiones, emitsThrough('uid-google-001'));
      await servicio.iniciarSesionConGoogle();
      await esperado;
    });
  });

  group('AuthService - gestión de la cuenta', () {
    test('actualizarNombre cambia el nombre visible del usuario', () async {
      // Usuario propio para no modificar el compartido por otras pruebas.
      final usuario = MockUser(uid: 'uid-nombre', email: 'n@gmail.com', displayName: 'Antes');
      final servicio = _servicio(auth: MockFirebaseAuth(mockUser: usuario, signedIn: true));

      await servicio.actualizarNombre('  Nombre Nuevo ');

      expect(servicio.usuarioFirebaseActual?.displayName, 'Nombre Nuevo');
    });

    test('actualizarNombre sin sesión lanza SIN_SESION', () async {
      await expectLater(
        _servicio().actualizarNombre('Nombre'),
        throwsA(isA<AuthException>().having((e) => e.codigo, 'codigo', 'SIN_SESION')),
      );
    });

    test('eliminarCuenta borra el usuario de Firebase y cierra Google', () async {
      final google = GoogleSignInDePrueba();
      final servicio = _servicio(googleSignIn: google);
      await servicio.iniciarSesionConGoogle();

      await servicio.eliminarCuenta();

      expect(servicio.usuarioFirebaseActual, isNull);
      expect(google.sesionCerrada, isTrue);
    });

    test('eliminarCuenta sin sesión lanza SIN_SESION', () async {
      await expectLater(
        _servicio().eliminarCuenta(),
        throwsA(isA<AuthException>().having((e) => e.codigo, 'codigo', 'SIN_SESION')),
      );
    });

    test('eliminarCuenta sin inicio de sesión reciente lanza mensaje traducido', () async {
      final usuario = MockUser(uid: 'uid-x', email: 'x@gmail.com', displayName: 'X');
      whenCalling(Invocation.method(#delete, null))
          .on(usuario)
          .thenThrow(FirebaseAuthException(code: 'requires-recent-login'));
      final servicio = _servicio(auth: MockFirebaseAuth(mockUser: usuario, signedIn: true));

      await expectLater(
        servicio.eliminarCuenta(),
        throwsA(isA<AuthException>()
            .having((e) => e.codigo, 'codigo', 'requires-recent-login')
            .having((e) => e.mensaje, 'mensaje', contains('vuelve a iniciar sesión'))),
      );
    });
  });

  group('AuthService - traducción de errores de Firebase', () {
    const casos = {
      'invalid-credential': 'Correo o contraseña incorrectos.',
      'user-not-found': 'Correo o contraseña incorrectos.',
      'invalid-email': 'El correo electrónico no es válido.',
      'user-disabled': 'Esta cuenta ha sido deshabilitada.',
      'too-many-requests': 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.',
      'network-request-failed': 'Sin conexión a internet. Verifica tu red e inténtalo de nuevo.',
      'operation-not-allowed': 'Este método de inicio de sesión no está habilitado.',
    };

    casos.forEach((codigo, mensajeEsperado) {
      test('$codigo → "$mensajeEsperado"', () async {
        final auth = _authQueFalla(#signInWithEmailAndPassword, FirebaseAuthException(code: codigo));

        await expectLater(
          _servicio(auth: auth).iniciarSesion(email: 'a@b.com', password: 'x'),
          throwsA(isA<AuthException>().having((e) => e.mensaje, 'mensaje', mensajeEsperado)),
        );
      });
    });

    test('registro: contraseña débil y código desconocido', () async {
      final debil = _authQueFalla(#createUserWithEmailAndPassword, FirebaseAuthException(code: 'weak-password'));
      await expectLater(
        _servicio(auth: debil).registrarUsuario(nombreCompleto: 'Ana', email: 'a@b.com', password: '1'),
        throwsA(isA<AuthException>().having((e) => e.mensaje, 'mensaje', contains('demasiado débil'))),
      );

      final desconocido = _authQueFalla(#createUserWithEmailAndPassword, FirebaseAuthException(code: 'otro'));
      await expectLater(
        _servicio(auth: desconocido).registrarUsuario(nombreCompleto: 'Ana', email: 'a@b.com', password: '123456'),
        throwsA(isA<AuthException>().having((e) => e.mensaje, 'mensaje', 'No se pudo crear la cuenta.')),
      );
    });
  });

  group('AuthService - correo y contraseña', () {
    test('registrarUsuario crea la cuenta y guarda el nombre', () async {
      final auth = MockFirebaseAuth();
      final servicio = _servicio(auth: auth);

      final usuario = await servicio.registrarUsuario(
        nombreCompleto: 'Diego Shaid',
        email: '  diego@unsaac.edu.pe ',
        password: 'seguridad2026',
      );

      expect(usuario.nombreCompleto, 'Diego Shaid');
      expect(usuario.id, isNotEmpty);
      expect(auth.currentUser?.email, 'diego@unsaac.edu.pe');
      expect(auth.currentUser?.displayName, 'Diego Shaid');
    });

    test('registrarUsuario con correo ya usado lanza AuthException con su código', () async {
      final auth = _authQueFalla(
        #createUserWithEmailAndPassword,
        FirebaseAuthException(code: 'email-already-in-use'),
      );

      await expectLater(
        _servicio(auth: auth).registrarUsuario(
          nombreCompleto: 'Diego Shaid',
          email: 'diego@unsaac.edu.pe',
          password: 'seguridad2026',
        ),
        throwsA(isA<AuthException>().having((e) => e.codigo, 'codigo', 'email-already-in-use')),
      );
    });

    test('iniciarSesion con credenciales válidas devuelve el usuario', () async {
      final auth = MockFirebaseAuth(mockUser: _usuarioGoogle);

      final usuario = await _servicio(auth: auth).iniciarSesion(
        email: 'turista@gmail.com',
        password: 'claveValida',
      );

      expect(usuario.id, 'uid-google-001');
      expect(usuario.email, 'turista@gmail.com');
    });

    test('iniciarSesion con contraseña incorrecta lanza AuthException', () async {
      final auth = _authQueFalla(
        #signInWithEmailAndPassword,
        FirebaseAuthException(code: 'wrong-password'),
      );

      await expectLater(
        _servicio(auth: auth).iniciarSesion(email: 'turista@gmail.com', password: 'mala'),
        throwsA(isA<AuthException>().having((e) => e.codigo, 'codigo', 'wrong-password')),
      );
    });
  });
}
