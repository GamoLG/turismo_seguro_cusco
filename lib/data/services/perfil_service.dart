import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../domain/models/usuario_model.dart';
import '../config/supabase_config.dart';

/// Error al operar sobre perfiles, con el código de estado HTTP que lo originó.
class PerfilException implements Exception {
  final String mensaje;
  final int? codigoHttp;

  PerfilException(this.mensaje, {this.codigoHttp});

  bool get esNoEncontrado => codigoHttp == 404;
  bool get esConflicto => codigoHttp == 409;

  @override
  String toString() => mensaje;
}

/// Repositorio REST de perfiles de usuario sobre Supabase (PostgREST).
///
/// Cada operación usa el verbo HTTP según su semántica:
/// - GET    (seguro e idempotente)  → leer perfil              → 200 / 404
/// - POST   (no idempotente)        → crear perfil             → 201 / 400 / 409
/// - PUT    (idempotente, reemplazo)→ actualizar perfil entero → 200 / 404
/// - DELETE (idempotente)           → eliminar perfil          → 204 / 404
///
/// Toda petición envía el ID token de Firebase del usuario; las políticas RLS
/// de Supabase solo permiten operar sobre la fila cuyo id es su UID.
class PerfilService {
  final http.Client _cliente;
  final String _urlTabla;
  final Duration _tiempoLimite;

  PerfilService({
    http.Client? cliente,
    String urlApiRest = SupabaseConfig.urlApiRest,
    Duration tiempoLimite = const Duration(seconds: 8),
  })  : _cliente = cliente ?? http.Client(),
        _urlTabla = '$urlApiRest/perfiles',
        _tiempoLimite = tiempoLimite; // ignore: prefer_initializing_formals

  /// GET /perfiles?id=eq.{id} → 200 con el perfil. Lanza 404 si no existe.
  Future<UsuarioModel> obtenerPerfil(String id, {required String tokenFirebase}) async {
    final respuesta = await _enviar(
      () => _cliente.get(_uriPorId(id), headers: _cabeceras(tokenFirebase)),
    );
    _validarEstado(respuesta, esperado: 200);
    return _unicoPerfil(respuesta, id);
  }

  /// POST /perfiles → 201 Created con el perfil creado.
  /// Lanza 409 si ya existe un perfil con ese id y 400 si los datos son inválidos.
  Future<UsuarioModel> crearPerfil(UsuarioModel usuario, {required String tokenFirebase}) async {
    final respuesta = await _enviar(
      () => _cliente.post(
        Uri.parse(_urlTabla),
        headers: _cabeceras(tokenFirebase, devolverRepresentacion: true),
        body: jsonEncode(_aFila(usuario)),
      ),
    );
    _validarEstado(respuesta, esperado: 201);
    return _unicoPerfil(respuesta, usuario.id);
  }

  /// PUT /perfiles?id=eq.{id} → 200 con el perfil reemplazado por completo.
  /// Lanza 404 si el perfil no existe.
  Future<UsuarioModel> actualizarPerfil(UsuarioModel usuario, {required String tokenFirebase}) async {
    final existente = await obtenerPerfil(usuario.id, tokenFirebase: tokenFirebase);
    final respuesta = await _enviar(
      () => _cliente.put(
        _uriPorId(usuario.id),
        headers: _cabeceras(tokenFirebase, devolverRepresentacion: true),
        // La fecha de registro no se modifica al actualizar.
        body: jsonEncode(_aFila(usuario, fechaRegistro: existente.fechaRegistro)),
      ),
    );
    _validarEstado(respuesta, esperado: 200);
    return _unicoPerfil(respuesta, usuario.id);
  }

  /// DELETE /perfiles?id=eq.{id} → 204 No Content. Lanza 404 si no existía.
  Future<void> eliminarPerfil(String id, {required String tokenFirebase}) async {
    await obtenerPerfil(id, tokenFirebase: tokenFirebase); // 404 si no existe
    final respuesta = await _enviar(
      () => _cliente.delete(_uriPorId(id), headers: _cabeceras(tokenFirebase)),
    );
    _validarEstado(respuesta, esperado: 204);
  }

  /// Obtiene el perfil del usuario y, si es su primer ingreso (404), lo crea.
  Future<UsuarioModel> sincronizarPerfil(UsuarioModel usuario, {required String tokenFirebase}) async {
    try {
      return await obtenerPerfil(usuario.id, tokenFirebase: tokenFirebase);
    } on PerfilException catch (e) {
      if (!e.esNoEncontrado) rethrow;
      return crearPerfil(usuario, tokenFirebase: tokenFirebase);
    }
  }

  /// Como [sincronizarPerfil], pero obtiene el token con [obtenerToken] y nunca
  /// lanza: devuelve el perfil sincronizado, o null si no se pudo (sin sesión,
  /// sin red o error del servidor). Pensado para no bloquear el ingreso a la app.
  Future<UsuarioModel?> sincronizarSinFallar(
    UsuarioModel usuario, {
    required Future<String?> Function() obtenerToken,
  }) async {
    try {
      final token = await obtenerToken();
      if (token == null) return null;
      return await sincronizarPerfil(usuario, tokenFirebase: token);
    } catch (e) {
      debugPrint('Sincronización de perfil fallida: $e');
      return null;
    }
  }

  // --------------------------------------------------------------------------

  Uri _uriPorId(String id) => Uri.parse('$_urlTabla?id=eq.${Uri.encodeQueryComponent(id)}');

  Map<String, String> _cabeceras(String tokenFirebase, {bool devolverRepresentacion = false}) {
    return {
      'apikey': SupabaseConfig.publishableKey,
      'Authorization': 'Bearer $tokenFirebase',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (devolverRepresentacion) 'Prefer': 'return=representation',
    };
  }

  Future<http.Response> _enviar(Future<http.Response> Function() peticion) async {
    try {
      return await peticion().timeout(_tiempoLimite);
    } on PerfilException {
      rethrow;
    } catch (_) {
      throw PerfilException('No se pudo conectar con el servidor. Verifica tu conexión.');
    }
  }

  void _validarEstado(http.Response respuesta, {required int esperado}) {
    final codigo = respuesta.statusCode;
    if (codigo == esperado) return;
    final mensaje = switch (codigo) {
      400 => 'Datos de perfil inválidos.',
      401 || 403 => 'Sesión no autorizada. Vuelve a iniciar sesión.',
      404 => 'El perfil no existe.',
      409 => 'El perfil ya existe.',
      >= 500 => 'Error interno del servidor. Inténtalo más tarde.',
      _ => 'Respuesta inesperada del servidor ($codigo).',
    };
    throw PerfilException(mensaje, codigoHttp: codigo);
  }

  UsuarioModel _unicoPerfil(http.Response respuesta, String id) {
    final filas = jsonDecode(respuesta.body) as List;
    if (filas.isEmpty) {
      throw PerfilException('El perfil no existe.', codigoHttp: 404);
    }
    return _desdeFila(filas.first as Map<String, dynamic>);
  }

  Map<String, dynamic> _aFila(UsuarioModel usuario, {DateTime? fechaRegistro}) => {
        'id': usuario.id,
        'nombre_completo': usuario.nombreCompleto,
        'email': usuario.email,
        'fecha_registro': (fechaRegistro ?? usuario.fechaRegistro).toUtc().toIso8601String(),
      };

  UsuarioModel _desdeFila(Map<String, dynamic> fila) => UsuarioModel(
        id: fila['id'] as String,
        nombreCompleto: fila['nombre_completo'] as String,
        email: fila['email'] as String,
        fechaRegistro: DateTime.parse(fila['fecha_registro'] as String),
      );
}
