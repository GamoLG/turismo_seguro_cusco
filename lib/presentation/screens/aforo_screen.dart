import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../data/datasources/atractivos_locales_datasource.dart';
import '../../data/services/aforo_sintetico_service.dart';
import '../../data/services/nominatim_service.dart';
import '../../domain/models/atractivo_turistico.dart';
import '../../domain/models/nivel_aforo.dart';
import '../../domain/models/ruta_peatonal.dart';
import '../widgets/emergencias_sheet.dart';
import 'ruta_alterna_screen.dart';
import '../../data/services/osrm_routing_service.dart';
import 'login_screen.dart';
import '../../data/services/auth_service.dart';
import 'perfil_screen.dart';
import '../widgets/chatbot_sheet.dart';

enum FiltroAforo { todos, soloCriticos, zonasLibres }

// Modelo para encapsular resultados tanto locales como de OpenStreetMap
class ResultadoBusqueda {
  final String titulo;
  final String subtitulo;
  final LatLng coordenada;
  final AtractivoTuristico? atractivoLocal;
  final bool esExterno;

  ResultadoBusqueda({
    required this.titulo,
    required this.subtitulo,
    required this.coordenada,
    this.atractivoLocal,
    this.esExterno = false,
  });
}

class AforoScreen extends StatefulWidget {
  /// Cliente HTTP para el motor de rutas OSRM y Nominatim (inyectable en pruebas).
  final http.Client? clienteRutas;

  /// Activa la simulación periódica de aforo en vivo mediante [AforoSinteticoService].
  final bool habilitarFlujoEnVivo;

  const AforoScreen({
    super.key,
    this.clienteRutas,
    this.habilitarFlujoEnVivo = true,
  });

  @override
  State<AforoScreen> createState() => _AforoScreenState();
}

class _AforoScreenState extends State<AforoScreen> {
  final MapController _mapController = MapController();
  LatLng _ubicacionUsuario = const LatLng(-13.5164, -71.9772);
  bool _ubicacionObtenida = false;

  AtractivoTuristico? _atractivoSeleccionado;
  ResultadoBusqueda? _lugarExternoSeleccionado;
  String? _circuitoSeleccionadoId;
  List<LatLng> _puntosRutaActiva = [];
  bool _cargandoRuta = false;

  /// Ruta a pie desde la ubicación GPS del usuario hasta el lugar seleccionado.
  RutaPeatonal? _rutaDesdeUbicacion;
  bool _calculandoRutaDesdeUbicacion = false;

  /// Distancia máxima (km) para ofrecer una ruta a pie dentro de Cusco.
  static const double _distanciaMaximaKm = 30;
  static const double _radioAlertaProximidadM = 120;
  FiltroAforo _filtroActual = FiltroAforo.todos;

  late List<AtractivoTuristico> _atractivos =
  AtractivosLocalesDatasource.obtenerAtractivosBase();
  final AforoSinteticoService _aforoService = AforoSinteticoService();
  StreamSubscription<List<AtractivoTuristico>>? _flujoSub;
  bool _modoOffline = false;
  final Set<String> _alertadosProximidad = {};

