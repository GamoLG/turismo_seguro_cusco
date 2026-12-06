import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:turismo_inteligente_cusco_app/data/services/auth_service.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/aforo_screen.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/login_screen.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/perfil_screen.dart';

import 'helpers/dobles_auth.dart';
import 'helpers/supabase_falso.dart';

const _uid = 'uid-perfil-001';

MockUser _nuevoUsuario() => MockUser(uid: _uid, email: 'turista@gmail.com', displayName: 'Turista Google');

void main() {
  late MockUser usuario;
  late MockFirebaseAuth auth;
  late GoogleSignInDePrueba google;
  late SupabaseFalso supabase;

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (MethodCall methodCall) async => 0,
    );
  });

  setUp(() {
    usuario = _nuevoUsuario();
    auth = MockFirebaseAuth(mockUser: usuario, signedIn: true);
    google = GoogleSignInDePrueba();
    supabase = SupabaseFalso();
    AuthService.instancia = AuthService(auth: auth, googleSignIn: google);
  });

  Future<void> abrirPerfil(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: PerfilScreen(perfilService: supabase.crearServicio())));
    await tester.pumpAndSettle();
  }

  group('PerfilScreen - carga (GET / POST)', () {
    testWidgets('muestra el perfil existente obtenido con GET', (tester) async {
      supabase.agregarFila(id: _uid, nombre: 'Nombre en Supabase', email: 'turista@gmail.com');

      await abrirPerfil(tester);

      expect(supabase.metodos, ['GET']);
      expect(find.text('Nombre en Supabase'), findsOneWidget);
      expect(find.text('turista@gmail.com'), findsOneWidget);
      expect(find.text('04/11/2026'), findsOneWidget);
      expect(find.text('N'), findsOneWidget); // inicial del avatar
    });

    testWidgets('si el perfil no existe (404) lo crea con POST', (tester) async {
      await abrirPerfil(tester);

      expect(supabase.metodos, ['GET', 'POST']);
      expect(supabase.filas[_uid]?['nombre_completo'], 'Turista Google');
      expect(find.text('Turista Google'), findsOneWidget);
    });

    testWidgets('ante un error del servidor muestra el mensaje y permite reintentar', (tester) async {
      supabase.forzarError = 500;

      await abrirPerfil(tester);

      expect(find.text('Error interno del servidor. Inténtalo más tarde.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);

      supabase.forzarError = null;
      supabase.agregarFila(id: _uid, nombre: 'Recuperado', email: 'turista@gmail.com');
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Recuperado'), findsOneWidget);
    });

    testWidgets('sin sesión activa indica que se debe iniciar sesión', (tester) async {
      await auth.signOut();

      await abrirPerfil(tester);

      expect(find.textContaining('No hay una sesión activa'), findsOneWidget);
      expect(supabase.metodos, isEmpty);
    });
  });

  group('PerfilScreen - editar nombre (PUT)', () {
    setUp(() => supabase.agregarFila(id: _uid, nombre: 'Turista Google', email: 'turista@gmail.com'));

    testWidgets('guarda el nuevo nombre en Supabase y en Firebase', (tester) async {
      await abrirPerfil(tester);

      await tester.tap(find.byTooltip('Editar nombre'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Lino Huaracallo');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(supabase.metodos, ['GET', 'GET', 'PUT']);
      expect(supabase.filas[_uid]?['nombre_completo'], 'Lino Huaracallo');
      expect(auth.currentUser?.displayName, 'Lino Huaracallo');
      expect(find.text('Lino Huaracallo'), findsOneWidget);
      expect(find.text('Nombre actualizado.'), findsOneWidget);
    });

    testWidgets('valida que el nombre tenga al menos 3 caracteres', (tester) async {
      await abrirPerfil(tester);

      await tester.tap(find.byTooltip('Editar nombre'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'ab');
      await tester.tap(find.text('Guardar'));
      await tester.pump();

      expect(find.text('El nombre debe tener al menos 3 caracteres'), findsOneWidget);
      expect(supabase.metodos, ['GET']);
    });

    testWidgets('cancelar no envía ninguna petición', (tester) async {
      await abrirPerfil(tester);

      await tester.tap(find.byTooltip('Editar nombre'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(supabase.metodos, ['GET']);
    });

    testWidgets('si el PUT falla muestra el error y conserva el nombre', (tester) async {
      await abrirPerfil(tester);
      supabase
        ..forzarError = 403
        ..soloEnMetodo = 'PUT';

      await tester.tap(find.byTooltip('Editar nombre'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Otro Nombre');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Sesión no autorizada. Vuelve a iniciar sesión.'), findsOneWidget);
      expect(find.text('Turista Google'), findsOneWidget);
    });
  });

  group('PerfilScreen - eliminar cuenta (DELETE)', () {
    setUp(() => supabase.agregarFila(id: _uid, nombre: 'Turista Google', email: 'turista@gmail.com'));

    Future<void> confirmarEliminacion(WidgetTester tester) async {
      await tester.tap(find.text('Eliminar mi cuenta'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar tu cuenta?'), findsOneWidget);
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
    }

    testWidgets('borra el perfil y la cuenta y vuelve al login', (tester) async {
      await abrirPerfil(tester);

      await confirmarEliminacion(tester);

      expect(supabase.metodos, ['GET', 'GET', 'DELETE']);
      expect(supabase.filas, isEmpty);
      expect(auth.currentUser, isNull);
      expect(google.sesionCerrada, isTrue);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Tu cuenta fue eliminada.'), findsOneWidget);
    });

    testWidgets('cancelar la confirmación no borra nada', (tester) async {
      await abrirPerfil(tester);

      await tester.tap(find.text('Eliminar mi cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(supabase.filas, hasLength(1));
      expect(find.byType(PerfilScreen), findsOneWidget);
    });

    testWidgets('si Firebase pide inicio reciente, borra los datos y cierra sesión', (tester) async {
      whenCalling(Invocation.method(#delete, null))
          .on(usuario)
          .thenThrow(FirebaseAuthException(code: 'requires-recent-login'));
      await abrirPerfil(tester);

      await confirmarEliminacion(tester);

      expect(supabase.filas, isEmpty);
      expect(auth.currentUser, isNull);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.textContaining('Tus datos fueron eliminados'), findsOneWidget);
    });

    testWidgets('si el DELETE falla no se elimina la cuenta', (tester) async {
      await abrirPerfil(tester);
      supabase
        ..forzarError = 500
        ..soloEnMetodo = 'DELETE';

      await confirmarEliminacion(tester);

      expect(auth.currentUser, isNotNull);
      expect(find.byType(PerfilScreen), findsOneWidget);
      expect(find.text('Error interno del servidor. Inténtalo más tarde.'), findsOneWidget);
    });
  });

  group('AforoScreen - acceso a Mi perfil', () {
    testWidgets('con sesión iniciada muestra el botón y abre la pantalla', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: AforoScreen()));

      expect(find.byTooltip('Mi perfil'), findsOneWidget);
      await tester.tap(find.byTooltip('Mi perfil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500)); // transición de la ruta

      expect(find.byType(PerfilScreen), findsOneWidget);
    });

    testWidgets('en modo invitado no muestra el botón', (tester) async {
      await auth.signOut();

      await tester.pumpWidget(const MaterialApp(home: AforoScreen()));

      expect(find.byTooltip('Mi perfil'), findsNothing);
    });
  });
}
