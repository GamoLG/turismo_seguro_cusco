import 'package:latlong2/latlong.dart';

/// Ruta a pie calculada por el motor de enrutamiento: trazado, distancia y tiempo.
class RutaPeatonal {
  final List<LatLng> puntos;
  final double distanciaMetros;
  final double duracionSegundos;

  const RutaPeatonal({
    required this.puntos,
    required this.distanciaMetros,
    required this.duracionSegundos,
  });

  /// Distancia legible: "850 m" o "1.2 km".
  String get textoDistancia {
    if (distanciaMetros < 1000) return '${distanciaMetros.round()} m';
    return '${(distanciaMetros / 1000).toStringAsFixed(1)} km';
  }

  /// Duración legible: "1 min" como mínimo, "12 min" o "1 h 5 min".
  String get textoDuracion {
    final minutos = (duracionSegundos / 60).ceil().clamp(1, 1 << 30);
    if (minutos < 60) return '$minutos min';
    final horas = minutos ~/ 60;
    final resto = minutos % 60;
    return resto == 0 ? '$horas h' : '$horas h $resto min';
  }
}
