import 'package:latlong2/latlong.dart';
import '../../domain/models/atractivo_turistico.dart';
import '../../domain/models/circuito_alternativo.dart';

/// Fuente local de nodos patrimoniales monitoreados y sus opciones de desvío
/// en el Centro Histórico de Cusco (respaldo offline inmediato).
class AtractivosLocalesDatasource {
  AtractivosLocalesDatasource._();

  static List<AtractivoTuristico> obtenerAtractivosBase() => [
        AtractivoTuristico(
          idAtractivo: 'hatun_rumiyoc',
          nombre: 'Calle Hatun Rumiyoc (Piedra 12 Ángulos)',
          tramo: 'Calle Hatun Rumiyoc (Triunfo - San Blas)',
          coordenadasGps: '-13.5159,-71.9772',
          aforoMaximo: 200,
          aforoActual: 178,
          velocidadTransito: 0.18,
          circuitoAlternativo: CircuitoAlternativo(
            idCircuito: 'circuito_san_cristobal',
            nombreCircuito:
                'Circuito Tradicional San Cristóbal y Siete Borreguitos',
            tiempoEstimadoMin: 18,
            distanciaKm: 1.2,
            porcentajeCongestion: 15,
            descripcionCultural:
                'Ruta patrimonial alterna que bordea Choquechaka y Saphy, reduciendo el desgaste lítico en Hatun Rumiyoc.',
            garantiaSeguridad:
                'Patrullaje permanente de la Policía de Turismo (POLTUR)',
            perfilTopografico: PerfilTopografico(
              desnivel: '+38 m (Pendiente 6.2%)',
              calzada: 'Empedrado y gradas coloniales',
              advertencia:
                  'Contiene escalinatas coloniales. Tránsito sugerido a ritmo moderado.',
            ),
            checkpoints: [
              CheckpointPeatonal(
                numero: '1',
                nombre: 'Desvío inicial por Calle Choquechaka',
                detalle: 'Vía lateral ancha con calzada regular (0 - 300 m)',
              ),
              CheckpointPeatonal(
                numero: '2',
                nombre: 'Paso por Acueducto Sapantiana',
                detalle: 'Monumento colonial de desfogue cultural (300 - 750 m)',
              ),
              CheckpointPeatonal(
                numero: '3',
                nombre: 'Callejón Siete Borreguitos y Saphy',
                detalle: 'Corredor empinado hacia miradores (750 - 1050 m)',
              ),
              CheckpointPeatonal(
                numero: '4',
                nombre: 'Llegada: Plazoleta San Cristóbal',
                detalle: 'Zona de aforo libre y descanso panorámico (1.2 km)',
              ),
            ],
          ),
        ),
        AtractivoTuristico(
          idAtractivo: 'cuesta_san_blas',
          nombre: 'Cuesta de San Blas',
          tramo: 'Acceso Barrio Artesanal',
          coordenadasGps: '-13.5151,-71.9763',
          aforoMaximo: 160,
          aforoActual: 140,
          velocidadTransito: 0.25,
          circuitoAlternativo: CircuitoAlternativo(
            idCircuito: 'calle_choquechaka',
            nombreCircuito: 'Desvío Choquechaka y Nazarenas',
            tiempoEstimadoMin: 12,
            distanciaKm: 0.8,
            porcentajeCongestion: 20,
            descripcionCultural:
                'Vía alterna empedrada y tranquila paralela a la Cuesta de San Blas, con menor flujo peatonal.',
            garantiaSeguridad:
                'Zona monitoreada con cámaras y serenazgo municipal',
            perfilTopografico: PerfilTopografico(
              desnivel: '+22 m (Pendiente 4.1%)',
              calzada: 'Adoquín colonial y veredas',
              advertencia:
                  'Vía estrecha en tramos. Evitar en horas de alta concurrencia artesanal.',
            ),
            checkpoints: [
              CheckpointPeatonal(
                numero: '1',
                nombre: 'Ingreso por Calle Choquechaka',
                detalle: 'Desvío desde la base de la Cuesta de San Blas (0 - 200 m)',
              ),
              CheckpointPeatonal(
                numero: '2',
                nombre: 'Cruce Plazoleta Succia',
                detalle: 'Espacio abierto con galerías artesanales (200 - 500 m)',
              ),
              CheckpointPeatonal(
                numero: '3',
                nombre: 'Llegada: Plazoleta de las Nazarenas',
                detalle: 'Zona de aforo reducido y acceso a museos (0.8 km)',
              ),
            ],
          ),
        ),
        AtractivoTuristico(
          idAtractivo: 'calle_triunfo',
          nombre: 'Calle Triunfo',
          tramo: 'Plaza de Armas - Hatun Rumiyoc',
          coordenadasGps: '-13.5164,-71.9778',
          aforoMaximo: 220,
          aforoActual: 195,
          velocidadTransito: 0.20,
          circuitoAlternativo: CircuitoAlternativo(
            idCircuito: 'plazoleta_nazarenas',
            nombreCircuito: 'Corredor Cultural Palacio Inka Rocha - Nazarenas',
            tiempoEstimadoMin: 10,
            distanciaKm: 0.6,
            porcentajeCongestion: 22,
            descripcionCultural:
                'Recorrido cultural por el Palacio Inka Rocha hasta la Plazoleta de las Nazarenas, con menor presión peatonal.',
            garantiaSeguridad:
                'Presencia constante de seguridad ciudadana y POLTUR',
            perfilTopografico: PerfilTopografico(
              desnivel: '+15 m (Pendiente 2.8%)',
              calzada: 'Calzada empedrada ancha',
              advertencia:
                  'Tramo con mayor amplitud. Apto para turistas con movilidad reducida.',
            ),
            checkpoints: [
              CheckpointPeatonal(
                numero: '1',
                nombre: 'Desvío desde Calle Triunfo',
                detalle: 'Giro hacia Palacio Inka Rocha (0 - 150 m)',
              ),
              CheckpointPeatonal(
                numero: '2',
                nombre: 'Frente al Palacio Inka Rocha',
                detalle: 'Hito arquitectónico colonial (150 - 400 m)',
              ),
              CheckpointPeatonal(
                numero: '3',
                nombre: 'Llegada: Plazoleta de las Nazarenas',
                detalle: 'Acceso al Museo Precolombino (0.6 km)',
              ),
            ],
          ),
        ),
        AtractivoTuristico(
          idAtractivo: 'plaza_san_blas',
          nombre: 'Plazoleta de San Blas',
          tramo: 'Zona de Galerías y Templos',
          coordenadasGps: '-13.5147,-71.9754',
          aforoMaximo: 350,
          aforoActual: 210,
          velocidadTransito: 0.85,
          circuitoAlternativo: null,
        ),
        AtractivoTuristico(
          idAtractivo: 'calle_loreto',
          nombre: 'Calle Loreto (Intikijllu)',
          tramo: 'Acllahuasi - Compañía de Jesús',
          coordenadasGps: '-13.5173,-71.9787',
          aforoMaximo: 180,
          aforoActual: 115,
          velocidadTransito: 0.90,
          circuitoAlternativo: CircuitoAlternativo(
            idCircuito: 'calle_maruri',
            nombreCircuito: 'Desfogue Peatonal Calle Maruri',
            tiempoEstimadoMin: 8,
            distanciaKm: 0.5,
            porcentajeCongestion: 28,
            descripcionCultural:
                'Vía ancha de salida patrimonial desde Calle Loreto hacia la Avenida El Sol, con bajo nivel de congestión.',
            garantiaSeguridad:
                'Patrullaje integrado del centro histórico de Cusco',
            perfilTopografico: PerfilTopografico(
              desnivel: '-10 m (Descenso 2.0%)',
              calzada: 'Calle ancha asfaltada y empedrada',
              advertencia:
                  'Vía de bajada. Cruce con tráfico vehicular en intersección con Av. El Sol.',
            ),
            checkpoints: [
              CheckpointPeatonal(
                numero: '1',
                nombre: 'Salida por Calle Loreto',
                detalle: 'Desvío hacia Calle Maruri (0 - 150 m)',
              ),
              CheckpointPeatonal(
                numero: '2',
                nombre: 'Tramo Maruri - Pampa del Castillo',
                detalle: 'Corredor amplio de descenso (150 - 400 m)',
              ),
              CheckpointPeatonal(
                numero: '3',
                nombre: 'Llegada: Avenida El Sol',
                detalle: 'Acceso a transporte y zona comercial (0.5 km)',
              ),
            ],
          ),
        ),
        AtractivoTuristico(
          idAtractivo: 'calle_maruri',
          nombre: 'Calle Maruri - Cabildo',
          tramo: 'Av. El Sol - Pampa del Castillo',
          coordenadasGps: '-13.5178,-71.9775',
          aforoMaximo: 450,
          aforoActual: 130,
          velocidadTransito: 1.40,
          circuitoAlternativo: null,
        ),
        AtractivoTuristico(
          idAtractivo: 'calle_choquechaka',
          nombre: 'Calle Choquechaka',
          tramo: 'San Blas - Saphy',
          coordenadasGps: '-13.5142,-71.9760',
          aforoMaximo: 320,
          aforoActual: 75,
          velocidadTransito: 1.30,
          circuitoAlternativo: null,
        ),
        AtractivoTuristico(
          idAtractivo: 'siete_borreguitos',
          nombre: 'Callejón Siete Borreguitos y Sapantiana',
          tramo: 'Pumacurco - Acueducto',
          coordenadasGps: '-13.5135,-71.9780',
          aforoMaximo: 250,
          aforoActual: 50,
          velocidadTransito: 1.25,
          circuitoAlternativo: null,
        ),
        AtractivoTuristico(
          idAtractivo: 'plazoleta_nazarenas',
          nombre: 'Plazoleta de las Nazarenas',
          tramo: 'Museo Precolombino - Palacio Nazarenas',
          coordenadasGps: '-13.5148,-71.9786',
          aforoMaximo: 380,
          aforoActual: 85,
          velocidadTransito: 1.35,
          circuitoAlternativo: null,
        ),
        AtractivoTuristico(
          idAtractivo: 'circuito_san_cristobal',
          nombre: 'Mirador San Cristóbal y Saphy',
          tramo: 'Mirador Panorámico',
          coordenadasGps: '-13.5132,-71.9804',
          aforoMaximo: 500,
          aforoActual: 60,
          velocidadTransito: 1.50,
          circuitoAlternativo: null,
        ),
      ];

