import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/circuito_alternativo.dart';

class RutaAlternaScreen extends StatefulWidget {
  final CircuitoAlternativo circuito;
  final String origenNombre;

  const RutaAlternaScreen({
    super.key,
    required this.circuito,
    required this.origenNombre,
  });

  @override
  State<RutaAlternaScreen> createState() => _RutaAlternaScreenState();
}

class _RutaAlternaScreenState extends State<RutaAlternaScreen> {
  bool _enNavegacion = false;
  int _checkpointActual = 0;
  double _distanciaRecorridaM = 0;
  Position? _ultimaPosicion;
  StreamSubscription<Position>? _gpsSub;

  @override
  void dispose() {
    _gpsSub?.cancel();
    super.dispose();
  }

  void _alternarNavegacion() {
    setState(() {
      _enNavegacion = !_enNavegacion;
      if (_enNavegacion) {
        _checkpointActual = 0;
        _distanciaRecorridaM = 0;
        _ultimaPosicion = null;
      }
    });

    if (_enNavegacion) {
      _iniciarSeguimientoGps();
    } else {
      _gpsSub?.cancel();
      _gpsSub = null;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _enNavegacion
              ? 'Navegación asistida activa. Monitoreo por cuadrantes POLTUR iniciado.'
              : 'Navegación pausada.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _iniciarSeguimientoGps() async {
    try {
      final permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        return;
      }
      _gpsSub?.cancel();
      _gpsSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15,
        ),
      ).listen(
        (pos) {
          if (!mounted || !_enNavegacion) return;
          if (_ultimaPosicion != null) {
            final delta = Geolocator.distanceBetween(
              _ultimaPosicion!.latitude,
              _ultimaPosicion!.longitude,
              pos.latitude,
              pos.longitude,
            );
            setState(() {
              _distanciaRecorridaM += delta;
              _ultimaPosicion = pos;
              _actualizarCheckpointPorDistancia();
            });
          } else {
            setState(() => _ultimaPosicion = pos);
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // En entornos sin GPS activo o pruebas, la navegación sigue operativa manualmente.
    }
  }

  void _actualizarCheckpointPorDistancia() {
    final total = widget.circuito.checkpoints.length;
    if (total <= 1) return;
    final distanciaTotalM = widget.circuito.distanciaKm * 1000;
    if (distanciaTotalM <= 0) return;
    final proporcion = (_distanciaRecorridaM / distanciaTotalM).clamp(0.0, 1.0);
    final nuevoIndice = (proporcion * (total - 1)).floor();
    if (nuevoIndice > _checkpointActual) {
      _checkpointActual = nuevoIndice;
    }
  }

  void _avanzarCheckpoint() {
    final total = widget.circuito.checkpoints.length;
    if (total == 0) return;
    setState(() {
      if (_checkpointActual < total - 1) {
        _checkpointActual++;
      }
    });
    if (_checkpointActual == total - 1) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).destinoAlcanzado),
            backgroundColor: const Color(0xFF2E7D32),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final circuito = widget.circuito;
    final perfil = circuito.perfilTopografico;

