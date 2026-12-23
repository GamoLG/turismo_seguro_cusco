import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../domain/models/atractivo_turistico.dart';
import '../../domain/models/circuito_alternativo.dart';
import '../../domain/models/nivel_aforo.dart';

class MensajeChatbot {
  final String texto;
  final bool esUsuario;
  final CircuitoAlternativo? circuitoSugerido;
  final String? origenNombre;
  final bool esModoOffline;

  const MensajeChatbot({
    required this.texto,
    required this.esUsuario,
    this.circuitoSugerido,
    this.origenNombre,
    this.esModoOffline = false,
  });
}

/// Chatbot híbrido (Gemini API + respaldo local offline-first).
class ChatbotService {
  static const String _apiKeyEnv = String.fromEnvironment('GEMINI_API_KEY');
  static const String _modelo = 'gemini-3.5-flash-lite';


  final http.Client? _client;
  final String _apiKey;

  const ChatbotService({
    http.Client? client,
    String? apiKey,
  })  : _client = client,
        _apiKey = apiKey ?? _apiKeyEnv;

  static const List<String> preguntasRapidas = [
    '¿Qué está saturado?',
    'Zonas libres',
    '¿Por dónde me desvío?',
    'Emergencias',
  ];

  /// Intenta responder con Gemini usando el estado actual de [atractivos].
  /// Si no hay API Key, falla la red o hay timeout, usa [responder] (offline).
  Future<MensajeChatbot> responderConIA(
      String consulta,
      List<AtractivoTuristico> atractivos, {
        Duration tiempoLimite = const Duration(seconds: 12),
      }) async {
    final respuestaLocal = responder(consulta, atractivos);

    final apiKeyLimpia = _apiKey.trim();
    if (apiKeyLimpia.isEmpty) {
      debugPrint(
        '[Chatbot] GEMINI_API_KEY está vacía. Revisa --dart-define=GEMINI_API_KEY=... y reinicia con Stop + Run.',
      );
      return respuestaLocal;
    }

    final cliente = _client ?? http.Client();
    final debeCerrar = _client == null;

    try {
      debugPrint(
        '[Chatbot] Consultando $_modelo (longitud de clave: ${apiKeyLimpia.length})',
      );

      final contextoAforo = _construirContextoAforo(atractivos);
      final promptSistema =
          'Eres el asistente virtual de la app "Turismo Seguro Cusco" para el Centro Histórico de Cusco, Perú. '
          'Responde de forma breve, clara, amable y en el mismo idioma en que te escriba el usuario (español o inglés). '
          'Usa estos datos reales de aforo peatonal en vivo para recomendar o alertar:\n'
          '$contextoAforo\n'
          'Teléfonos oficiales de emergencia en Cusco: POLTUR (084) 249654, Policía 105, SAMU 106, Bomberos 116. '
          'No inventes porcentajes que no estén en la lista. Sé conciso (máximo 4 líneas).';

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$_modelo:generateContent?key=$apiKeyLimpia',
      );

      final body = jsonEncode({
        'system_instruction': {
          'parts': [
            {'text': promptSistema},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': consulta},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.4,
          'maxOutputTokens': 1024,
        },
      });

      final res = await cliente
          .post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: body,
      )
          .timeout(tiempoLimite);

      final bodyTexto = utf8.decode(res.bodyBytes);

      if (res.statusCode == 200) {
        final decoded = jsonDecode(bodyTexto);
        if (decoded is Map<String, dynamic>) {
          final candidates = decoded['candidates'];
          if (candidates is List && candidates.isNotEmpty) {
            final firstCandidate = candidates.first;
            if (firstCandidate is Map<String, dynamic>) {
              final content = firstCandidate['content'];
              if (content is Map<String, dynamic>) {
                final parts = content['parts'];
                if (parts is List) {
                  final List<String> textos = [];
                  for (final p in parts) {
                    if (p is Map && p['thought'] != true) {
                      final t = p['text'];
                      if (t is String) {
                        final limpio = t.trim();
                        if (limpio.isNotEmpty) {
                          textos.add(limpio);
                        }
                      }
                    }
                  }
                  final textoIA = textos.join('\n');

                  if (textoIA.isNotEmpty) {
                    debugPrint('[Chatbot] Respuesta OK desde Gemini.');
                    return MensajeChatbot(
                      texto: textoIA,
                      esUsuario: false,
                      circuitoSugerido: respuestaLocal.circuitoSugerido,
                      origenNombre: respuestaLocal.origenNombre,
                      esModoOffline: false,
                    );
                  }
                }
              }
            }
          }
        }
        debugPrint(
          '[Chatbot] HTTP 200 sin texto utilizable: ${bodyTexto.replaceAll(apiKeyLimpia, '***')}',
        );
      } else {
        debugPrint(
          '[Chatbot] Error HTTP ${res.statusCode}: ${bodyTexto.replaceAll(apiKeyLimpia, '***')}',
        );
      }
    } catch (e) {
      debugPrint(
        '[Chatbot] Excepción: ${e.toString().replaceAll(apiKeyLimpia, '***')}',
      );
    } finally {
      if (debeCerrar) cliente.close();
    }