  @override
  void initState() {
    super.initState();
    _obtenerUbicacionActual();
    if (widget.habilitarFlujoEnVivo) {
      _flujoSub = _aforoService
          .emitirFlujoSensores(
        _atractivos,
        intervalo: const Duration(seconds: 12),
      )
          .listen((actualizados) {
        if (!mounted) return;
        setState(() {
          _atractivos = actualizados;
          if (_atractivoSeleccionado != null) {
            final match = actualizados.where(
                  (a) => a.idAtractivo == _atractivoSeleccionado!.idAtractivo,
            );
            if (match.isNotEmpty) {
              _atractivoSeleccionado = match.first;
            }
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _flujoSub?.cancel();
    super.dispose();
  }

  /// Solicita permiso y obtiene la posición GPS actual.
  /// Devuelve true si se obtuvo una ubicación real del dispositivo.
  Future<bool> _obtenerUbicacionActual() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return false;
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (mounted) {
        setState(() {
          _ubicacionUsuario = LatLng(pos.latitude, pos.longitude);
          _ubicacionObtenida = true;
        });
        _verificarProximidadZonasCriticas();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Alerta al turista si se encuentra cerca de una zona en estado saturado.
  void _verificarProximidadZonasCriticas() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    const distanciaCalc = Distance();

    for (final atractivo in _atractivos) {
      if (atractivo.obtenerEstadoAforo() != NivelAforo.saturado) continue;
      if (_alertadosProximidad.contains(atractivo.idAtractivo)) continue;

      final pos = _coordenadaDe(atractivo);
      final metros = distanciaCalc.as(LengthUnit.Meter, _ubicacionUsuario, pos);
      if (metros <= _radioAlertaProximidadM) {
        _alertadosProximidad.add(atractivo.idAtractivo);
        final pct = atractivo.calcularPorcentajeOcupacion().round();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade800,
            duration: const Duration(seconds: 5),
            content: Text(l10n.alertaProximidad(atractivo.nombre, pct)),
            action: SnackBarAction(
              label: l10n.verDesvio,
              textColor: Colors.white,
              onPressed: () => _seleccionarAtractivo(atractivo),
            ),
          ),
        );
        break;
      }
    }
  }

  static LatLng _coordenadaDe(AtractivoTuristico atractivo) {
    final partes = atractivo.coordenadasGps.split(',');
    return LatLng(double.parse(partes[0]), double.parse(partes[1]));
  }

  /// Traza la ruta a pie desde la ubicación actual del usuario hasta [destino].
  /// Si ya hay una ruta trazada, la quita.
  Future<void> _trazarRutaDesdeMiUbicacion(LatLng destino) async {
    if (_rutaDesdeUbicacion != null) {
      _quitarRutaDesdeUbicacion();
      return;
    }

    setState(() => _calculandoRutaDesdeUbicacion = true);
    try {
      final hayUbicacion = await _obtenerUbicacionActual();
      if (!hayUbicacion) {
        _mostrarAviso(
          'No pudimos obtener tu ubicación. Activa el GPS y permite el acceso a la ubicación.',
        );
        return;
      }

      final origen = _ubicacionUsuario;
      final distanciaKm =
      const Distance().as(LengthUnit.Kilometer, origen, destino);
      if (distanciaKm > _distanciaMaximaKm) {
        _mostrarAviso(
          'Estás a ${distanciaKm.round()} km de este lugar. Las rutas a pie solo están disponibles dentro de Cusco.',
        );
        return;
      }

      final ruta = await OsrmRoutingService.obtenerRutaDetallada(
        origen,
        destino,
        client: widget.clienteRutas,
        tiempoLimite: const Duration(seconds: 8),
      );
      if (!mounted) return;
      if (ruta == null || ruta.puntos.isEmpty) {
        setState(() => _modoOffline = true);
        _mostrarAviso(
            'No se pudo calcular la ruta. Revisa tu conexión a internet.');
        return;
      }

      setState(() {
        _modoOffline = false;
        _rutaDesdeUbicacion = ruta;
        _circuitoSeleccionadoId = null; // reemplaza a un desvío trazado
        _puntosRutaActiva = ruta.puntos;
      });
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints([origen, destino, ...ruta.puntos]),
          padding:
          const EdgeInsets.only(top: 140, bottom: 300, left: 45, right: 45),
        ),
      );
    } finally {
      if (mounted) setState(() => _calculandoRutaDesdeUbicacion = false);
    }
  }

  void _quitarRutaDesdeUbicacion() {
    setState(() {
      _rutaDesdeUbicacion = null;
      _puntosRutaActiva = [];
    });
  }

  void _mostrarAviso(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(mensaje), backgroundColor: Colors.orange.shade800),
      );
  }