    return Scaffold(
      backgroundColor: AppTheme.fondoClaro,
      appBar: AppBar(
        title: const Text('Desvío Recomendado'),
        backgroundColor: AppTheme.colorPrimario,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              circuito.nombreCircuito,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppTheme.textoPrincipal,
                height: 1.25,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              circuito.descripcionCultural,
              style: const TextStyle(
                color: AppTheme.textoSecundario,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),

            // Métricas esenciales
            Row(
              children: [
                _MetricaCard(
                  icon: Icons.straighten,
                  valor: '${circuito.distanciaKm} km',
                  label: 'Distancia',
                ),
                const SizedBox(width: 8),
                _MetricaCard(
                  icon: Icons.timer_outlined,
                  valor: '${circuito.tiempoEstimadoMin} min',
                  label: 'Tiempo',
                ),
                const SizedBox(width: 8),
                _MetricaCard(
                  icon: Icons.groups_outlined,
                  valor: '${circuito.porcentajeCongestion}%',
                  label: 'Afluencia',
                ),
              ],
            ),

            if (perfil != null) ...[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.terrain, size: 15, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${perfil.desnivel} · ${perfil.calzada}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 21),
                child: Text(
                  perfil.advertencia,
                  style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade400),
                ),
              ),
            ],

            const SizedBox(height: 18),

            // Garantía de seguridad
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFC8E6C9)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, color: Color(0xFF2E7D32), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      circuito.garantiaSeguridad,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1B5E20),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_enNavegacion && circuito.checkpoints.isNotEmpty) ...[
              const SizedBox(height: 18),
              _PanelProgresoNavegacion(
                checkpoints: circuito.checkpoints,
                indiceActual: _checkpointActual,
                distanciaRecorridaM: _distanciaRecorridaM,
                onAvanzar: _avanzarCheckpoint,
              ),
            ],

            if (circuito.checkpoints.isNotEmpty) ...[
              const SizedBox(height: 18),
              _ItinerarioDesplegable(
                checkpoints: circuito.checkpoints,
                indiceActual: _enNavegacion ? _checkpointActual : -1,
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _enNavegacion ? AppTheme.colorSaturado : AppTheme.colorPrimario,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _alternarNavegacion,
            icon: Icon(
              _enNavegacion ? Icons.stop_circle_outlined : Icons.navigation_outlined,
              size: 18,
            ),
            label: Text(
              _enNavegacion ? 'Finalizar Navegación' : 'Iniciar Navegación',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricaCard extends StatelessWidget {
  final IconData icon;
  final String valor;
  final String label;

  const _MetricaCard({
    required this.icon,
    required this.valor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.indigo, size: 19),
            const SizedBox(height: 6),
            Text(
              valor,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItinerarioDesplegable extends StatelessWidget {
  final List<CheckpointPeatonal> checkpoints;
  final int indiceActual;

  const _ItinerarioDesplegable({
    required this.checkpoints,
    this.indiceActual = -1,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          iconColor: Colors.indigo,
          collapsedIconColor: const Color(0xFF64748B),
          title: Row(
            children: [
              const Icon(Icons.alt_route, size: 16, color: Colors.indigo),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Itinerario · ${checkpoints.length} paradas',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          children: [
            for (var i = 0; i < checkpoints.length; i++)
              _buildParada(
                numero: checkpoints[i].numero,
                nombre: checkpoints[i].nombre,
                detalle: checkpoints[i].detalle,
                esUltimo: i == checkpoints.length - 1,
                completado: indiceActual >= 0 && i <= indiceActual,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildParada({
    required String numero,
    required String nombre,
    required String detalle,
    required bool esUltimo,
    bool completado = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: (completado || esUltimo)
                    ? const Color(0xFF2E7D32)
                    : Colors.indigo,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: completado
                  ? const Icon(Icons.check, color: Colors.white, size: 12)
                  : Text(
                      numero,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
            if (!esUltimo)
              Container(width: 2, height: 30, color: Colors.indigo.shade100),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: esUltimo ? 0 : 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  detalle,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PanelProgresoNavegacion extends StatelessWidget {
  final List<CheckpointPeatonal> checkpoints;
  final int indiceActual;
  final double distanciaRecorridaM;
  final VoidCallback onAvanzar;

  const _PanelProgresoNavegacion({
    required this.checkpoints,
    required this.indiceActual,
    required this.distanciaRecorridaM,
    required this.onAvanzar,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actual = checkpoints[indiceActual];
    final progreso = (indiceActual + 1) / checkpoints.length;
    final esFinal = indiceActual >= checkpoints.length - 1;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.indigo.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.my_location, size: 16, color: Colors.indigo),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${l10n.progresoCheckpoints} (${indiceActual + 1}/${checkpoints.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.indigo,
                  ),
                ),
              ),
              if (distanciaRecorridaM > 0)
                Text(
                  '${distanciaRecorridaM.round()} m',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.indigo,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progreso,
              minHeight: 6,
              backgroundColor: Colors.indigo.shade100,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.indigo),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            actual.nombre,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
          Text(
            actual.detalle,
            style: TextStyle(fontSize: 11.5, color: Colors.blueGrey.shade700),
          ),
          if (!esFinal) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onAvanzar,
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Siguiente parada', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
