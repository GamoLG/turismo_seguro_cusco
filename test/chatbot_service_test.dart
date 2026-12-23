import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:turismo_inteligente_cusco_app/data/datasources/atractivos_locales_datasource.dart';
import 'package:turismo_inteligente_cusco_app/data/services/chatbot_service.dart';
import 'package:turismo_inteligente_cusco_app/domain/models/atractivo_turistico.dart';

void main() {
  late List<AtractivoTuristico> atractivos;
  late DebugPrintCallback originalDebugPrint;
  final List<String> logs = [];

  setUp(() {
    atractivos = AtractivosLocalesDatasource.obtenerAtractivosBase();
    originalDebugPrint = debugPrint;
    logs.clear();
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
  });

  tearDown(() {
    debugPrint = originalDebugPrint;
  });

  http.Response jsonUtf8(Object data, {int statusCode = 200}) {
    return http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  group('ChatbotService - preguntas rápidas y motor offline', () {
    const service = ChatbotService();

    test('expone las 4 preguntas rápidas esperadas', () {
      expect(ChatbotService.preguntasRapidas, hasLength(4));
      expect(ChatbotService.preguntasRapidas, contains('¿Qué está saturado?'));
      expect(ChatbotService.preguntasRapidas, contains('Emergencias'));
    });

    test('devuelve indicación cuando la consulta está vacía', () {
      final res = service.responder('   ', atractivos);
      expect(res.esUsuario, isFalse);
      expect(res.esModoOffline, isTrue);
      expect(
        res.texto,
        'Escríbeme el nombre de una calle o toca una pregunta rápida.',
      );
    });

    test('responde líneas oficiales ante consultas de emergencias', () {
      for (final consulta in [
        'Emergencias',
        '¿Dónde hay policía?',
        'auxilio',
        'samu',
        'bomberos',
        'poltur',
        'ayuda',
      ]) {
        final res = service.responder(consulta, atractivos);
        expect(res.esModoOffline, isTrue);
        expect(res.texto, contains('POLTUR'));
        expect(res.texto, contains('(084) 249654'));
        expect(res.texto, contains('105'));
        expect(res.texto, contains('106'));
        expect(res.texto, contains('116'));
      }
    });

    test('detecta atractivo saturado con desvío (hatun / 12 ángulos / san blas)', () {
      final resHatun = service.responder('hatun', atractivos);
      expect(resHatun.esModoOffline, isTrue);
      expect(resHatun.origenNombre, 'Calle Hatun Rumiyoc (Piedra 12 Ángulos)');
      expect(resHatun.circuitoSugerido, isNotNull);
      expect(resHatun.texto, contains('Alta (Saturado)'));
      expect(resHatun.texto, contains('89%'));
      expect(resHatun.texto, contains('0.18 m/s'));
      expect(
        resHatun.texto,
        contains(
          'Te recomiendo tomar el desvío: Circuito Tradicional San Cristóbal y Siete Borreguitos.',
        ),
      );

      final res12 = service.responder('12 ángulos', atractivos);
      expect(res12.origenNombre, 'Calle Hatun Rumiyoc (Piedra 12 Ángulos)');

      final resSanBlas = service.responder('barrio san blas', atractivos);
      expect(resSanBlas.origenNombre, 'Cuesta de San Blas');
      expect(resSanBlas.circuitoSugerido, isNotNull);
    });

    test('detecta atractivo óptimo y moderado sin sugerir desvío', () {
      final resOptimo = service.responder('San Cristóbal', atractivos);
      expect(resOptimo.origenNombre, 'Mirador San Cristóbal y Saphy');
      expect(resOptimo.texto, contains('Baja (Óptimo)'));
      expect(resOptimo.texto, contains('12%'));
      expect(resOptimo.texto, contains('1.50 m/s'));
      expect(resOptimo.circuitoSugerido, isNull);
      expect(resOptimo.texto, isNot(contains('Te recomiendo tomar el desvío')));

      // Coincidencia por tramo (acllahuasi pertenece a Calle Loreto, moderado)
      final resModerado = service.responder('acllahuasi', atractivos);
      expect(resModerado.origenNombre, 'Calle Loreto (Intikijllu)');
      expect(resModerado.texto, contains('Moderada'));
      expect(resModerado.texto, contains('64%'));
      expect(resModerado.circuitoSugerido, isNull);
    });

    test('maneja atractivo saturado sin circuito alternativo', () {
      final soloSinDesvio = [
        AtractivoTuristico(
          idAtractivo: 'sat_sin_desvio',
          nombre: 'Zona Crítica Prueba',
          tramo: 'Tramo Norte',
          coordenadasGps: '-13.5160,-71.9780',
          aforoMaximo: 100,
          aforoActual: 95,
          velocidadTransito: 0.15,
          circuitoAlternativo: null,
        ),
      ];

      final resEspecifico = service.responder('crítica', soloSinDesvio);
      expect(resEspecifico.texto, contains('Alta (Saturado)'));
      expect(resEspecifico.circuitoSugerido, isNull);
      expect(resEspecifico.texto, isNot(contains('Te recomiendo tomar el desvío')));

      final resLista = service.responder('¿Qué está saturado?', soloSinDesvio);
      expect(resLista.texto, contains('Zona Crítica Prueba (95%)'));
      expect(resLista.circuitoSugerido, isNull);
      expect(resLista.texto, isNot(contains('ruta alterna recomendada abajo')));
    });

    test('lista zonas saturadas con y sin resultados críticos', () {
      final conSaturados = service.responder('¿Qué está saturado?', atractivos);
      expect(conSaturados.texto, contains('Zonas con congestión crítica ahora:'));
      expect(conSaturados.texto, contains('Calle Hatun Rumiyoc'));
      expect(conSaturados.texto, contains('ruta alterna recomendada abajo'));
      expect(conSaturados.circuitoSugerido, isNotNull);
      expect(
        conSaturados.origenNombre,
        'Calle Hatun Rumiyoc (Piedra 12 Ángulos)',
      );

      final sinSaturados = service.responder('tráfico a evitar', const []);
      expect(
        sinSaturados.texto,
        contains('No hay zonas en estado crítico en este momento.'),
      );
      expect(sinSaturados.circuitoSugerido, isNull);
    });

    test('lista zonas libres con y sin resultados óptimos', () {
      final conLibres = service.responder('Zonas libres', atractivos);
      expect(conLibres.texto, contains('Zonas con tránsito libre recomendadas:'));
      expect(conLibres.texto, contains('Calle Maruri - Cabildo'));

      final sinLibres = service.responder('lugares tranquilos', const []);
      expect(
        sinLibres.texto,
        contains('Por ahora no hay zonas en nivel óptimo (<50%).'),
      );
    });

    test('recomienda desvío o avisa cuando no hay circuitos alternativos', () {
      final conDesvio = service.responder('¿Por dónde me desvío?', atractivos);
      expect(conDesvio.circuitoSugerido, isNotNull);
      expect(conDesvio.origenNombre, 'Calle Hatun Rumiyoc (Piedra 12 Ángulos)');
      expect(conDesvio.texto, contains('Distancia: 1.2 km'));
      expect(conDesvio.texto, contains('Tiempo: 18 min'));
      expect(conDesvio.texto, contains('Congestión estimada: 15%'));

      final sinDesvio = service.responder('qué ruta alterna tomar', const []);
      expect(
        sinDesvio.texto,
        'No hay circuitos alternativos registrados en este momento.',
      );
    });

    test('responde saludos, agradecimientos y consulta no reconocida', () {
      for (final saludo in [
        'hola',
        'hola amigo',
        'buenos días',
        'buenas tardes',
        'buenas noches',
        'buenas',
        'hello',
        'hi',
        'hey',
      ]) {
        final res = service.responder(saludo, atractivos);
        expect(res.texto, contains('¡Hola! Soy el asistente de Turismo Seguro Cusco.'));
      }

      for (final gracias in ['gracias', 'thanks', 'thank you']) {
        final res = service.responder(gracias, atractivos);
        expect(res.texto, '¡Con gusto! Que tengas un buen recorrido por Cusco.');
      }

      // Consulta corta (<4 chars) que no coincide con palabras clave ni tramo "Sol"
      final corta = service.responder('sol', atractivos);
      expect(corta.texto, contains('No entendí tu consulta.'));

      final desconocida = service.responder('¿Dónde compro recuerdos?', atractivos);
      expect(desconocida.texto, contains('No entendí tu consulta.'));
    });
  });

  group('ChatbotService - responderConIA (Gemini API)', () {
    test('usa respaldo offline sin llamar HTTP si apiKey está vacía o en espacios', () async {
      var llamadas = 0;
      final mockClient = MockClient((_) async {
        llamadas++;
        return jsonUtf8({});
      });

      final serviceVacio = ChatbotService(client: mockClient, apiKey: '');
      final serviceEspacios = ChatbotService(client: mockClient, apiKey: '   ');

      final r1 = await serviceVacio.responderConIA('Emergencias', atractivos);
      final r2 = await serviceEspacios.responderConIA('Zonas libres', atractivos);

      expect(llamadas, 0);
      expect(r1.esModoOffline, isTrue);
      expect(r1.texto, contains('POLTUR'));
      expect(r2.esModoOffline, isTrue);
      expect(logs.join('\n'), contains('GEMINI_API_KEY está vacía'));
    });

    test('envía contexto de aforo, decodifica UTF-8 y filtra bloques thought', () async {
      const clavePrueba = 'CLAVE_TEST_12345';
      late http.Request peticionCapturada;

      final mockClient = MockClient((request) async {
        peticionCapturada = request;
        return jsonUtf8({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'thought': true, 'text': 'Razonamiento interno oculto'},
                  {'text': '   '},
                  {'text': 'Evita Hatun Rumiyoc (89%).'},
                  {'text': 'Toma el desvío por San Cristóbal.'},
                ],
              },
            },
          ],
        });
      });

      final service = ChatbotService(client: mockClient, apiKey: clavePrueba);
      final res = await service.responderConIA('¿Qué está saturado?', atractivos);

      expect(peticionCapturada.method, 'POST');
      expect(
        peticionCapturada.url.toString(),
        contains('gemini-3.5-flash-lite:generateContent?key=$clavePrueba'),
      );
      expect(peticionCapturada.headers['Content-Type'], contains('application/json'));

      final payloadEnviado =
      jsonDecode(peticionCapturada.body) as Map<String, dynamic>;
      final sistema = (payloadEnviado['system_instruction']
      as Map<String, dynamic>)['parts'] as List<dynamic>;
      final promptSistema = (sistema.first as Map<String, dynamic>)['text'] as String;
      expect(promptSistema, contains('Alta (Saturado)'));
      expect(promptSistema, contains('Moderada'));
      expect(promptSistema, contains('Baja (Óptimo)'));
      expect(promptSistema, contains('| Desvío:'));

      expect(res.esModoOffline, isFalse);
      expect(res.esUsuario, isFalse);
      expect(
        res.texto,
        'Evita Hatun Rumiyoc (89%).\nToma el desvío por San Cristóbal.',
      );
      expect(res.texto, isNot(contains('Razonamiento interno oculto')));
      // Conserva el circuito sugerido del respaldo local
      expect(res.circuitoSugerido, isNotNull);
      expect(res.origenNombre, 'Calle Hatun Rumiyoc (Piedra 12 Ángulos)');
    });

    test('crea y cierra el http.Client interno cuando client es null', () async {
      final mockClient = MockClient(
            (_) async => jsonUtf8({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'Respuesta vía cliente interno.'},
                ],
              },
            },
          ],
        }),
      );

      final res = await http.runWithClient(() async {
        const service = ChatbotService(apiKey: 'CLAVE_INTERNA_999');
        return service.responderConIA('hola', atractivos);
      }, () => mockClient);

      expect(res.esModoOffline, isFalse);
      expect(res.texto, 'Respuesta vía cliente interno.');
    });

    test('cae a respaldo offline y oculta la clave si HTTP 200 no trae texto utilizable', () async {
      const clavePrueba = 'SECRETO_ABC_789';
      final respuestasVacias = <Object>[
        {'candidates': <dynamic>[]},
        {
          'candidates': [
            {
              'content': {
                'parts': [
                  {'thought': true, 'text': 'solo pensamiento $clavePrueba'},
                ],
              },
            },
          ],
        },
        <dynamic>[],
      ];

      for (final body in respuestasVacias) {
        logs.clear();
        final mockClient = MockClient((_) async => jsonUtf8(body));
        final service = ChatbotService(client: mockClient, apiKey: clavePrueba);
        final res = await service.responderConIA('Zonas libres', atractivos);

        expect(res.esModoOffline, isTrue);
        expect(res.texto, contains('Zonas con tránsito libre recomendadas:'));
        final salidaLog = logs.join('\n');
        expect(salidaLog, contains('HTTP 200 sin texto utilizable'));
        expect(salidaLog, isNot(contains(clavePrueba)));
      }
    });

    test('cae a respaldo offline y oculta la clave ante error HTTP 404/500', () async {
      const clavePrueba = 'SECRETO_HTTP_456';
      final mockClient = MockClient(
            (_) async => jsonUtf8(
          {'error': 'fallo con $clavePrueba'},
          statusCode: 404,
        ),
      );

      final service = ChatbotService(client: mockClient, apiKey: clavePrueba);
      final res = await service.responderConIA('¿Qué está saturado?', atractivos);

      expect(res.esModoOffline, isTrue);
      expect(res.texto, contains('Zonas con congestión crítica ahora:'));
      final salidaLog = logs.join('\n');
      expect(salidaLog, contains('Error HTTP 404'));
      expect(salidaLog, contains('***'));
      expect(salidaLog, isNot(contains(clavePrueba)));
    });

    test('cae a respaldo offline ante excepción de red, JSON inválido y timeout', () async {
      const clavePrueba = 'SECRETO_EXC_321';

      final clientRed = MockClient(
            (_) async => throw Exception('Sin conexión ($clavePrueba)'),
      );
      final sRed = ChatbotService(client: clientRed, apiKey: clavePrueba);
      final rRed = await sRed.responderConIA('hola', atractivos);
      expect(rRed.esModoOffline, isTrue);
      expect(logs.join('\n'), contains('***'));
      expect(logs.join('\n'), isNot(contains(clavePrueba)));

      final clientJson = MockClient(
            (_) async => http.Response('respuesta-no-json', 200),
      );
      final sJson = ChatbotService(client: clientJson, apiKey: clavePrueba);
      final rJson = await sJson.responderConIA('hola', atractivos);
      expect(rJson.esModoOffline, isTrue);

      final clientLento = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        return jsonUtf8({});
      });
      final sLento = ChatbotService(client: clientLento, apiKey: clavePrueba);
      final rLento = await sLento.responderConIA(
        'hola',
        atractivos,
        tiempoLimite: const Duration(milliseconds: 15),
      );
      expect(rLento.esModoOffline, isTrue);
    });
  });
}
