import 'dart:convert';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:turismo_inteligente_cusco_app/core/constants/emergencia_cusco.dart';
import 'package:turismo_inteligente_cusco_app/core/l10n/app_localizations.dart';
import 'package:turismo_inteligente_cusco_app/core/theme/app_theme.dart';
import 'package:turismo_inteligente_cusco_app/data/services/auth_service.dart';
import 'package:turismo_inteligente_cusco_app/data/services/nominatim_service.dart';
import 'package:turismo_inteligente_cusco_app/domain/models/circuito_alternativo.dart';
import 'package:turismo_inteligente_cusco_app/domain/models/nivel_aforo.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/aforo_screen.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/login_screen.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/ruta_alterna_screen.dart';
import 'package:turismo_inteligente_cusco_app/presentation/widgets/emergencias_sheet.dart';

import 'helpers/dobles_auth.dart';

void main() {
  tearDown(() {
    IdiomaController.establecerIdioma('es');
  });

  group('AppTheme y EmergenciaCusco', () {
    test('colorPorNivelAforo devuelve el color semafórico esperado', () {
      expect(AppTheme.colorPorNivelAforo(NivelAforo.saturado), Colors.red);
      expect(AppTheme.colorPorNivelAforo(NivelAforo.moderado), Colors.orange);
      expect(AppTheme.colorPorNivelAforo(NivelAforo.optimo), Colors.green);
      expect(AppTheme.temaClaro.useMaterial3, isTrue);
    });

    test('EmergenciaCusco incluye POLTUR y líneas oficiales', () {
      expect(EmergenciaCusco.contactos, isNotEmpty);
      expect(
        EmergenciaCusco.contactos.any((c) => c.nombre.contains('POLTUR')),
        isTrue,
      );
    });
  });

  group('AppLocalizations e IdiomaController', () {
    test('alterna correctamente entre Español e Inglés', () {
      IdiomaController.establecerIdioma('es');
      expect(IdiomaController.esIngles, isFalse);

      var l10n = AppLocalizations(IdiomaController.localeActual.value);
      expect(l10n.codigoIdiomaCorto, 'ES');
      expect(l10n.filtroCriticos, 'Solo Críticos');

      IdiomaController.alternarIdioma();
      expect(IdiomaController.esIngles, isTrue);

      l10n = AppLocalizations(IdiomaController.localeActual.value);
      expect(l10n.codigoIdiomaCorto, 'EN');
      expect(l10n.filtroCriticos, 'Critical Only');
      expect(l10n.alertaProximidad('Hatun', 90), contains('Heads up!'));
    });
  });

  group('NominatimService', () {
    test('ignora consultas menores a 3 caracteres', () async {
      var llamadas = 0;
      final res = await NominatimService.buscarEnCusco(
        'ab',
        client: MockClient((_) async {
          llamadas++;
          return http.Response('[]', 200);
        }),
      );
      expect(res, isEmpty);
      expect(llamadas, 0);
    });

    test('parsea resultados válidos de Nominatim', () async {
      final body = jsonEncode([
        {
          'lat': '-13.5167',
          'lon': '-71.9788',
          'name': 'Plaza de Armas',
          'display_name': 'Plaza de Armas, Cusco, Perú',
        },
        {
          'lat': '-13.5200',
          'lon': '-71.9750',
          'name': '',
          'display_name': 'Qorikancha, Av. El Sol, Cusco',
        },
        {'lat': 'invalido', 'lon': '-71.9'},
      ]);

      final res = await NominatimService.buscarEnCusco(
        'Plaza',
        client: MockClient((_) async => http.Response(body, 200)),
      );

      expect(res.length, 2);
      expect(res[0].titulo, 'Plaza de Armas');
      expect(res[1].titulo, 'Qorikancha');
    });

    test('retorna lista vacía ante error HTTP o excepción', () async {
      final errHttp = await NominatimService.buscarEnCusco(
        'Cusco',
        client: MockClient((_) async => http.Response('error', 500)),
      );
      expect(errHttp, isEmpty);

      final errEx = await NominatimService.buscarEnCusco(
        'Cusco',
        client: MockClient((_) async => throw Exception('sin red')),
      );
      expect(errEx, isEmpty);
    });
  });

  group('AuthService - recuperación de contraseña', () {
    test('envía correo de recuperación con email válido y falla con inválido', () async {
      final auth = AuthService(
        auth: MockFirebaseAuth(),
        googleSignIn: GoogleSignInDePrueba(),
      );

      await expectLater(
        auth.enviarRecuperacionContrasena('invalido'),
        throwsA(isA<AuthException>()),
      );

      await auth.enviarRecuperacionContrasena('turista@cusco.pe');
    });
  });

  group('Widgets nuevos (EmergenciasSheet, LoginScreen recuperación, RutaAlterna progreso)', () {
    testWidgets('EmergenciasSheet muestra contactos y copia teléfono al tocar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => EmergenciasSheet.mostrar(context),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.text('Asistencia y Emergencias Turísticas'), findsOneWidget);
      expect(find.text('105'), findsOneWidget);

      await tester.tap(find.text('105'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Número copiado: 105'), findsOneWidget);
    });

    testWidgets('LoginScreen abre diálogo de recuperación de contraseña', (tester) async {
      AuthService.instancia = AuthService(
        auth: MockFirebaseAuth(),
        googleSignIn: GoogleSignInDePrueba(),
      );

      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();

      expect(find.text('Recuperar contraseña'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'turista@cusco.pe');
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();

      expect(find.textContaining('enlace de recuperación'), findsOneWidget);
    });

    testWidgets('RutaAlternaScreen muestra progreso de checkpoints al iniciar navegación', (tester) async {
      final circuito = CircuitoAlternativo(
        idCircuito: 'c1',
        nombreCircuito: 'Circuito Prueba',
        tiempoEstimadoMin: 10,
        distanciaKm: 0.8,
        porcentajeCongestion: 15,
        descripcionCultural: 'Ruta alterna',
        garantiaSeguridad: 'POLTUR',
        checkpoints: [
          CheckpointPeatonal(numero: '1', nombre: 'Inicio', detalle: 'Paso 1'),
          CheckpointPeatonal(numero: '2', nombre: 'Fin', detalle: 'Paso 2'),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RutaAlternaScreen(circuito: circuito, origenNombre: 'Origen'),
        ),
      );

      await tester.tap(find.text('Iniciar Navegación'));
      await tester.pump();

      expect(find.textContaining('Progreso del Recorrido (1/2)'), findsOneWidget);

      await tester.tap(find.text('Siguiente parada'));
      await tester.pump();

      expect(find.textContaining('Progreso del Recorrido (2/2)'), findsOneWidget);
      expect(find.textContaining('llegado al destino'), findsOneWidget);
    });

    testWidgets('AforoScreen alterna idioma y abre hoja de emergencias', (tester) async {
      AuthService.instancia = AuthService(
        auth: MockFirebaseAuth(),
        googleSignIn: GoogleSignInDePrueba(),
      );

      await tester.pumpWidget(const MaterialApp(home: AforoScreen(habilitarFlujoEnVivo: false)));
      await tester.pump();

      expect(find.text('ES'), findsOneWidget);
      await tester.tap(find.text('ES'));
      await tester.pump();
      expect(IdiomaController.esIngles, isTrue);

      await tester.tap(find.byIcon(Icons.health_and_safety_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Tourist Assistance & Emergencies'), findsOneWidget);
    });
  });
}
