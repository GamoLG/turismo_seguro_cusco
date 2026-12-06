# Integraciones externas y dependencias del proyecto

> Resumen rápido de qué servicios de terceros usa **Turismo Seguro Cusco**, qué datos se migraron y qué **no** tenemos integrado. Sin entrar en código ni en el funcionamiento interno.

## Qué es la app

MVP en Flutter (Android) para monitorear el aforo peatonal del Centro Histórico de Cusco y sugerir desvíos peatonales alternativos cuando un punto se satura.

## APIs y servicios externos

| Servicio | Para qué se usa | Endpoint / origen | ¿Requiere cuenta o API key? |
| :--- | :--- | :--- | :--- |
| **OpenStreetMap – teselas** | Mapa base (calles, plazas) | `tile.openstreetmap.org` | No |
| **Nominatim (OSM)** | Buscar calles, plazas y locales | `nominatim.openstreetmap.org/search` | No |
| **OSRM Foot** | Calcular la ruta peatonal del desvío | `routing.openstreetmap.de` | No |
| **Geolocator / GPS** | Ubicación del usuario en el mapa | GPS del dispositivo | No (solo permiso del usuario) |
| **Firebase Auth** | Inicio de sesión con correo/contraseña y registro | Proyecto Firebase `turismo-seguro-cusco` | Sí: `google-services.json` + huella SHA-1 |
| **Google Sign-In** | Inicio de sesión con cuenta de Google | Google Play Services | Sí: mismo proyecto de Firebase |
| **Supabase (API REST)** | Base de datos de perfiles de usuario | `etuvfkrhkkbhuahqkvxo.supabase.co/rest/v1/perfiles` | Sí: *publishable key* (pública) + ID token de Firebase |

Notas:

- La búsqueda con **Nominatim** está limitada al cuadrante de Cusco (`viewbox`) y envía un `User-Agent` identificando la app.
- **OSRM** se consulta en vivo; si falla o demora, la app usa una ruta precalculada (fallback).
- Los servicios de OpenStreetMap son **públicos/gratuitos**: no tienen SLA ni garantía de disponibilidad.
- Firebase y Supabase se usan en sus **planes gratuitos** (Spark y Free).

## Backend, autenticación y almacenamiento

- **No hay backend propio**: se usan servicios gestionados (Firebase Auth para la identidad y Supabase para la base de datos).
- **Autenticación:** Firebase Auth con correo/contraseña y Google Sign-In. Las contraseñas las gestiona Firebase; la app nunca las guarda. La sesión se recuerda en el dispositivo.
- **Base de datos:** tabla `perfiles` en Supabase (PostgreSQL) con `id` (UID de Firebase), `nombre_completo`, `email` y `fecha_registro`.
  - La app la consume por **HTTP REST**: `GET` (200/404), `POST` (201/400/409), `PUT` (200/404) y `DELETE` (204/404).
  - Supabase valida el ID token de Firebase (**Third-Party Auth**) y las **políticas RLS** permiten a cada usuario acceder solo a su propia fila. Sin sesión, la API responde `401`.
  - El script de creación está en `supabase/migrations/001_crear_tabla_perfiles.sql`.
- **Datos personales almacenados:** nombre y correo del usuario autenticado. El usuario puede borrarlos desde "Mi perfil" → "Eliminar mi cuenta".
- El **aforo es simulado/hardcodeado** en la app; no hay sensores reales conectados.

## Migración de datos

- Existe `assets/data/atractivos_migrados.json` con **10 nodos patrimoniales** (id, nombre, latitud/longitud, capacidad, aforo actual, nivel y circuito alternativo).
- Existe `AforoSinteticoService`, que sabe leer ese JSON y emitir telemetría sintética cada cierto tiempo.
- **Estado actual:** ese flujo **no está conectado a las pantallas**; la app usa datos definidos directamente en el código.
- Ojo: el JSON usa claves (`id`, `latitud`, `capacidad_maxima`, ...) distintas a las que espera el cargador (`idAtractivo`, `coordenadasGps`, `aforoMaximo`, ...), así que hoy no cargaría sin adaptarlo.

## Integraciones, MCP y conectores

- No hay MCP, webhooks ni conectores con sistemas de la Municipalidad, POLTUR u otros.
- **Claves y archivos de configuración:**
  - `android/app/google-services.json`: **no se versiona** (`.gitignore`); cada integrante lo descarga de Firebase.
  - URL y *publishable key* de Supabase: en `lib/data/config/supabase_config.dart`. Son públicas por diseño.
  - La *secret key* de Supabase y la contraseña de la base de datos **nunca** se suben al repositorio.

## Permisos del dispositivo

- `INTERNET` (mapas, búsqueda, rutas, autenticación y base de datos).
- `ACCESS_NETWORK_STATE` (estado de la conexión, requerido por Firebase).
- `ACCESS_FINE_LOCATION` y `ACCESS_COARSE_LOCATION` (ubicación del usuario).

## Limitaciones a tener en cuenta

- Dependemos de servicios públicos de OSM: pueden tener **rate limits** o caerse.
- Si Supabase no responde, el usuario igualmente puede entrar a la app; se le avisa que su perfil no se sincronizó.
- Para eliminar la cuenta, Firebase puede exigir un inicio de sesión reciente; en ese caso se borran los datos y se pide volver a iniciar sesión.
- Sin datos en tiempo real de sensores: el aforo es simulado.

## Créditos y licencias

- Datos y teselas: © colaboradores de **OpenStreetMap** (licencia ODbL).
- **Nominatim** y **OSRM**: servicios comunitarios de OSM; hay que respetar sus políticas de uso.
- **Firebase** (Google) y **Supabase**: servicios gestionados sujetos a sus términos de uso.
