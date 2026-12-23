import 'dart:convert';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:turismo_inteligente_cusco_app/data/services/auth_service.dart';
import 'package:turismo_inteligente_cusco_app/data/services/osrm_routing_service.dart';
import 'package:turismo_inteligente_cusco_app/domain/models/ruta_peatonal.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/aforo_screen.dart';

import 'helpers/dobles_auth.dart';

const _canalGeolocator = MethodChannel('flutter.baseflow.com/geolocator');

/// Respuesta OSRM con una ruta de 850 m y 10 min 12 s.
final _respuestaOsrm = jsonEncode({
  'code': 'Ok',
  'routes': [
    {
      'distance': 850.4,
      'duration': 612.0,
      'geometry': {
        'coordinates': [
          [-71.9772, -13.5164],
          [-71.9770, -13.5161],
          [-71.9772, -13.5159],
        ],
      },
    }
  ],
});

/// Simula el GPS: [permiso] es el índice de LocationPermission
/// (0 = denegado, 2 = mientras se usa) y la posición devuelta.
void _simularGps({int permiso = 2, double latitud = -13.5164, double longitud = -71.9772}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    _canalGeolocator,
    (MethodCall llamada) async {
      switch (llamada.method) {
        case 'checkPermission':
        case 'requestPermission':
          return permiso;
        case 'getCurrentPosition':
          return {
            'latitude': latitud,
            'longitude': longitud,
            'timestamp': DateTime(2026, 12, 6).millisecondsSinceEpoch,
            'accuracy': 5.0,
            'altitude': 3400.0,
            'altitude_accuracy': 1.0,
            'heading': 0.0,
            'heading_accuracy': 1.0,
            'speed': 0.0,
            'speed_accuracy': 0.0,
            'is_mocked': false,
          };
      }
      return null;
    },
  );
}

void main() {
  group('RutaPeatonal - textos legibles', () {
    test('distancia en metros y kilómetros', () {
      expect(const RutaPeatonal(puntos: [], distanciaMetros: 850.4, duracionSegundos: 0).textoDistancia, '850 m');
      expect(const RutaPeatonal(puntos: [], distanciaMetros: 1234, duracionSegundos: 0).textoDistancia, '1.2 km');
    });

    test('duración en minutos y horas (mínimo 1 min)', () {
      String duracion(double s) => RutaPeatonal(puntos: const [], distanciaMetros: 0, duracionSegundos: s).textoDuracion;
      expect(duracion(10), '1 min');
      expect(duracion(612), '11 min');
      expect(duracion(3600), '1 h');
      expect(duracion(3900), '1 h 5 min');
    });
  });

  group('OsrmRoutingService.obtenerRutaDetallada', () {
    const origen = LatLng(-13.5164, -71.9772);
    const destino = LatLng(-13.5159, -71.9772);

    test('200 OK devuelve trazado, distancia y duración', () async {
      final ruta = await OsrmRoutingService.obtenerRutaDetallada(
        origen,
        destino,
        client: MockClient((_) async => http.Response(_respuestaOsrm, 200)),
      );

      expect(ruta, isNotNull);
      expect(ruta!.puntos, hasLength(3));
      expect(ruta.puntos.first, const LatLng(-13.5164, -71.9772));
      expect(ruta.distanciaMetros, 850.4);
      expect(ruta.duracionSegundos, 612.0);
    });

    test('devuelve null si OSRM no responde 200, no hay rutas o falta la geometría', () async {
      Future<RutaPeatonal?> conRespuesta(http.Response r) => OsrmRoutingService.obtenerRutaDetallada(
            origen,
            destino,
            client: MockClient((_) async => r),
          );

      expect(await conRespuesta(http.Response('{}', 500)), isNull);
      expect(await conRespuesta(http.Response('{"routes": []}', 200)), isNull);
      expect(await conRespuesta(http.Response('{"routes": [{"distance": 10}]}', 200)), isNull);
    });

    test('devuelve null ante fallos de red', () async {
      final ruta = await OsrmRoutingService.obtenerRutaDetallada(
        origen,
        destino,
        client: MockClient((_) async => throw http.ClientException('sin red')),
      );
      expect(ruta, isNull);
    });
  });

  group('AforoScreen - Cómo llegar desde mi ubicación', () {
    setUp(() {
      AuthService.instancia = AuthService(auth: MockFirebaseAuth(), googleSignIn: GoogleSignInDePrueba());
    });

    /// Abre el mapa, toca el primer atractivo (Hatun Rumiyoc, saturado) y
    /// presiona "Cómo llegar desde mi ubicación".
    Future<void> pedirRuta(WidgetTester tester, {required http.Client clienteRutas}) async {
      await tester.pumpWidget(MaterialApp(home: AforoScreen(clienteRutas: clienteRutas)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.location_on).first);
      await tester.pump();

      final boton = find.text('Cómo llegar desde mi ubicación');
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pump(); // inicia el cálculo
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('traza la ruta desde el GPS y muestra tiempo y distancia', (tester) async {
      _simularGps();
      final peticiones = <Uri>[];
      final cliente = MockClient((req) async {
        peticiones.add(req.url);
        return http.Response(_respuestaOsrm, 200);
      });

      await pedirRuta(tester, clienteRutas: cliente);

      expect(find.text('11 min · 850 m desde tu ubicación'), findsOneWidget);
      // Hatun Rumiyoc está saturado: se sugiere usar las rutas alternas.
      expect(find.textContaining('saturado ahora'), findsOneWidget);
      // El origen de la petición a OSRM es la posición del GPS (lon,lat).
      expect(peticiones.single.path, contains('-71.9772,-13.5164;'));

      await tester.tap(find.text('Quitar ruta'));
      await tester.pump();

      expect(find.textContaining('desde tu ubicación'), findsNothing);
      expect(find.text('Cómo llegar desde mi ubicación'), findsOneWidget);
    });

    testWidgets('sin permiso de ubicación avisa y no consulta OSRM', (tester) async {
      _simularGps(permiso: 0);
      var consultas = 0;

      await pedirRuta(tester, clienteRutas: MockClient((_) async {
        consultas++;
        return http.Response(_respuestaOsrm, 200);
      }));

      expect(find.textContaining('No pudimos obtener tu ubicación'), findsOneWidget);
      expect(consultas, 0);
    });

    testWidgets('lejos de Cusco indica que la ruta a pie no está disponible', (tester) async {
      _simularGps(latitud: -12.0464, longitud: -77.0428); // Lima

      await pedirRuta(tester, clienteRutas: MockClient((_) async => http.Response(_respuestaOsrm, 200)));

      expect(find.textContaining('solo están disponibles dentro de Cusco'), findsOneWidget);
      expect(find.textContaining('desde tu ubicación'), findsNothing);
    });

    testWidgets('si OSRM falla avisa que no se pudo calcular la ruta', (tester) async {
      _simularGps();

      await pedirRuta(tester, clienteRutas: MockClient((_) async => http.Response('{}', 503)));

      expect(find.textContaining('No se pudo calcular la ruta'), findsOneWidget);
      expect(find.text('Cómo llegar desde mi ubicación'), findsOneWidget);
    });
  });
}