  static const Map<String, List<Map<String, dynamic>>> opcionesDesvio = {
    'hatun_rumiyoc': [
      {
        'id': 'desvio_san_cristobal',
        'nombre': 'Vía Choquechaka y San Cristóbal',
        'tiempo': '15 min',
        'distancia': '0.9 km',
        'destino': LatLng(-13.5132, -71.9804),
        'puntosDirectos': [
          LatLng(-13.5159, -71.9772),
          LatLng(-13.5154, -71.9765),
          LatLng(-13.5147, -71.9761),
          LatLng(-13.5138, -71.9770),
          LatLng(-13.5134, -71.9782),
          LatLng(-13.5131, -71.9796),
          LatLng(-13.5132, -71.9804),
        ],
      },
      {
        'id': 'desvio_nazarenas',
        'nombre': 'Vía Cuesta Palacio y Nazarenas',
        'tiempo': '7 min',
        'distancia': '0.5 km',
        'destino': LatLng(-13.5148, -71.9786),
        'puntosDirectos': [
          LatLng(-13.5159, -71.9772),
          LatLng(-13.5157, -71.9776),
          LatLng(-13.5150, -71.9783),
          LatLng(-13.5148, -71.9786),
        ],
      },
    ],
    'cuesta_san_blas': [
      {
        'id': 'desvio_choquechaka',
        'nombre': 'Desvío Choquechaka - Nazarenas',
        'tiempo': '9 min',
        'distancia': '0.6 km',
        'destino': LatLng(-13.5148, -71.9786),
        'puntosDirectos': [
          LatLng(-13.5151, -71.9763),
          LatLng(-13.5146, -71.9762),
          LatLng(-13.5148, -71.9786),
        ],
      },
    ],
    'calle_triunfo': [
      {
        'id': 'desvio_palacio_nazarenas',
        'nombre': 'Desvío Palacio Inka Rocha - Nazarenas',
        'tiempo': '8 min',
        'distancia': '0.5 km',
        'destino': LatLng(-13.5148, -71.9786),
        'puntosDirectos': [
          LatLng(-13.5164, -71.9778),
          LatLng(-13.5155, -71.9790),
          LatLng(-13.5148, -71.9786),
        ],
      },
    ],
    'calle_loreto': [
      {
        'id': 'desvio_maruri',
        'nombre': 'Desfogue Calle Maruri hacia Av. El Sol',
        'tiempo': '6 min',
        'distancia': '0.4 km',
        'destino': LatLng(-13.5178, -71.9775),
        'puntosDirectos': [
          LatLng(-13.5173, -71.9787),
          LatLng(-13.5178, -71.9775),
        ],
      },
    ],
  };
}
