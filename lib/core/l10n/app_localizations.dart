import 'package:flutter/material.dart';

/// Controlador global de idioma (Español / Inglés) sin dependencias externas.
class IdiomaController {
  IdiomaController._();

  static final ValueNotifier<Locale> localeActual =
      ValueNotifier<Locale>(const Locale('es'));

  static bool get esIngles => localeActual.value.languageCode == 'en';

  static void alternarIdioma() {
    localeActual.value =
        esIngles ? const Locale('es') : const Locale('en');
  }

  static void establecerIdioma(String codigo) {
    localeActual.value = Locale(codigo == 'en' ? 'en' : 'es');
  }
}

/// Traducciones locales (ES / EN) para la aplicación.
class AppLocalizations {
  final Locale locale;

  const AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(IdiomaController.localeActual.value);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('es'),
    Locale('en'),
  ];

  bool get _en => locale.languageCode == 'en';

  // --- General / AppBar ---
  String get tituloApp => 'Turismo Seguro Cusco';
  String get mapaEnVivoTitulo =>
      _en ? 'Live Pedestrian Map - Cusco' : 'Mapa Peatonal en Vivo - Cusco';
  String get miPerfil => _en ? 'My profile' : 'Mi perfil';
  String get cerrarSesion => _en ? 'Sign out' : 'Cerrar sesión';
  String get cambiarIdioma => _en ? 'Switch to Spanish' : 'Switch to English';
  String get codigoIdiomaCorto => _en ? 'EN' : 'ES';

  // --- Buscador y Filtros ---
  String get buscarHint => _en
      ? 'Search street, square or landmark in Cusco...'
      : 'Buscar calle, plaza o atractivo en Cusco...';
  String get filtroTodos => _en ? 'All' : 'Todos';
  String get filtroCriticos => _en ? 'Critical Only' : 'Solo Críticos';
  String get filtroLibres => _en ? 'Free Zones' : 'Zonas Libres';
  String get sinResultados => _en ? 'No results found' : 'Sin resultados';

  // --- Estado Offline y Telemetría ---
  String get modoOfflineBanner => _en
      ? 'Offline mode: showing local data and cached routes'
      : 'Modo sin conexión: mostrando datos locales y rutas de respaldo';
  String get telemetriaActiva =>
      _en ? 'Live capacity simulation active' : 'Simulación de aforo en vivo activa';

  // --- Emergencias POLTUR ---
  String get emergenciasTitulo =>
      _en ? 'Tourist Assistance & Emergencies' : 'Asistencia y Emergencias Turísticas';
  String get emergenciasSubtitulo => _en
      ? 'Official help lines in Cusco Historic Center'
      : 'Líneas oficiales de ayuda en el Centro Histórico del Cusco';
  String get emergenciasTooltip =>
      _en ? 'Tourist emergencies (POLTUR)' : 'Emergencias turísticas (POLTUR)';

  // --- Alertas de proximidad ---
  String alertaProximidad(String nombre, int porcentaje) => _en
      ? 'Heads up! You are near $nombre ($porcentaje% capacity). Tap to view detour.'
      : '¡Atención! Estás cerca de $nombre ($porcentaje% de aforo). Toca para ver desvío.';
  String get verDesvio => _en ? 'View detour' : 'Ver desvío';

  // --- Cómo llegar ---
  String get comoLlegar =>
      _en ? 'Directions from my location' : 'Cómo llegar desde mi ubicación';
  String get calculandoRuta =>
      _en ? 'Calculating walking route...' : 'Calculando ruta a pie...';
  String get quitarRuta => _en ? 'Clear route' : 'Quitar ruta';

  // --- Login y recuperación de contraseña ---
  String get olvideContrasena =>
      _en ? 'Forgot your password?' : '¿Olvidaste tu contraseña?';
  String get recuperarContrasenaTitulo =>
      _en ? 'Reset password' : 'Recuperar contraseña';
  String get recuperarContrasenaDesc => _en
      ? 'Enter your email and we will send you a link to reset your password.'
      : 'Ingresa tu correo y te enviaremos un enlace para restablecer tu contraseña.';
  String get enviarEnlace => _en ? 'Send link' : 'Enviar enlace';
  String get cancelar => _en ? 'Cancel' : 'Cancelar';
  String get enlaceEnviado => _en
      ? 'If the email is registered, you will receive a reset link.'
      : 'Si el correo está registrado, recibirás un enlace de recuperación.';

  // --- Ruta Alterna / Navegación ---
  String get desvioRecomendado =>
      _en ? 'Recommended Detour' : 'Desvío Recomendado';
  String get distancia => _en ? 'Distance' : 'Distancia';
  String get tiempo => _en ? 'Time' : 'Tiempo';
  String get afluencia => _en ? 'Crowd' : 'Afluencia';
  String get iniciarNavegacion =>
      _en ? 'Start Assisted Navigation' : 'Iniciar Navegación Asistida';
  String get detenerNavegacion =>
      _en ? 'Stop Navigation' : 'Detener Navegación';
  String get progresoCheckpoints =>
      _en ? 'Route Progress' : 'Progreso del Recorrido';
  String get destinoAlcanzado => _en
      ? 'You reached the detour destination!'
      : '¡Has llegado al destino del desvío!';
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'es' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