  /// Botón "Cómo llegar desde mi ubicación" o, si ya hay ruta, su resumen.
  Widget _buildComoLlegar(LatLng destino, {bool destinoSaturado = false}) {
    final ruta = _rutaDesdeUbicacion;

    if (ruta == null) {
      return SizedBox(
        width: double.infinity,
        height: 40,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.indigo,
            side: const BorderSide(color: Colors.indigo),
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: _calculandoRutaDesdeUbicacion
              ? null
              : () => _trazarRutaDesdeMiUbicacion(destino),
          icon: _calculandoRutaDesdeUbicacion
              ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Colors.indigo),
          )
              : const Icon(Icons.directions_walk, size: 18),
          label: Text(
            _calculandoRutaDesdeUbicacion
                ? 'Calculando ruta...'
                : 'Cómo llegar desde mi ubicación',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF90CAF9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.directions_walk,
                  color: Color(0xFF1565C0), size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${ruta.textoDuracion} · ${ruta.textoDistancia} desde tu ubicación',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0D47A1),
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 30),
                ),
                onPressed: _quitarRutaDesdeUbicacion,
                child: const Text('Quitar ruta', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          if (destinoSaturado)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Este lugar está saturado ahora. Considera las rutas alternas de arriba.',
                style: TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFFC62828),
                    fontWeight: FontWeight.w500),
              ),
            ),
        ],
      ),
    );
  }

  List<AtractivoTuristico> get _atractivosFiltrados {
    switch (_filtroActual) {
      case FiltroAforo.soloCriticos:
        return _atractivos
            .where((a) => a.obtenerEstadoAforo() == NivelAforo.saturado)
            .toList();
      case FiltroAforo.zonasLibres:
        return _atractivos
            .where((a) => a.obtenerEstadoAforo() == NivelAforo.optimo)
            .toList();
      case FiltroAforo.todos:
        return _atractivos;
    }
  }

  // BUSCADOR HÍBRIDO (LOCAL + OPENSTREETMAP NOMINATIM CUSCO)
  Future<Iterable<ResultadoBusqueda>> _ejecutarBusqueda(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    List<ResultadoBusqueda> resultados = [];

    // 1. Coincidencias en los atractivos locales (prioridad con semáforo)
    final locales = _atractivos.where((a) =>
    a.nombre.toLowerCase().contains(q) ||
        a.tramo.toLowerCase().contains(q));

    for (var a in locales) {
      final partes = a.coordenadasGps.split(',');
      resultados.add(
        ResultadoBusqueda(
          titulo: a.nombre,
          subtitulo: a.tramo,
          coordenada: LatLng(double.parse(partes[0]), double.parse(partes[1])),
          atractivoLocal: a,
          esExterno: false,
        ),
      );
    }

    // 2. Si el texto tiene al menos 3 caracteres, consulta OpenStreetMap acotado a Cusco
    if (q.length >= 3) {
      final externos = await NominatimService.buscarEnCusco(
        query,
        client: widget.clienteRutas,
      );
      for (final item in externos) {
        resultados.add(
          ResultadoBusqueda(
            titulo: item.titulo,
            subtitulo: item.subtitulo,
            coordenada: item.coordenada,
            esExterno: true,
          ),
        );
      }
    }

    return resultados;
  }

  void _seleccionarAtractivo(AtractivoTuristico atractivo) {
    setState(() {
      _atractivoSeleccionado = atractivo;
      _lugarExternoSeleccionado = null;
      _circuitoSeleccionadoId = null;
      _puntosRutaActiva = [];
      _cargandoRuta = false;
      _rutaDesdeUbicacion = null;
    });
    final partes = atractivo.coordenadasGps.split(',');
    final pos = LatLng(double.parse(partes[0]), double.parse(partes[1]));
    _mapController.move(pos, 16.5);
  }

  void _seleccionarLugarExterno(ResultadoBusqueda lugar) {
    setState(() {
      _lugarExternoSeleccionado = lugar;
      _atractivoSeleccionado = null;
      _circuitoSeleccionadoId = null;
      _puntosRutaActiva = [];
      _cargandoRuta = false;
      _rutaDesdeUbicacion = null;
    });
    _mapController.move(lugar.coordenada, 17.0);
  }

  /// true si hay un usuario autenticado (no invitado). Si Firebase no está
  /// disponible se trata como modo invitado.
  bool get _haySesionIniciada {
    try {
      return AuthService.instancia.usuarioFirebaseActual != null;
    } catch (_) {
      return false;
    }
  }

  /// Cierra la sesión en Firebase y Google (para que la próxima vez se pueda
  /// elegir otra cuenta) y vuelve al login destruyendo la pila de navegación.
  Future<void> _cerrarSesion() async {
    try {
      await AuthService.instancia.cerrarSesion();
    } catch (e) {
      // Sin sesión activa (p. ej. modo invitado) igualmente se vuelve al login.
      debugPrint('Cierre de sesión sin sesión activa: $e');
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
    );
  }

  void _cerrarDetalle() {
    setState(() {
      _atractivoSeleccionado = null;
      _lugarExternoSeleccionado = null;
      _circuitoSeleccionadoId = null;
      _puntosRutaActiva = [];
      _cargandoRuta = false;
      _rutaDesdeUbicacion = null;
    });
  }

  Future<void> _seleccionarRuta(Map<String, dynamic> opcion) async {
    final String id = opcion['id'] as String;

    if (_circuitoSeleccionadoId == id) {
      setState(() {
        _circuitoSeleccionadoId = null;
        _puntosRutaActiva = [];
      });
      return;
    }

    setState(() {
      _circuitoSeleccionadoId = id;
      _cargandoRuta = true;
      _rutaDesdeUbicacion =
      null; // el desvío reemplaza a la ruta desde la ubicación
    });

    final partes = _atractivoSeleccionado!.coordenadasGps.split(',');
    final origen = LatLng(double.parse(partes[0]), double.parse(partes[1]));
    final destino = opcion['destino'] as LatLng;

    List<LatLng> rutaCalculada = await OsrmRoutingService.obtenerRutaPeatonal(
        origen, destino,
        client: widget.clienteRutas);

    if (rutaCalculada.isEmpty || rutaCalculada.length > 80) {
      rutaCalculada = List<LatLng>.from(opcion['puntosDirectos'] as List);
    }

    if (mounted) {
      setState(() {
        _puntosRutaActiva = rutaCalculada;
        _cargandoRuta = false;
      });

      if (_puntosRutaActiva.isNotEmpty) {
        final bounds = LatLngBounds.fromPoints(_puntosRutaActiva);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.only(
                top: 140, bottom: 260, left: 45, right: 45),
          ),
        );
      }
    }
  }

  Widget _buildTarjetaCongestion(AtractivoTuristico atractivo) {
    final nivel = atractivo.obtenerEstadoAforo();
    final double ocupacion = atractivo.calcularPorcentajeOcupacion();
    final bool tieneAforoValido = atractivo.aforoMaximo > 0;
    final bool esSaturado = nivel == NivelAforo.saturado;
    final bool tieneOpcionesDesvio = AtractivosLocalesDatasource.opcionesDesvio
        .containsKey(atractivo.idAtractivo);

    String etiquetaNivel;
    Color colorNivel;
    Color bgNivel;
    Color borderNivel;

    switch (nivel) {
      case NivelAforo.saturado:
        etiquetaNivel = 'Alta';
        colorNivel = const Color(0xFFC62828);
        bgNivel = const Color(0xFFFFEBEE);
        borderNivel = const Color(0xFFFFCDD2);
        break;
      case NivelAforo.moderado:
        etiquetaNivel = 'Moderada';
        colorNivel = const Color(0xFFE65100);
        bgNivel = const Color(0xFFFFF3E0);
        borderNivel = const Color(0xFFFFE0B2);
        break;
      case NivelAforo.optimo:
        etiquetaNivel = 'Baja';
        colorNivel = const Color(0xFF2E7D32);
        bgNivel = const Color(0xFFE8F5E9);
        borderNivel = const Color(0xFFC8E6C9);
        break;
    }

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.44,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.15),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              atractivo.nombre,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: bgNivel,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: borderNivel, width: 1),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: colorNivel,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  etiquetaNivel,
                                  style: TextStyle(
                                    color: colorNivel,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(Icons.place_outlined,
                              size: 13, color: Colors.blueGrey.shade400),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              atractivo.tramo,
                              style: TextStyle(
                                color: Colors.blueGrey.shade600,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _cerrarDetalle,
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(Icons.close,
                        size: 18, color: Colors.blueGrey.shade400),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Nivel de ocupación',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B)),
                  ),
                ),
                Text(
                  tieneAforoValido ? '${ocupacion.toStringAsFixed(1)}%' : 'N/D',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: tieneAforoValido ? colorNivel : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: tieneAforoValido
                    ? (ocupacion / 100.0).clamp(0.0, 1.0)
                    : 0.0,
                minHeight: 7,
                backgroundColor: const Color(0xFFF1F5F9),
                valueColor: AlwaysStoppedAnimation<Color>(colorNivel),
              ),
            ),
            if (esSaturado && tieneOpcionesDesvio) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.alt_route, size: 15, color: Colors.indigo),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Toca una ruta para ver el camino en el mapa:',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B)),
                    ),
                  ),
                  if (_cargandoRuta) ...[
                    const Spacer(),
                    const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.indigo),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              ...AtractivosLocalesDatasource
                  .opcionesDesvio[atractivo.idAtractivo]!
                  .map((opcion) {
                final bool esSeleccionado =
                    _circuitoSeleccionadoId == opcion['id'];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 5.0),
                  child: InkWell(
                    onTap: () => _seleccionarRuta(opcion),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: esSeleccionado
                            ? const Color(0xFFE8EAF6)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: esSeleccionado
                              ? Colors.indigo
                              : const Color(0xFFE2E8F0),
                          width: esSeleccionado ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            esSeleccionado
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: esSeleccionado
                                ? Colors.indigo
                                : Colors.blueGrey.shade300,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              opcion['nombre'] as String,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: esSeleccionado
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: esSeleccionado
                                    ? Colors.indigo.shade900
                                    : Colors.black87,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${opcion['tiempo']} (${opcion['distancia']})',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: esSeleccionado
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: esSeleccionado
                                  ? Colors.indigo
                                  : Colors.blueGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ] else if (!esSaturado) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFC8E6C9)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline,
                        color: Color(0xFF2E7D32), size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Espacio con tránsito fluido. No se requieren desvíos.',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF1B5E20),
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            _buildComoLlegar(
              _coordenadaDe(atractivo),
              destinoSaturado: esSaturado && tieneOpcionesDesvio,
            ),
            const SizedBox(height: 8),
            if (atractivo.circuitoAlternativo != null)
              SizedBox(
                width: double.infinity,
                height: 40,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => RutaAlternaScreen(
                          circuito: atractivo.circuitoAlternativo!,
                          origenNombre: atractivo.nombre,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.navigation_outlined, size: 16),
                  label: const Text(
                    'Ver detalle del circuito',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Tarjeta informativa si el usuario buscó un lugar general fuera del monitoreo de aforo
  Widget _buildTarjetaLugarExterno(ResultadoBusqueda lugar) {
    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.15),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_city, color: Colors.indigo, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  lugar.titulo,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _cerrarDetalle,
                child: const Padding(
                  padding: EdgeInsets.all(4.0),
                  child: Icon(Icons.close, size: 18, color: Colors.grey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            lugar.subtitulo,
            style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 15, color: Colors.blueGrey),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Lugar georreferenciado vía OSM. Fuera del área de aforo lítico crítico.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF475569)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _buildComoLlegar(lugar.coordenada),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: IdiomaController.localeActual,
      builder: (context, _, _) {
        final l10n = AppLocalizations.of(context);
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.mapaEnVivoTitulo),
            backgroundColor: AppTheme.colorPrimario,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: const Icon(Icons.health_and_safety_outlined),
                tooltip: l10n.emergenciasTooltip,
                onPressed: () => EmergenciasSheet.mostrar(context),
              ),
              TextButton(
                onPressed: IdiomaController.alternarIdioma,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(40, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  l10n.codigoIdiomaCorto,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              if (_haySesionIniciada)
                IconButton(
                  icon: const Icon(Icons.account_circle_outlined),
                  tooltip: l10n.miPerfil,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const PerfilScreen()),
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: l10n.cerrarSesion,
                onPressed: _cerrarSesion,
              ),
            ],
          ),
          body: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: const LatLng(-13.5159, -71.9772),
                  initialZoom: 15.8,
                  onTap: (tapPosition, point) => _cerrarDetalle(),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.turismoseguro.cusco',
                  ),
                  PolylineLayer(
                    polylines: [
                      if (_puntosRutaActiva.isNotEmpty)
                        Polyline(
                          points: _puntosRutaActiva,
                          strokeWidth: 5.0,
                          color: const Color(0xFF1976D2),
                        ),
                    ],
                  ),
                  CircleLayer(
                    circles: _atractivosFiltrados.map((atractivo) {
                      final partes = atractivo.coordenadasGps.split(',');
                      final pos = LatLng(
                          double.parse(partes[0]), double.parse(partes[1]));
                      final esSaturado =
                          atractivo.obtenerEstadoAforo() == NivelAforo.saturado;
                      final esModerado =
                          atractivo.obtenerEstadoAforo() == NivelAforo.moderado;

                      Color color = esSaturado
                          ? Colors.red
                          : (esModerado ? Colors.orange : Colors.green);

                      return CircleMarker(
                        point: pos,
                        radius: esSaturado ? 32 : 22,
                        useRadiusInMeter: true,
                        color: color.withValues(alpha: 0.30),
                        borderColor: color,
                        borderStrokeWidth: 2,
                      );
                    }).toList(),
                  ),
                  MarkerLayer(
                    markers: [
                      if (_ubicacionObtenida)
                        Marker(
                          point: _ubicacionUsuario,
                          width: 40,
                          height: 40,
                          child: const Icon(Icons.my_location,
                              color: Colors.blueAccent, size: 28),
                        ),
                      // Marcador de lugar buscado externamente
                      if (_lugarExternoSeleccionado != null)
                        Marker(
                          point: _lugarExternoSeleccionado!.coordenada,
                          width: 45,
                          height: 45,
                          child: const Icon(Icons.location_on,
                              color: Colors.deepPurple, size: 40),
                        ),
                      ..._atractivosFiltrados.map((atractivo) {
                        final partes = atractivo.coordenadasGps.split(',');
                        final pos = LatLng(
                            double.parse(partes[0]), double.parse(partes[1]));
                        final esSaturado = atractivo.obtenerEstadoAforo() ==
                            NivelAforo.saturado;
                        final esModerado = atractivo.obtenerEstadoAforo() ==
                            NivelAforo.moderado;

                        Color color = esSaturado
                            ? Colors.red.shade700
                            : (esModerado
                            ? Colors.orange.shade700
                            : Colors.green.shade700);

                        return Marker(
                          point: pos,
                          width: 44,
                          height: 44,
                          child: GestureDetector(
                            onTap: () => _seleccionarAtractivo(atractivo),
                            child:
                            Icon(Icons.location_on, color: color, size: 38),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),

              // BARRA DE BÚSQUEDA TIPO GOOGLE MAPS CON OSM NOMINATIM + CHIPS
              Positioned(
                top: 10,
                left: 12,
                right: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Card(
                      elevation: 4,
                      shadowColor: Colors.black26,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 2),
                        child: Row(
                          children: [
                            const Icon(Icons.search,
                                color: Colors.indigo, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Autocomplete<ResultadoBusqueda>(
                                displayStringForOption: (option) =>
                                option.titulo,
                                optionsBuilder:
                                    (TextEditingValue textEditingValue) async {
                                  return await _ejecutarBusqueda(
                                      textEditingValue.text);
                                },
                                onSelected: (ResultadoBusqueda seleccion) {
                                  FocusScope.of(context).unfocus();
                                  if (seleccion.atractivoLocal != null) {
                                    _seleccionarAtractivo(
                                        seleccion.atractivoLocal!);
                                  } else {
                                    _seleccionarLugarExterno(seleccion);
                                  }
                                },
                                fieldViewBuilder: (context, textController,
                                    focusNode, onFieldSubmitted) {
                                  return TextField(
                                    controller: textController,
                                    focusNode: focusNode,
                                    style: const TextStyle(fontSize: 13.5),
                                    decoration: InputDecoration(
                                      hintText:
                                      'Buscar en Cusco (calles, plazas, locales)...',
                                      hintStyle: TextStyle(
                                          color: Colors.blueGrey.shade400,
                                          fontSize: 13),
                                      border: InputBorder.none,
                                      isDense: true,
                                    ),
                                  );
                                },
                                optionsViewBuilder:
                                    (context, onSelected, options) {
                                  return Align(
                                    alignment: Alignment.topLeft,
                                    child: Material(
                                      color: Colors.white,
                                      elevation: 6,
                                      borderRadius: BorderRadius.circular(12),
                                      clipBehavior: Clip.antiAlias,
                                      child: SizedBox(
                                        width:
                                        MediaQuery.of(context).size.width -
                                            48,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxHeight: 250),
                                          child: ListView.separated(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 4),
                                            shrinkWrap: true,
                                            itemCount: options.length,
                                            separatorBuilder: (_, _) =>
                                            const Divider(height: 1),
                                            itemBuilder: (context, index) {
                                              final opcion =
                                              options.elementAt(index);
                                              final esLocal = !opcion.esExterno;
                                              final esCritico = esLocal &&
                                                  opcion.atractivoLocal!
                                                      .obtenerEstadoAforo() ==
                                                      NivelAforo.saturado;

                                              return ListTile(
                                                dense: true,
                                                leading: Icon(
                                                  esLocal
                                                      ? Icons.local_activity
                                                      : Icons.place,
                                                  size: 20,
                                                  color: esLocal
                                                      ? (esCritico
                                                      ? Colors.red
                                                      : Colors.green)
                                                      : Colors.indigo,
                                                ),
                                                title: Text(
                                                  opcion.titulo,
                                                  style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                      FontWeight.w600),
                                                  maxLines: 1,
                                                  overflow:
                                                  TextOverflow.ellipsis,
                                                ),
                                                subtitle: Text(
                                                  opcion.subtitulo,
                                                  style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.blueGrey),
                                                  maxLines: 1,
                                                  overflow:
                                                  TextOverflow.ellipsis,
                                                ),
                                                trailing: esLocal
                                                    ? Text(
                                                  '${opcion.atractivoLocal!.calcularPorcentajeOcupacion().toStringAsFixed(0)}%',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight:
                                                    FontWeight.bold,
                                                    color: esCritico
                                                        ? Colors.red
                                                        : Colors.green
                                                        .shade700,
                                                  ),
                                                )
                                                    : const Icon(
                                                    Icons.arrow_outward,
                                                    size: 14,
                                                    color: Colors.grey),
                                                onTap: () => onSelected(opcion),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            if (_atractivoSeleccionado != null ||
                                _lugarExternoSeleccionado != null)
                              IconButton(
                                icon: const Icon(Icons.clear,
                                    size: 18, color: Colors.grey),
                                onPressed: _cerrarDetalle,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text(
                                '${l10n.filtroTodos} (${_atractivos.length})',
                                style: const TextStyle(fontSize: 11.5)),
                            selected: _filtroActual == FiltroAforo.todos,
                            onSelected: (val) =>
                                setState(() => _filtroActual = FiltroAforo.todos),
                          ),
                          const SizedBox(width: 6),
                          ChoiceChip(
                            label: Text(l10n.filtroCriticos,
                                style: const TextStyle(fontSize: 11.5)),
                            selected: _filtroActual == FiltroAforo.soloCriticos,
                            selectedColor: const Color(0xFFFFCDD2),
                            onSelected: (val) => setState(
                                    () => _filtroActual = FiltroAforo.soloCriticos),
                          ),
                          const SizedBox(width: 6),
                          ChoiceChip(
                            label: Text(l10n.filtroLibres,
                                style: const TextStyle(fontSize: 11.5)),
                            selected: _filtroActual == FiltroAforo.zonasLibres,
                            selectedColor: const Color(0xFFC8E6C9),
                            onSelected: (val) => setState(
                                    () => _filtroActual = FiltroAforo.zonasLibres),
                          ),
                        ],
                      ),
                    ),
                    if (_modoOffline) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade700),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.wifi_off,
                                size: 15, color: Colors.amber.shade900),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.modoOfflineBanner,
                                style: TextStyle(
                                    fontSize: 11, color: Colors.amber.shade900),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Tarjetas contextuales inferiores
              if (_atractivoSeleccionado != null)
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: SafeArea(
                    top: false,
                    child: _buildTarjetaCongestion(_atractivoSeleccionado!),
                  ),
                ),

              if (_lugarExternoSeleccionado != null)
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: SafeArea(
                    top: false,
                    child:
                    _buildTarjetaLugarExterno(_lugarExternoSeleccionado!),
                  ),
                ),
            ],
          ),
          floatingActionButton: (_atractivoSeleccionado != null ||
              _lugarExternoSeleccionado != null)
              ? null
              : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton.small(
                heroTag: 'btn_gps',
                backgroundColor: AppTheme.superficieBlanca,
                foregroundColor: const Color(0xFF0F172A),
                onPressed: () =>
                    _mapController.move(_ubicacionUsuario, 16.5),
                child: const Icon(Icons.gps_fixed),
              ),
              const SizedBox(height: 10),
              FloatingActionButton(
                heroTag: 'btn_chatbot',
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
                elevation: 6,
                shape: const CircleBorder(
                  side: BorderSide(color: Colors.white, width: 1.5),
                ),
                clipBehavior: Clip.antiAlias,
                tooltip: 'Asistente Peatonal',
                onPressed: () => ChatbotSheet.mostrar(
                  context,
                  atractivos: _atractivos,
                ),
                child: SizedBox.expand(
                  child: Image.asset(
                    'assets/images/chatbot_avatar.jpeg',
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    errorBuilder: (_, _, _) =>
                    const Icon(Icons.smart_toy, size: 28),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
