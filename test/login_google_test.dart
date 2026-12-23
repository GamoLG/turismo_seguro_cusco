import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:turismo_inteligente_cusco_app/data/services/auth_service.dart';
import 'package:turismo_inteligente_cusco_app/data/services/perfil_service.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/aforo_screen.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/login_screen.dart';

import 'helpers/dobles_auth.dart';

final _usuarioGoogle = MockUser(
  uid: 'uid-google-001',
  email: 'turista@gmail.com',
  displayName: 'Turista Google',
);

http.Response _json(Object cuerpo, int codigo) => http.Response(
      jsonEncode(cuerpo),
      codigo,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Supabase simulado: el perfil no existe (GET → []) y se crea (POST → 201).
PerfilService _perfilServiceExitoso(List<String> metodos) => PerfilService(
      cliente: MockClient((req) async {
        metodos.add(req.method);
        return req.method == 'GET'
            ? _json([], 200)
            : _json([
                {
                  'id': 'uid-google-001',
                  'nombre_completo': 'Turista Google',
                  'email': 'turista@gmail.com',
                  'fecha_registro': '2026-12-06T10:00:00+00:00',
                }
              ], 201);
      }),
    );

Future<void> _tocarBotonGoogle(WidgetTester tester, {PerfilService? perfilService}) async {
  await tester.pumpWidget(MaterialApp(home: LoginScreen(perfilService: perfilService)));
  await tester.tap(find.text('Continuar con Google'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (MethodCall methodCall) async => 0, // LocationPermission.denied
    );
  });

  void usarAuth({MockFirebaseAuth? auth, GoogleSignIn? googleSignIn}) {
    AuthService.instancia = AuthService(
      auth: auth ?? MockFirebaseAuth(mockUser: _usuarioGoogle),
      googleSignIn: googleSignIn ?? GoogleSignInDePrueba(),
    );
  }

  group('LoginScreen - correo y contraseña con Firebase', () {
    Future<void> iniciarConCorreo(WidgetTester tester, {PerfilService? perfilService}) async {
      await tester.pumpWidget(MaterialApp(home: LoginScreen(perfilService: perfilService)));
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.first, 'turista@gmail.com');
      await tester.enterText(campos.last, 'claveSegura123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Iniciar Sesión'));
      await tester.pumpAndSettle();
    }

    testWidgets('credenciales válidas: sincroniza el perfil y entra al mapa', (tester) async {
      usarAuth();
      final metodos = <String>[];

      await iniciarConCorreo(tester, perfilService: _perfilServiceExitoso(metodos));

      expect(metodos, ['GET', 'POST']);
      expect(find.text('Bienvenido, Turista Google'), findsOneWidget);
      expect(find.byType(AforoScreen), findsOneWidget);
    });

    testWidgets('credenciales incorrectas: muestra el error y no entra', (tester) async {
      final auth = MockFirebaseAuth();
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(FirebaseAuthException(code: 'invalid-credential'));
      usarAuth(auth: auth);
      final metodos = <String>[];

      await iniciarConCorreo(tester, perfilService: _perfilServiceExitoso(metodos));

      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(metodos, isEmpty);
    });
  });

  group('LoginScreen - Continuar con Google', () {
    testWidgets('el botón muestra una "G" de respaldo si el logo no carga', (tester) async {
      usarAuth();
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
      await tester.pumpAndSettle();

      // En pruebas no hay red: Image.network falla y se usa el errorBuilder.
      expect(find.text('G'), findsOneWidget);
      expect(find.text('Continuar con Google'), findsOneWidget);
    });

    testWidgets('éxito: sincroniza el perfil (GET + POST) y entra al mapa', (tester) async {
      usarAuth();
      final metodos = <String>[];

      await _tocarBotonGoogle(tester, perfilService: _perfilServiceExitoso(metodos));

      expect(metodos, ['GET', 'POST']);
      expect(find.text('Bienvenido, Turista Google'), findsOneWidget);
      expect(find.byType(AforoScreen), findsOneWidget);
    });

    testWidgets('si Supabase falla igualmente entra y avisa que no se sincronizó', (tester) async {
      usarAuth();
      final perfilServiceCaido = PerfilService(cliente: MockClient((_) async => _json({}, 500)));

      await _tocarBotonGoogle(tester, perfilService: perfilServiceCaido);

      expect(find.textContaining('No se pudo sincronizar tu perfil'), findsOneWidget);
      expect(find.byType(AforoScreen), findsOneWidget);
    });

    testWidgets('si el usuario cancela el selector se queda en el login sin mensajes', (tester) async {
      usarAuth(googleSignIn: GoogleSignInDePrueba()..setIsCancelled(true));

      await _tocarBotonGoogle(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('sin internet muestra el mensaje de conexión en rojo', (tester) async {
      usarAuth(
        googleSignIn: GoogleSignInQueFalla(PlatformException(code: GoogleSignIn.kNetworkError)),
      );

      await _tocarBotonGoogle(tester);

      expect(find.textContaining('Sin conexión a internet'), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });

  group('AforoScreen - cerrar sesión', () {
    testWidgets('cierra la sesión de Firebase y Google y vuelve al login', (tester) async {
      final auth = MockFirebaseAuth(mockUser: _usuarioGoogle, signedIn: true);
      final google = GoogleSignInDePrueba();
      usarAuth(auth: auth, googleSignIn: google);

      await tester.pumpWidget(const MaterialApp(home: AforoScreen()));
      await tester.tap(find.byTooltip('Cerrar sesión'));
      await tester.pumpAndSettle();

      expect(auth.currentUser, isNull);
      expect(google.sesionCerrada, isTrue);
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
