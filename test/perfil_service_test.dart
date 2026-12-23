import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:turismo_inteligente_cusco_app/data/config/supabase_config.dart';
import 'package:turismo_inteligente_cusco_app/data/services/perfil_service.dart';
import 'package:turismo_inteligente_cusco_app/domain/models/usuario_model.dart';

const _token = 'token-firebase-de-prueba';
const _uid = 'uid-123';

final _usuario = UsuarioModel(
  id: _uid,
  nombreCompleto: 'Turista de Prueba',
  email: 'turista@ejemplo.com',
  fechaRegistro: DateTime.utc(2026, 11, 4, 15, 26),
);

Map<String, dynamic> _fila({String nombre = 'Turista de Prueba'}) => {
      'id': _uid,
      'nombre_completo': nombre,
      'email': 'turista@ejemplo.com',
      'fecha_registro': '2026-11-04T15:26:00+00:00',
    };

http.Response _json(Object cuerpo, int codigo) => http.Response(
      jsonEncode(cuerpo),
      codigo,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  group('PerfilService - GET (obtenerPerfil)', () {
    test('200 con una fila devuelve el perfil y envía cabeceras de autorización', () async {
      late http.Request peticion;
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          peticion = req;
          return _json([_fila()], 200);
        }),
      );

      final perfil = await servicio.obtenerPerfil(_uid, tokenFirebase: _token);

      expect(perfil.id, _uid);
      expect(perfil.nombreCompleto, 'Turista de Prueba');
      expect(perfil.fechaRegistro, DateTime.utc(2026, 11, 4, 15, 26));
      expect(peticion.method, 'GET');
      expect(peticion.url.toString(), '${SupabaseConfig.urlApiRest}/perfiles?id=eq.$_uid');
      expect(peticion.headers['apikey'], SupabaseConfig.publishableKey);
      expect(peticion.headers['Authorization'], 'Bearer $_token');
    });

    test('200 sin filas se traduce a 404 (perfil no encontrado)', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json([], 200)));

      expect(
        () => servicio.obtenerPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.esNoEncontrado, 'esNoEncontrado', isTrue)),
      );
    });

    test('401 indica sesión no autorizada', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json({'message': 'JWT'}, 401)));

      expect(
        () => servicio.obtenerPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>()
            .having((e) => e.codigoHttp, 'codigoHttp', 401)
            .having((e) => e.mensaje, 'mensaje', contains('no autorizada'))),
      );
    });

    test('500 indica error interno del servidor', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json({}, 500)));

      expect(
        () => servicio.obtenerPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.codigoHttp, 'codigoHttp', 500)),
      );
    });

    test('código no contemplado produce mensaje de respuesta inesperada', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json({}, 418)));

      expect(
        () => servicio.obtenerPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.mensaje, 'mensaje', contains('418'))),
      );
    });

    test('fallo de red se reporta sin código HTTP', () async {
      final servicio = PerfilService(
        cliente: MockClient((_) async => throw http.ClientException('sin red')),
      );

      expect(
        () => servicio.obtenerPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>()
            .having((e) => e.codigoHttp, 'codigoHttp', isNull)
            .having((e) => e.toString(), 'toString', contains('conexión'))),
      );
    });

    test('tiempo límite excedido se reporta como error de conexión', () async {
      final servicio = PerfilService(
        cliente: MockClient((_) => Completer<http.Response>().future),
        tiempoLimite: const Duration(milliseconds: 10),
      );

      expect(
        () => servicio.obtenerPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.codigoHttp, 'codigoHttp', isNull)),
      );
    });
  });

  group('PerfilService - POST (crearPerfil)', () {
    test('201 Created devuelve el perfil y envía el cuerpo en snake_case', () async {
      late http.Request peticion;
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          peticion = req;
          return _json([_fila()], 201);
        }),
      );

      final perfil = await servicio.crearPerfil(_usuario, tokenFirebase: _token);

      expect(perfil.email, 'turista@ejemplo.com');
      expect(peticion.method, 'POST');
      expect(peticion.url.toString(), '${SupabaseConfig.urlApiRest}/perfiles');
      expect(peticion.headers['Prefer'], 'return=representation');
      expect(jsonDecode(peticion.body), {
        'id': _uid,
        'nombre_completo': 'Turista de Prueba',
        'email': 'turista@ejemplo.com',
        'fecha_registro': '2026-11-04T15:26:00.000Z',
      });
    });

    test('409 Conflict indica que el perfil ya existe', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json({'code': '23505'}, 409)));

      expect(
        () => servicio.crearPerfil(_usuario, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.esConflicto, 'esConflicto', isTrue)),
      );
    });

    test('400 Bad Request indica datos inválidos', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json({'code': '23514'}, 400)));

      expect(
        () => servicio.crearPerfil(_usuario, tokenFirebase: _token),
        throwsA(isA<PerfilException>()
            .having((e) => e.codigoHttp, 'codigoHttp', 400)
            .having((e) => e.mensaje, 'mensaje', contains('inválidos'))),
      );
    });
  });

  group('PerfilService - PUT (actualizarPerfil)', () {
    test('200 reemplaza el perfil conservando la fecha de registro original', () async {
      final peticiones = <http.Request>[];
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          peticiones.add(req);
          return req.method == 'GET'
              ? _json([_fila()], 200)
              : _json([_fila(nombre: 'Nombre Editado')], 200);
        }),
      );
      final editado = UsuarioModel(
        id: _uid,
        nombreCompleto: 'Nombre Editado',
        email: 'turista@ejemplo.com',
        fechaRegistro: DateTime.utc(2030, 1, 1),
      );

      final perfil = await servicio.actualizarPerfil(editado, tokenFirebase: _token);

      expect(perfil.nombreCompleto, 'Nombre Editado');
      expect(peticiones.map((r) => r.method), ['GET', 'PUT']);
      final cuerpoPut = jsonDecode(peticiones.last.body) as Map<String, dynamic>;
      expect(cuerpoPut['fecha_registro'], '2026-11-04T15:26:00.000Z');
      expect(peticiones.last.url.query, 'id=eq.$_uid');
    });

    test('404 si el perfil a actualizar no existe (no se envía PUT)', () async {
      final metodos = <String>[];
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          metodos.add(req.method);
          return _json([], 200);
        }),
      );

      await expectLater(
        servicio.actualizarPerfil(_usuario, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.codigoHttp, 'codigoHttp', 404)),
      );
      expect(metodos, ['GET']);
    });
  });

  group('PerfilService - DELETE (eliminarPerfil)', () {
    test('204 No Content elimina el perfil existente', () async {
      final metodos = <String>[];
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          metodos.add(req.method);
          return req.method == 'GET' ? _json([_fila()], 200) : http.Response('', 204);
        }),
      );

      await servicio.eliminarPerfil(_uid, tokenFirebase: _token);

      expect(metodos, ['GET', 'DELETE']);
    });

    test('404 si el perfil a eliminar no existe (no se envía DELETE)', () async {
      final metodos = <String>[];
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          metodos.add(req.method);
          return _json([], 200);
        }),
      );

      await expectLater(
        servicio.eliminarPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.esNoEncontrado, 'esNoEncontrado', isTrue)),
      );
      expect(metodos, ['GET']);
    });

    test('403 Forbidden al eliminar se reporta como no autorizado', () async {
      final servicio = PerfilService(
        cliente: MockClient((req) async =>
            req.method == 'GET' ? _json([_fila()], 200) : _json({}, 403)),
      );

      expect(
        () => servicio.eliminarPerfil(_uid, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.codigoHttp, 'codigoHttp', 403)),
      );
    });
  });

  group('PerfilService - sincronizarPerfil', () {
    test('si el perfil existe lo devuelve sin crear otro', () async {
      final metodos = <String>[];
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          metodos.add(req.method);
          return _json([_fila()], 200);
        }),
      );

      await servicio.sincronizarPerfil(_usuario, tokenFirebase: _token);

      expect(metodos, ['GET']);
    });

    test('en el primer ingreso (404) crea el perfil con POST', () async {
      final metodos = <String>[];
      final servicio = PerfilService(
        cliente: MockClient((req) async {
          metodos.add(req.method);
          return req.method == 'GET' ? _json([], 200) : _json([_fila()], 201);
        }),
      );

      final perfil = await servicio.sincronizarPerfil(_usuario, tokenFirebase: _token);

      expect(perfil.id, _uid);
      expect(metodos, ['GET', 'POST']);
    });

    test('sincronizarSinFallar devuelve el perfil cuando todo funciona', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json([_fila()], 200)));

      final perfil = await servicio.sincronizarSinFallar(_usuario, obtenerToken: () async => _token);

      expect(perfil?.id, _uid);
    });

    test('sincronizarSinFallar devuelve null sin token y no hace peticiones', () async {
      var peticiones = 0;
      final servicio = PerfilService(cliente: MockClient((_) async {
        peticiones++;
        return _json([], 200);
      }));

      final perfil = await servicio.sincronizarSinFallar(_usuario, obtenerToken: () async => null);

      expect(perfil, isNull);
      expect(peticiones, 0);
    });

    test('sincronizarSinFallar devuelve null ante errores del servidor o del token', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json({}, 500)));

      expect(await servicio.sincronizarSinFallar(_usuario, obtenerToken: () async => _token), isNull);
      expect(
        await servicio.sincronizarSinFallar(_usuario, obtenerToken: () async => throw StateError('token')),
        isNull,
      );
    });

    test('propaga errores distintos de 404', () async {
      final servicio = PerfilService(cliente: MockClient((_) async => _json({}, 500)));

      expect(
        () => servicio.sincronizarPerfil(_usuario, tokenFirebase: _token),
        throwsA(isA<PerfilException>().having((e) => e.codigoHttp, 'codigoHttp', 500)),
      );
    });
  });
}
