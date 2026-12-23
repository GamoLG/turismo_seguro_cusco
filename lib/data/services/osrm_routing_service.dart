import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../domain/models/ruta_peatonal.dart';

/// Servicio para calcular rutas peatonales usando el motor OSRM (OpenStreetMap).
class OsrmRoutingService {
  /// Obtiene la lista de coordenadas de la ruta peatonal entre [origen] y [destino].
  /// Si falla o excede el tiempo límite, retorna una lista vacía para activar el fallback directo.
  static Future<List<LatLng>> obtenerRutaPeatonal(
    LatLng origen,
    LatLng destino, {
    http.Client? client,
  }) async {
    final ruta = await obtenerRutaDetallada(origen, destino, client: client);
    return ruta?.puntos ?? const [];
  }

  /// Obtiene la ruta peatonal completa (trazado, distancia en metros y duración
  /// en segundos) entre [origen] y [destino]. Retorna null si OSRM no responde
  /// 200 OK, si no encuentra ruta o ante fallos de red / tiempo límite.
  static Future<RutaPeatonal?> obtenerRutaDetallada(
    LatLng origen,
    LatLng destino, {
    http.Client? client,
    Duration tiempoLimite = const Duration(seconds: 4),
  }) async {
    final httpClient = client ?? http.Client();
    try {
      final url = Uri.parse(
        'https://routing.openstreetmap.de/routed-foot/route/v1/foot/'
        '${origen.longitude},${origen.latitude};${destino.longitude},${destino.latitude}'
        '?overview=full&geometries=geojson',
      );
      final response = await httpClient.get(url).timeout(tiempoLimite);
      if (response.statusCode != 200) return null;

      final data = json.decode(response.body);
      final routes = data['routes'] as List?;
      if (routes == null || routes.isEmpty) return null;

      final ruta = routes[0];
      final coordinates = ruta['geometry']?['coordinates'] as List?;
      if (coordinates == null) return null;

      return RutaPeatonal(
        puntos: coordinates
            .map<LatLng>((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList(),
        distanciaMetros: (ruta['distance'] as num?)?.toDouble() ?? 0,
        duracionSegundos: (ruta['duration'] as num?)?.toDouble() ?? 0,
      );
    } catch (_) {
      // Ante cualquier falla de red o respuesta malformada se usa el fallback
      return null;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
