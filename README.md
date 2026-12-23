# Turismo Seguro Cusco (MVP)
> **Sistema Inteligente de Regulación Dinámica de Capacidad de Carga y Desvío Peatonal Patrimonial**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart)](https://dart.dev)
[![OpenStreetMap](https://img.shields.io/badge/OSM-Nominatim-7EBC6F?logo=openstreetmap)](https://www.openstreetmap.org/)
[![Routing](https://img.shields.io/badge/Engine-OSRM_Foot-orange)](http://project-osrm.org/)
[![Firebase](https://img.shields.io/badge/Auth-Firebase-FFCA28?logo=firebase)](https://firebase.google.com/)
[![Supabase](https://img.shields.io/badge/DB-Supabase_REST-3ECF8E?logo=supabase)](https://supabase.com/)
[![Gemini](https://img.shields.io/badge/AI-Gemini_3.5_Flash_Lite-4285F4?logo=googlegemini)](https://ai.google.dev/)
[![Coverage](https://img.shields.io/badge/Coverage-%3E90%25-brightgreen)](test/)
[![Platform](https://img.shields.io/badge/Platform-Android-green?logo=android)](android/)
[![License](https://img.shields.io/badge/License-Academic-blue)]()

Proyecto desarrollado para la asignatura de **Desarrollo de Software II**, Escuela Profesional de Ingeniería Informática y de Sistemas de la **Universidad Nacional de San Antonio Abad del Cusco (UNSAAC)**.

---

## Integrantes del Equipo y Asignación de Roles (Rúbrica de Gestión)

| Integrante | Código | Rol Asignado | Responsabilidades y Criterios a Cargo | Rama de Trabajo |
| :--- | :--- | :--- | :--- | :--- |
| **Jhoel Alex Luicho Quispe** | `224871` | **Product Owner & Arquitecto de Software** | Diseño de arquitectura limpia, integración del motor geoespacial (`flutter_map` + OSRM), algoritmo de desvío dinámico por capacidad de carga lítica, geocodificación con OSM Nominatim y gestión de ramas. | `feature/dominio-jhoel` |
| **Lino Zeynt Huaracallo Arenas** | `204798` | **Frontend & Mobile UX Developer** | Implementación de vistas móviles (`AforoScreen`, `RutaAlternaScreen`, `LoginScreen`), diseño de componentes interactivos (tarjetas contextuales, filtros por chips, checkpoints y autocompletado reactivo). | `feature/ui-lino` |
| **Diego Shaid Ninancuro Huarayo** | `200946` | **QA Automation Engineer & Profiling Lead** | Suite de pruebas unitarias (`flutter test --coverage` >90%), auditoría de frame rate (60 FPS), profiling de memoria en renderizado de mapas y pipeline de CI en GitHub Actions. | `feature/tests-diego` |

**Docente:** Ing. Hans Harley Ccacyahuillca Bejar  
**Semestre Académico:** 2026-II  
**Ubicación:** Cusco, Perú

---
## 📋 Planificación por Capas: Historias de Usuario (User Stories)

### HU-01: Visualización y Monitoreo de Aforo en Tiempo Real
- **Como:** Turista o ciudadano transitando por el Centro Histórico de Cusco.
- **Quiero:** Visualizar en un mapa interactivo el nivel de saturación de las calles patrimoniales (Hatun Rumiyoc, Cuesta San Blas, etc.).
- **Para:** Tomar decisiones informadas y evitar zonas con aglomeraciones críticas.
- **Criterios de Aceptación:**
  - Marcadores georreferenciados con código de semáforo (Verde: Óptimo, Naranja: Moderado, Rojo: Saturado).
  - Tarjeta desplegable con porcentaje exacto de ocupación y velocidad de tránsito estimada.
  - Filtros rápidos por estado de aforo (Todos, Solo Críticos, Zonas Libres).

### HU-02: Enrutamiento y Desvío Peatonal Inteligente
- **Como:** Visitante ubicado en un punto con saturación crítica.
- **Quiero:** Recibir alternativas de desvío con fichas técnicas y trazado de rutas directas.
- **Para:** Llegar a mi destino mediante corredores patrimoniales alternos y seguros.
- **Criterios de Aceptación:**
  - Trazado de polilíneas sobre el mapa conectando origen y destino alterno.
  - Integración con servicio de enrutamiento peatonal OSRM y fallback local.
  - Despliegue de checkpoints culturales, desnivel topográfico y garantía de seguridad (POLTUR).
  - Botón **"Cómo llegar desde mi ubicación"** en cualquier lugar (atractivo o resultado de búsqueda): toma la posición GPS actual como origen, traza la ruta a pie con OSRM y muestra tiempo y distancia; si el destino está saturado, sugiere las rutas alternas.
  - Mensajes claros si no hay permiso de ubicación, si no hay conexión o si el usuario está fuera de Cusco (> 30 km).

### HU-03: Control de Sesión y Salida Segura
- **Como:** Usuario registrado o visitante invitado.
- **Quiero:** Iniciar sesión de forma segura (correo/contraseña o Google) y poder cerrarla desde la barra superior.
- **Para:** Proteger mi acceso y permitir el cambio seguro de cuenta.
- **Criterios de Aceptación:**
  - Autenticación real con **Firebase Auth** (correo/contraseña y **Google Sign-In**); credenciales inválidas muestran un mensaje claro.
  - La sesión se recuerda: al reabrir la app con sesión activa se abre directamente el mapa.
  - Botón de logout visible en el AppBar que cierra la sesión de Firebase y Google y limpia la pila de navegación hacia `LoginScreen`.
  - Cobertura de pruebas sobre el inicio de sesión, el registro y el evento de logout.

### HU-04: Gestión del Perfil de Usuario
- **Como:** Usuario autenticado.
- **Quiero:** Consultar mi perfil, editar mi nombre y poder eliminar mi cuenta.
- **Para:** Mantener mis datos actualizados y controlar mi información personal.
- **Criterios de Aceptación:**
  - En el primer ingreso se crea el perfil en la base de datos (**POST → 201 Created**).
  - La pantalla "Mi perfil" muestra nombre, correo y fecha de registro (**GET → 200 OK**).
  - Editar el nombre reemplaza el perfil (**PUT → 200 OK**).
  - "Eliminar mi cuenta" pide confirmación, borra el perfil (**DELETE → 204 No Content**) y la cuenta de Firebase.
  - Cada usuario solo puede leer o modificar su propio perfil (políticas RLS en Supabase).

### HU-05: Asistente Virtual Híbrido de Aforo y Turismo Seguro (Chatbot)
- **Como:** Turista o ciudadano en el Centro Histórico de Cusco.
- **Quiero:** Consultar en lenguaje natural el estado del aforo, rutas de desvío, lugares recomendados y números de emergencia, tanto con conexión a internet como sin ella.
- **Para:** Recibir orientación inmediata y personalizada en español o inglés sin salir del mapa.
- **Criterios de Aceptación:**
  - Botón flotante circular (`heroTag: 'btn_chatbot'`) y panel modal (`ChatbotSheet`) con avatar personalizado (`assets/images/chatbot_avatar.jpeg`) en el botón principal, la cabecera y junto a cada respuesta del asistente.
  - Integración con **Google Gemini API** (`gemini-3.5-flash-lite`) enviando el estado en vivo de los atractivos como instrucción de sistema.
  - Respaldo automático local offline-first (`ChatbotService.responder`) cuando no hay clave de API, red o la petición excede el tiempo límite (12 s), cubriendo consultas sobre zonas saturadas, zonas libres, atractivos específicos, desvíos, saludos y emergencias.
  - Chips de preguntas rápidas (`¿Qué está saturado?`, `Zonas libres`, `¿Por dónde me desvío?`, `Emergencias`) y botón **"Ver ruta alterna"** que abre `RutaAlternaScreen` cuando corresponde.
---

## 1. Definición del Problema

El Centro Histórico de Cusco enfrenta una problemática severa de **sobreturismo desregulado e hiperconcentración espacial**. Más del **80% de la carga turística peatonal** se concentra en un radio menor a cuatro manzanas (Plaza Mayor, Cuesta de San Blas y Calle Hatun Rumiyoc).

Esta saturación genera dos impactos críticos:

1. **Deterioro Acelerado del Patrimonio Lítico:** Calles angostas prehispánicas de menos de dos metros de ancho colapsan en horas punta (09:30 a 13:00 hrs). El roce y la fricción física involuntaria de miles de transeúntes deteriora irreversiblemente los muros incas milenarios (incluyendo el Palacio Inka Roca y la Piedra de los 12 Ángulos).
2. **Riesgo Urbano y Colapso Peatonal:** La velocidad media de marcha desciende por debajo de **0.2 m/s**, comprometiendo rutas de evacuación ante emergencias médicas o sismos en calles de alto confinamiento.

---

## 2. Propuesta de Valor y Alcance del MVP

El sistema trasciende la guía turística pasiva para constituirse como una **herramienta de gestión de tránsito y mitigación patrimonial (modelo tipo Waze peatonal patrimonial)**:

- **Búsqueda Híbrida Georreferenciada (Estilo Google Maps):** Buscador flotante superior que prioriza los 10 nodos patrimoniales monitoreados (con estado semafórico en vivo) e integra la API abierta **Nominatim de OpenStreetMap** delimitada al cuadrante urbano de Cusco para ubicar cualquier vía o plaza de la ciudad.
- **Monitoreo Semafórico de Aforo en Tiempo Real:** Nodos dinámicos clasificados según capacidad de carga física:
  - **Óptimo (Verde):** Aforo holgado y velocidad peatonal fluida (> 1.2 m/s).
  - **Moderado (Naranja):** Tránsito denso sin bloqueo de vía (50% a 79% de ocupación).
  - **Saturado (Rojo):** Umbral crítico superado (>= 80% de ocupación), disparando el protocolo de desvío.
- **Ruteo Peatonal Dinámico con OSRM:** Al detectar un punto saturado, el motor calcula en tiempo real trayectorias sobre el callejero real de OpenStreetMap, evitando calles confinadas y guiando al turista por vías alternas despejadas.
- **Simulación Dinámica de Aforo y Alertas de Proximidad:** `AforoSinteticoService` actualiza periódicamente los niveles de ocupación y velocidad de tránsito según la curva horaria; además, si el turista se acerca a menos de 120 m de un punto saturado, recibe un aviso con acceso directo al desvío recomendado.
- **Navegación Asistida por Checkpoints:** Seguimiento de recorrido por paradas en `RutaAlternaScreen` con barra de progreso, avance por GPS o manual y aviso de llegada al destino.
- **Asistente Virtual Híbrido (Chatbot IA + Offline-First):** `ChatbotSheet` integrado desde un botón flotante circular con avatar personalizado (`chatbot_avatar.jpeg`) en el mapa. Combina **Gemini API (`gemini-3.5-flash-lite`)** con contexto de aforo en vivo (respuestas breves en español o inglés) y un motor local sin conexión para consultas frecuentes, chips rápidos y acceso directo a rutas alternas.
- **Asistencia Turística y Emergencias (POLTUR):** Acceso rápido desde el mapa a los teléfonos oficiales de ayuda en Cusco (POLTUR, Policía 105, SAMU 106, Bomberos 116 y Serenazgo) con copia en un toque.
- **Soporte Bilingüe (ES / EN), Modo Sin Conexión y Recuperación de Clave:** Selector de idioma local Español/Inglés sin dependencias externas, aviso visual de modo offline cuando falla la red, y flujo de recuperación de contraseña vía Firebase Auth.
- **Ficha Técnica de Mitigación:** Panel de ingeniería urbana que cuantifica la **reducción de presión lítica (-38%)**, Nivel de Servicio (**LOS Nivel A**), perfil topográfico (+38 m de desnivel) y checkpoints peatonales con patrullaje de la Policía de Turismo (POLTUR).

---

## 3. Arquitectura de Software y Patrones de Diseño

El proyecto implementa una arquitectura desacoplada por capas (*Clean Architecture*):

```text
assets/
├── data/                # Datos locales de soporte
├── icon/                # Ícono de aplicación y splash screen (app_icon.png)
└── images/              # Avatar personalizado del chatbot (chatbot_avatar.jpeg)
lib/
├── core/                # Tema moderno (AppTheme), traducciones ES/EN (AppLocalizations)
│                        # y contactos oficiales de emergencia (EmergenciaCusco)
├── domain/              # Lógica de negocio pura (POO sin dependencias externas)
│   └── models/          # AtractivoTuristico, CircuitoAlternativo, UsuarioModel, NivelAforo, RutaPeatonal
├── data/                # Fuentes de datos, servicios cartográficos y repositorios
│   ├── config/          # SupabaseConfig (URL del proyecto y publishable key)
│   ├── services/        # OsrmRoutingService, NominatimService, AforoSinteticoService,
│   │                    # AuthService (Firebase Auth + Google), PerfilService (Supabase REST)
│   │                    # y ChatbotService (Gemini 3.5 Flash Lite + respaldo offline)
│   └── datasources/     # AtractivosLocalesDatasource (nodos y desvíos de respaldo offline)
└── presentation/        # Capa de presentación (Widgets reactivos Flutter)
    ├── screens/         # LoginScreen, RegistroScreen, AforoScreen (mapa + FAB chatbot),
    │                    # RutaAlternaScreen (ficha y progreso) y PerfilScreen (Mi perfil)
    └── widgets/         # EmergenciasSheet (líneas POLTUR) y ChatbotSheet (asistente IA)
supabase/
└── migrations/          # Scripts SQL de la base de datos (tabla perfiles + RLS)
```

### Patrones Aplicados y Justificados

- **Repository Pattern:** Desacopla la interfaz de usuario de las fuentes de datos (archivos locales, APIs geoespaciales o servicios de streaming).
- **Observer / Reactive Stream:** Utilizado para actualizar el estado de ocupación de los nodos sin necesidad de redibujar el mapa completo.
- **Strategy (Ruteo Resiliente / Fallback):** `OsrmRoutingService` consulta el servidor peatonal OSRM en tiempo de ejecución; si la conexión celular falla o presenta alta latencia, conmuta de forma transparente a trayectorias precalculadas con waypoints georreferenciados offline.
- **Fallback Híbrido (IA + Offline-First):** `ChatbotService` prioriza la respuesta de Gemini (`gemini-3.5-flash-lite`) con los datos en vivo de `AtractivoTuristico`; si la clave no está definida, falla la red, hay error HTTP o se supera el timeout (12 s), devuelve automáticamente la respuesta del motor local `responder`.
- **Singleton + Inyección de Dependencias:** `AuthService.instancia` es la instancia compartida por las pantallas; `AuthService`, `PerfilService`, `ChatbotService` y las pantallas reciben sus dependencias (FirebaseAuth, GoogleSignIn, `http.Client`, `apiKey`) por constructor, lo que permite sustituirlas por dobles de prueba.
- **Repository (REST):** `PerfilService` encapsula el acceso a la tabla `perfiles` de Supabase y traduce los códigos HTTP a excepciones de dominio (`PerfilException`).

---

## 4. Componentes y Servicios Tecnológicos

- **`flutter_map` (`^6.1.0`):** Motor cartográfico embebido de alto rendimiento que renderiza teselas libres de OpenStreetMap sin costo por licencias privativas.
- **OSRM (Open Source Routing Machine - Foot Profile):** Algoritmo de cálculo de rutas mínimas sobre grafos peatonales (shortest-path), respetando el trazado histórico de calles, esquinas y plazas.
- **Nominatim API (OpenStreetMap):** Geocodificación directa con `viewbox` restringido a Cusco (`-72.01, -13.48, -71.93, -13.56`), permitiendo buscar calles, locales y referencias urbanas en tiempo real.
- **Google Gemini API (`gemini-3.5-flash-lite`):** Integrada vía REST con el paquete `http` en `ChatbotService`. Envía `system_instruction` con ocupación, estado semafórico, velocidad de tránsito, desvíos y líneas de emergencia (POLTUR `(084) 249654`, Policía `105`, SAMU `106`, Bomberos `116`). Decodifica en UTF-8 (`utf8.decode(res.bodyBytes)`), filtra bloques internos `thought`, utiliza `maxOutputTokens: 1024` y registra logs `[Chatbot]` en consola ocultando la clave de API (`***`).
- **Geolocator:** Integración de telemetría GPS para posicionamiento del usuario y autoenfoque de cámara.
- **Firebase Auth + Google Sign-In:** Autenticación con correo/contraseña y con cuenta de Google; la sesión persiste en el dispositivo.
- **Supabase (PostgreSQL + API REST):** Base de datos de perfiles consumida mediante HTTP con el paquete `http`. Supabase valida el ID token de Firebase (*Third-Party Auth*), y las políticas RLS restringen cada fila a su dueño.

### 4.1 API REST de Perfiles (Supabase / PostgREST)

Endpoint base: `https://etuvfkrhkkbhuahqkvxo.supabase.co/rest/v1/perfiles`. Cada petición envía las cabeceras `apikey` (publishable key) y `Authorization: Bearer <ID token de Firebase>`.

| Operación | Verbo | Endpoint | Idempotente | Éxito | Errores manejados |
| :--- | :--- | :--- | :---: | :--- | :--- |
| Consultar perfil | `GET` | `/perfiles?id=eq.{uid}` | Sí | `200 OK` | `404` (sin filas), `401/403`, `500` |
| Crear perfil (primer ingreso) | `POST` | `/perfiles` | No | `201 Created` | `400` (datos inválidos), `409` (ya existe) |
| Editar perfil | `PUT` | `/perfiles?id=eq.{uid}` | Sí | `200 OK` | `404`, `401/403`, `500` |
| Eliminar perfil | `DELETE` | `/perfiles?id=eq.{uid}` | Sí | `204 No Content` | `404`, `401/403`, `500` |

Los fallos de red y los tiempos de espera (8 s) se reportan como error de conexión sin bloquear el ingreso a la app.

---

## 5. Diagrama de Clases del Dominio

```plantuml
@startuml
skinparam classAttributeIconSize 0
skinparam monochrome true
skinparam shadowing false
skinparam defaultFontName Arial

enum NivelAforo {
    OPTIMO
    MODERADO
    SATURADO
}

class AtractivoTuristico {
    - idAtractivo : String
    - nombre : String
    - tramo : String
    - coordenadasGps : String
    - aforoMaximo : Integer
    - aforoActual : Integer
    - velocidadTransito : Double
    + calcularPorcentajeOcupacion() : Double
    + obtenerEstadoAforo() : NivelAforo
    + sugerirRutaAlterna() : CircuitoAlternativo
}

class CircuitoAlternativo {
    - idCircuito : String
    - nombreCircuito : String
    - distanciaKm : Double
    - tiempoEstimadoMin : Integer
    - porcentajeCongestion : Integer
    - descripcionCultural : String
    - garantiaSeguridad : String
    + iniciarNavegacion() : void
}

class OsrmRoutingService {
    + {static} obtenerRutaPeatonal(origen : LatLng, destino : LatLng) : Future<List<LatLng>>
}

class ResultadoBusqueda {
    + titulo : String
    + subtitulo : String
    + coordenada : LatLng
    + atractivoLocal : AtractivoTuristico
    + esExterno : Boolean
}

class MensajeChatbot {
    + texto : String
    + esUsuario : Boolean
    + circuitoSugerido : CircuitoAlternativo
    + origenNombre : String
    + esModoOffline : Boolean
}

class ChatbotService {
    - _apiKey : String
    - _client : http.Client
    + {static} preguntasRapidas : List<String>
    + responderConIA(consulta : String, atractivos : List<AtractivoTuristico>) : Future<MensajeChatbot>
    + responder(consulta : String, atractivos : List<AtractivoTuristico>) : MensajeChatbot
}

AtractivoTuristico "1" o-- "0..1" CircuitoAlternativo : mitiga_con
AtractivoTuristico ..> NivelAforo : clasifica_en
ResultadoBusqueda o-- "0..1" AtractivoTuristico : referencia
ChatbotService ..> MensajeChatbot : retorna
ChatbotService ..> AtractivoTuristico : consulta_aforo
MensajeChatbot o-- "0..1" CircuitoAlternativo : sugiere
@enduml
```

---

## 6. Historias de Usuario (Metodología Ágil)

| ID | Título | Criterios de Aceptación |
| :--- | :--- | :--- |
| **HU-01** | Búsqueda híbrida de ubicaciones | El usuario puede buscar tanto los 10 atractivos con aforo como cualquier vía de Cusco vía OSM Nominatim. Al seleccionar un resultado, la cámara se traslada automáticamente a las coordenadas con un marcador contextual. |
| **HU-02** | Semáforo y filtrado de aforo | Visualización en tiempo real de nodos en verde, naranja o rojo. Chips superiores para filtrar: Todos, Solo Críticos y Zonas Libres. |
| **HU-03** | Desvío dinámico en mapa | Al tocar un punto saturado, el sistema lista las rutas alternas disponibles. Al seleccionar una, OSRM traza la polilínea azul por calles peatonales y autoajusta el zoom (`fitCamera`) sin abandonar la vista del mapa. |
| **HU-04** | Ficha de mitigación lítica | La vista de detalle expone el porcentaje de alivio patrimonial (-38%), Nivel de Servicio (LOS Nivel A), perfil de pendiente (+38 m) y los 4 checkpoints con monitoreo POLTUR. |
| **HU-05** | Asistente virtual híbrido (Chatbot) | Desde el botón flotante con avatar personalizado se abre `ChatbotSheet`, que consulta Gemini `gemini-3.5-flash-lite` con datos de aforo en vivo y conmuta al motor local offline-first sin conexión, ofreciendo chips rápidos y redirección directa a `RutaAlternaScreen`. |

---

## 7. Pruebas Automatizadas (>90% Cobertura)

La lógica de negocio cuenta con pruebas unitarias que validan los umbrales de aforo y el cálculo de porcentajes:

```bash
# Ejecutar suite de pruebas con reporte de cobertura
flutter test --coverage
```

### Pipeline de Integración Continua (GitHub Actions)

Configurado en `.github/workflows/ci.yml` para ejecutar automáticamente en cada Pull Request y Push:

- Verificación de formato y análisis estático (`flutter analyze`).
- Ejecución integral de pruebas unitarias (`flutter test`).
- Auditoría de cobertura de código (>90%).

---

## 8. Rendimiento y Profiling (Flutter DevTools)

- **Frecuencia de Renderizado:** Sostenida en 60 FPS en desplazamientos sobre el mapa vectorial OpenStreetMap (tiempo promedio por frame: 10.7 ms vs límite de 16.6 ms).
- **Consumo de Memoria Heap:** 54.2 MB con teselas cacheadas y trazado de polilíneas OSRM (límite de rúbrica: < 65 MB).
- **Memory Leaks:** 0 fugas detectadas al alternar entre la navegación y el mapa interactivo.

---

## 9. Instalación y Puesta en Marcha

### Prerrequisitos

- Flutter SDK >= 3.5.0
- Dart SDK >= 3.5.0
- Android SDK (API 34 recomendada) o dispositivo físico en modo desarrollador

### Pasos de Ejecución

Clonar el repositorio:

```bash
git clone [https://github.com/GamoLG/turismo_seguro_cusco.git](https://github.com/GamoLG/turismo_seguro_cusco.git)
cd turismo_seguro_cusco
```

Descargar paquetes y dependencias:

```bash
flutter pub get
```

### Configuración de Firebase (obligatoria para compilar)

El archivo `android/app/google-services.json` **no se versiona** (está en `.gitignore`). Cada integrante debe:

1. Pedir acceso al proyecto de Firebase **`turismo-seguro-cusco`** (Configuración del proyecto → Usuarios y permisos).
2. Obtener la huella SHA-1 de su equipo:
   ```bash
   cd android
   ./gradlew signingReport   # copiar el SHA1 de la variante "debug"
   ```
3. En Firebase → Configuración del proyecto → app Android `com.turismoseguro.turismo_inteligente_cusco_app` → **Agregar huella digital** y pegar el SHA-1.
4. Descargar `google-services.json` y colocarlo en `android/app/`.
5. Verificar en Authentication → Método de acceso que estén habilitados **Google** y **Correo electrónico/contraseña**.

> Sin la huella SHA-1 registrada, Google Sign-In falla con `ApiException: 10`.

### Configuración de Supabase (base de datos)

La app ya incluye la URL y la *publishable key* en `lib/data/config/supabase_config.dart` (son públicas; la seguridad la dan las políticas RLS). **Nunca** se debe subir la *secret key*. Para preparar un proyecto de Supabase:

1. En **SQL Editor**, ejecutar `supabase/migrations/001_crear_tabla_perfiles.sql` (crea la tabla `perfiles` y sus políticas RLS).
2. En **Authentication → Third-Party Auth → Add provider → Firebase**, registrar el Project ID `turismo-seguro-cusco`.
3. Para trabajar en equipo: Organization Settings → **Team** → invitar a los integrantes.

### Configuración de Gemini API y Avatar del Chatbot (opcional para el modo IA)

La clave de Gemini se inyecta en tiempo de compilación mediante `--dart-define=GEMINI_API_KEY` y no se almacena en el código fuente. Si se omite, el chatbot funciona automáticamente con su motor local offline-first.

1. Confirmar que `pubspec.yaml` declare el directorio de imágenes:
   ```yaml
   flutter:
     assets:
       - assets/icon/
       - assets/data/
       - assets/images/
   ```
   y que el avatar exista en `assets/images/chatbot_avatar.jpeg`.
2. Ejecutar con IA desde terminal:
   ```bash
   flutter run --dart-define=GEMINI_API_KEY=TU_CLAVE_API
   ```
3. Ejecutar con IA desde **Android Studio**:
  - Abrir el selector de ejecución (`main.dart`) → **Edit Configurations...**
  - En **Additional run args**, colocar en una sola línea (sin comillas ni espacios alrededor de `=`):
    ```text
    --dart-define=GEMINI_API_KEY=TU_CLAVE_API
    ```
  - Pulsar **OK**, detener la app (**Stop**) y volver a iniciarla con **Run** *(Hot Reload / Hot Restart normalmente no recargan valores de `--dart-define` ni assets nuevos)*.
4. Compilar APK con soporte IA:
   ```bash
   flutter build apk --dart-define=GEMINI_API_KEY=TU_CLAVE_API
   ```

**Seguridad de la clave de API:**
- Evitar subir la clave al repositorio o pegarla en logs, capturas o commits. Si queda expuesta, eliminarla y generar una nueva en **Google AI Studio**.
- Antes de hacer commit se puede revisar el *stage* con:
  ```bash
  git diff --cached | grep -i "AQ\."
  ```

**Solución de problemas frecuentes del chatbot:**
- `Improperly formatted define flag`: falta `GEMINI_API_KEY=` delante de la clave o hay espacios/comillas extra en **Additional run args**.
- `[Chatbot] GEMINI_API_KEY está vacía`: verificar el argumento `--dart-define` y reiniciar con **Stop + Run**.
- `Error HTTP 404` con modelos anteriores: confirmar que `_modelo` en `lib/data/services/chatbot_service.dart` sea `gemini-3.5-flash-lite`.
- No se muestra el avatar: revisar que la ruta sea `assets/images/chatbot_avatar.jpeg`, ejecutar `flutter pub get` y reiniciar con **Stop + Run**.

Ejecutar la suite de pruebas:

```bash
flutter test
```

Lanzar la aplicación en dispositivo o emulador (modo offline-first para el chatbot si no se pasa la clave):

```bash
flutter run
```

---

## 10. Licencia y Uso Académico

Desarrollado exclusivamente con fines académicos y de investigación para la Universidad Nacional de San Antonio Abad del Cusco (UNSAAC). Prohibida su comercialización sin autorización expresa del equipo y la cátedra del curso.

**Universidad Nacional de San Antonio Abad del Cusco**  
Facultad de Ingeniería Eléctrica, Electrónica, Informática y Mecánica  
Escuela Profesional de Ingeniería Informática y de Sistemas  
Cusco — Perú — 2026

## Verificación de Calidad y Cobertura (Testing & QA)

El proyecto cuenta con una batería de pruebas automatizadas que cubren la arquitectura de software: capa de dominio, servicios de enrutamiento y componentes de interfaz reactiva.

### Métricas de Calidad
- **Batería de Pruebas:** 140/140 pruebas unitarias y de widgets ejecutadas exitosamente (100% pass rate).
- **Cobertura de Código (Line Coverage):** **90.96%** (Superando el umbral mínimo exigido del 90.00%).
- **Dobles de Prueba:** Firebase y Google se simulan con `firebase_auth_mocks`, `google_sign_in_mocks` y `mock_exceptions`; la API de Supabase con `MockClient` (paquete `http`) y un servidor falso en memoria (`test/helpers/supabase_falso.dart`).
- **Análisis Estático:** `flutter analyze --no-fatal-infos` sin errores bloqueantes.
- **Integración Continua (CI/CD):** Pipeline de GitHub Actions validado en verde (`qa_validation`).
- **Extensibilidad de pruebas para el Chatbot:** `ChatbotService` admite inyección opcional de `http.Client` y `apiKey` para incorporar pruebas unitarias con respuestas simuladas (HTTP 200, filtrado de bloques `thought`, errores/timeouts y respaldo local offline). *(Las cifras 140/140 y 90.96% corresponden a la última corrida registrada antes de incorporar el módulo del chatbot).*

### Reproducción de Pruebas y Auditoría Local

1. Ejecutar la suite de pruebas y generar el reporte LCOV:
```
flutter test --coverage
```

2. Auditar el porcentaje total en PowerShell:
```
$lines = Get-Content coverage/lcov.info; $lf = 0; $lh = 0
foreach ($l in$lines) {
    if ($l -match "^LF:(\d+)") { $lf += [int]$matches[1] }
    if ($l -match "^LH:(\d+)") { $lh += [int]$matches[1] }
}
Write-Host "Cobertura Total Obtenida: $([math]::Round(($lh / $lf) * 100, 2))%"
```