    return respuestaLocal;
  }

  String _construirContextoAforo(List<AtractivoTuristico> atractivos) {
    return atractivos.map((a) {
      final pct = a.calcularPorcentajeOcupacion().toStringAsFixed(0);
      final estado = _etiquetaNivel(a.obtenerEstadoAforo());
      final desvio = a.circuitoAlternativo != null
          ? ' | Desvío: ${a.circuitoAlternativo!.nombreCircuito} (${a.circuitoAlternativo!.tiempoEstimadoMin} min)'
          : '';
      return '- ${a.nombre} (${a.tramo}): $estado $pct%, vel ${a.velocidadTransito} m/s$desvio';
    }).join('\n');
  }

  /// Motor local offline-first (respaldo automático sin internet).
  MensajeChatbot responder(
      String consulta,
      List<AtractivoTuristico> atractivos,
      ) {
    final q = _normalizar(consulta);

    if (q.isEmpty) {
      return const MensajeChatbot(
        texto: 'Escríbeme el nombre de una calle o toca una pregunta rápida.',
        esUsuario: false,
        esModoOffline: true,
      );
    }

    // 1. Emergencias / POLTUR
    if (q.contains('emergencia') ||
        q.contains('poltur') ||
        q.contains('policia') ||
        q.contains('ayuda') ||
        q.contains('auxilio') ||
        q.contains('samu') ||
        q.contains('bombero')) {
      return const MensajeChatbot(
        texto: 'Líneas oficiales de ayuda en Cusco:\n'
            '• POLTUR (Policía de Turismo): (084) 249654\n'
            '• Policía Nacional: 105\n'
            '• SAMU (Ambulancia): 106\n'
            '• Bomberos: 116\n\n'
            'También puedes abrir el botón de escudo en la barra superior para copiarlos con un toque.',
        esUsuario: false,
        esModoOffline: true,
      );
    }

    // 2. Pregunta por un atractivo específico
    for (final a in atractivos) {
      final nombreNorm = _normalizar(a.nombre);
      final tramoNorm = _normalizar(a.tramo);
      if ((q.contains('hatun') && nombreNorm.contains('hatun')) ||
          (q.contains('12 angulos') && nombreNorm.contains('12 angulos')) ||
          (q.contains('san blas') && nombreNorm.contains('san blas')) ||
          (q.contains('san cristobal') && nombreNorm.contains('san cristobal')) ||
          (q.length >= 4 && (nombreNorm.contains(q) || tramoNorm.contains(q)))) {
        final pct = a.calcularPorcentajeOcupacion().toStringAsFixed(0);
        final estado = _etiquetaNivel(a.obtenerEstadoAforo());
        final tieneDesvio = a.circuitoAlternativo != null;

        final buffer = StringBuffer(
          '${a.nombre}\n'
              '• Estado: $estado ($pct% de ocupación)\n'
              '• Velocidad estimada: ${a.velocidadTransito.toStringAsFixed(2)} m/s',
        );

        if (a.obtenerEstadoAforo() == NivelAforo.saturado && tieneDesvio) {
          buffer.write(
            '\n\nTe recomiendo tomar el desvío: ${a.circuitoAlternativo!.nombreCircuito}.',
          );
        }

        return MensajeChatbot(
          texto: buffer.toString(),
          esUsuario: false,
          circuitoSugerido: a.obtenerEstadoAforo() == NivelAforo.saturado
              ? a.circuitoAlternativo
              : null,
          origenNombre: a.nombre,
          esModoOffline: true,
        );
      }
    }

    // 3. Zonas saturadas / críticas
    if (q.contains('saturad') ||
        q.contains('critic') ||
        q.contains('lleno') ||
        q.contains('congest') ||
        q.contains('trafico') ||
        q.contains('evitar')) {
      final saturados = atractivos
          .where((a) => a.obtenerEstadoAforo() == NivelAforo.saturado)
          .toList();

      if (saturados.isEmpty) {
        return const MensajeChatbot(
          texto:
          'No hay zonas en estado crítico en este momento. El tránsito peatonal está fluido.',
          esUsuario: false,
          esModoOffline: true,
        );
      }

      final lista = saturados
          .map((a) =>
      '• ${a.nombre} (${a.calcularPorcentajeOcupacion().toStringAsFixed(0)}%)')
          .join('\n');

      final conDesvio =
      saturados.where((a) => a.circuitoAlternativo != null).toList();
      final sugerido = conDesvio.isNotEmpty ? conDesvio.first : null;

      return MensajeChatbot(
        texto: 'Zonas con congestión crítica ahora:\n$lista'
            '${sugerido != null ? '\n\nPuedes ver la ruta alterna recomendada abajo.' : ''}',
        esUsuario: false,
        circuitoSugerido: sugerido?.circuitoAlternativo,
        origenNombre: sugerido?.nombre,
        esModoOffline: true,
      );
    }

    // 4. Zonas libres / óptimas
    if (q.contains('libre') ||
        q.contains('optim') ||
        q.contains('despejad') ||
        q.contains('sin gente') ||
        q.contains('tranquil') ||
        q.contains('visitar')) {
      final libres = atractivos
          .where((a) => a.obtenerEstadoAforo() == NivelAforo.optimo)
          .toList();

      if (libres.isEmpty) {
        return const MensajeChatbot(
          texto:
          'Por ahora no hay zonas en nivel óptimo (<50%). Intenta consultar las rutas alternas.',
          esUsuario: false,
          esModoOffline: true,
        );
      }

      final lista = libres
          .map((a) =>
      '• ${a.nombre} (${a.calcularPorcentajeOcupacion().toStringAsFixed(0)}%)')
          .join('\n');

      return MensajeChatbot(
        texto: 'Zonas con tránsito libre recomendadas:\n$lista',
        esUsuario: false,
        esModoOffline: true,
      );
    }

    // 5. Desvíos / rutas alternas
    if (q.contains('desvio') ||
        q.contains('ruta') ||
        q.contains('altern') ||
        q.contains('camino')) {
      final conDesvio =
      atractivos.where((a) => a.circuitoAlternativo != null).toList();
      if (conDesvio.isEmpty) {
        return const MensajeChatbot(
          texto: 'No hay circuitos alternativos registrados en este momento.',
          esUsuario: false,
          esModoOffline: true,
        );
      }
      final a = conDesvio.first;
      final c = a.circuitoAlternativo!;
      return MensajeChatbot(
        texto: 'Para evitar ${a.nombre}, te sugiero:\n'
            '• ${c.nombreCircuito}\n'
            '• Distancia: ${c.distanciaKm} km · Tiempo: ${c.tiempoEstimadoMin} min\n'
            '• Congestión estimada: ${c.porcentajeCongestion}%',
        esUsuario: false,
        circuitoSugerido: c,
        origenNombre: a.nombre,
        esModoOffline: true,
      );
    }

    // 6. Saludos y cortesía (respaldo offline)
    if (q == 'hola' ||
        q.startsWith('hola ') ||
        q.contains('buenos dias') ||
        q.contains('buenas tardes') ||
        q.contains('buenas noches') ||
        q == 'buenas' ||
        q == 'hello' ||
        q == 'hi' ||
        q == 'hey') {
      return const MensajeChatbot(
        texto: '¡Hola! Soy el asistente de Turismo Seguro Cusco. '
            'Pregúntame qué zonas están saturadas, dónde hay tránsito libre, '
            'rutas de desvío o teléfonos de emergencia.',
        esUsuario: false,
        esModoOffline: true,
      );
    }

    if (q.contains('gracias') ||
        q.contains('thanks') ||
        q.contains('thank you')) {
      return const MensajeChatbot(
        texto: '¡Con gusto! Que tengas un buen recorrido por Cusco.',
        esUsuario: false,
        esModoOffline: true,
      );
    }

    // 7. Respuesta por defecto
    return const MensajeChatbot(
      texto: 'No entendí tu consulta. Puedes preguntarme por:\n'
          '• "¿Qué está saturado?"\n'
          '• "Zonas libres"\n'
          '• "¿Cómo está Hatun Rumiyoc?"\n'
          '• "Emergencias"',
      esUsuario: false,
      esModoOffline: true,
    );
  }

  static String _etiquetaNivel(NivelAforo nivel) {
    switch (nivel) {
      case NivelAforo.saturado:
        return 'Alta (Saturado)';
      case NivelAforo.moderado:
        return 'Moderada';
      case NivelAforo.optimo:
        return 'Baja (Óptimo)';
    }
  }

  static String _normalizar(String texto) {
    return texto
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n')
        .trim();
  }
}
