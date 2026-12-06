import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:turismo_inteligente_cusco_app/data/services/perfil_service.dart';

/// Simula en memoria la tabla `perfiles` de Supabase (PostgREST) con los
/// códigos de estado reales: GET 200, POST 201/409, PUT 200, DELETE 204.
class SupabaseFalso {
  final Map<String, Map<String, dynamic>> filas = {};
  final List<String> metodos = [];

  /// Si se define, todas las peticiones responden con este código de error.
  int? forzarError;

  /// Si se define, solo las peticiones con este verbo responden [forzarError].
  String? soloEnMetodo;

  PerfilService crearServicio() => PerfilService(cliente: MockClient(_responder));

  void agregarFila({
    required String id,
    required String nombre,
    required String email,
    String fechaRegistro = '2026-11-04T15:26:00+00:00',
  }) {
    filas[id] = {
      'id': id,
      'nombre_completo': nombre,
      'email': email,
      'fecha_registro': fechaRegistro,
    };
  }

  Future<http.Response> _responder(http.Request req) async {
    metodos.add(req.method);
    final error = forzarError;
    if (error != null && (soloEnMetodo == null || soloEnMetodo == req.method)) {
      return _json({'message': 'error simulado'}, error);
    }

    final id = req.url.queryParameters['id']?.replaceFirst('eq.', '');
    switch (req.method) {
      case 'GET':
        final fila = filas[id];
        return _json(fila == null ? [] : [fila], 200);
      case 'POST':
        final fila = jsonDecode(req.body) as Map<String, dynamic>;
        if (filas.containsKey(fila['id'])) return _json({'code': '23505'}, 409);
        filas[fila['id'] as String] = fila;
        return _json([fila], 201);
      case 'PUT':
        final fila = jsonDecode(req.body) as Map<String, dynamic>;
        filas[id!] = fila;
        return _json([fila], 200);
      case 'DELETE':
        filas.remove(id);
        return http.Response('', 204);
    }
    return _json({}, 405);
  }

  static http.Response _json(Object cuerpo, int codigo) => http.Response.bytes(
        utf8.encode(jsonEncode(cuerpo)),
        codigo,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
}
