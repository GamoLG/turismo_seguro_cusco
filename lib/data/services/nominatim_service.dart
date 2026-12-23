import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Resultado georreferenciado devuelto por OpenStreetMap Nominatim.
class LugarNominatim {
  final String titulo;
  final String subtitulo;
  final LatLng coordenada;

  const LugarNominatim({
    required this.titulo,
    required this.subtitulo,
    required this.coordenada,
  });
}

/// Servicio de geocodificación acotado al cuadrante urbano de Cusco usando
/// la API abierta de OpenStreetMap Nominatim.
class NominatimService {
  /// Busca lugares en Cusco para [consulta]. Requiere al menos 3 caracteres.
  /// Ante errores de red o respuestas inválidas retorna una lista vacía.
  static Future<List<LugarNominatim>> buscarEnCusco(
    String consulta, {
    http.Client? client,
    Duration tiempoLimite = const Duration(seconds: 2),
  }) async {
    final q = consulta.trim();
    if (q.length < 3) return const [];

    final httpClient = client ?? http.Client();
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?'
        'q=${Uri.encodeComponent("$q, Cusco")}&format=json&addressdetails=1&limit=4'
        '&viewbox=-72.01,-13.48,-71.93,-13.56&bounded=1',
      );

      final res = await httpClient.get(
        url,
        headers: const {
          'User-Agent': 'TurismoSeguroCusco/1.0 (contacto@unsaac.edu.pe)',
        },
      ).timeout(tiempoLimite);

      if (res.statusCode != 200) return const [];
      return parsearRespuesta(res.body);
    } catch (_) {
      return const [];
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Parsea el JSON crudo de Nominatim en una lista de [LugarNominatim].
  static List<LugarNominatim> parsearRespuesta(String body) {
    final decoded = json.decode(body);
    if (decoded is! List) return const [];

    final resultados = <LugarNominatim>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final lat = double.tryParse(item['lat']?.toString() ?? '');
      final lon = double.tryParse(item['lon']?.toString() ?? '');
      if (lat == null || lon == null) continue;

      final displayName = item['display_name']?.toString() ?? 'Cusco, Perú';
      final rawName = item['name']?.toString();
      final nombre = (rawName != null && rawName.trim().isNotEmpty)
          ? rawName
          : displayName.split(',').first.trim();

      resultados.add(
        LugarNominatim(
          titulo: nombre,
          subtitulo: displayName,
          coordenada: LatLng(lat, lon),
        ),
      );
    }
    return resultados;
  }
}
