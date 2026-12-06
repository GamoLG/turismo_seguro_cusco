/// Configuración pública del proyecto Supabase de Turismo Seguro Cusco.
///
/// La publishable key es pública por diseño: la seguridad de los datos la
/// garantizan las políticas RLS de cada tabla (ver supabase/migrations/).
/// Nunca colocar aquí la secret key (service_role).
class SupabaseConfig {
  SupabaseConfig._();

  static const String urlProyecto = 'https://etuvfkrhkkbhuahqkvxo.supabase.co';
  static const String publishableKey = 'sb_publishable_sowPm1_qQPl_WCXiwLZUbg_KH6NY295';

  /// Endpoint base de la API REST (PostgREST).
  static const String urlApiRest = '$urlProyecto/rest/v1';
}
