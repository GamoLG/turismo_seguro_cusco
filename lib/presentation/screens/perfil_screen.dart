import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/perfil_service.dart';
import '../../domain/models/usuario_model.dart';
import 'login_screen.dart';

/// Pantalla "Mi perfil": consulta (GET), crea si falta (POST), edita (PUT) y
/// elimina (DELETE) el perfil del usuario en Supabase.
class PerfilScreen extends StatefulWidget {
  /// Servicio de perfiles inyectable (útil en pruebas). Por defecto usa Supabase.
  final PerfilService? perfilService;

  const PerfilScreen({super.key, this.perfilService});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  late final PerfilService _perfilService = widget.perfilService ?? PerfilService();

  UsuarioModel? _perfil;
  String? _mensajeError;
  bool _cargando = true;
  bool _procesando = false;

  @override
  void initState() {
    super.initState();
    _cargarPerfil();
  }

  /// Devuelve el token de la sesión o lanza si no hay sesión activa.
  Future<String> _tokenActual() async {
    final token = await AuthService.instancia.obtenerTokenId();
    if (token == null) {
      throw PerfilException('No hay una sesión activa. Vuelve a iniciar sesión.', codigoHttp: 401);
    }
    return token;
  }

  /// GET del perfil; si es el primer ingreso (404) se crea con POST.
  Future<void> _cargarPerfil() async {
    setState(() {
      _cargando = true;
      _mensajeError = null;
    });
    try {
      final usuarioFirebase = AuthService.instancia.usuarioFirebaseActual;
      if (usuarioFirebase == null) {
        throw PerfilException('No hay una sesión activa. Vuelve a iniciar sesión.', codigoHttp: 401);
      }
      final perfil = await _perfilService.sincronizarPerfil(
        UsuarioModel(
          id: usuarioFirebase.uid,
          nombreCompleto: usuarioFirebase.displayName ?? 'Turista',
          email: usuarioFirebase.email ?? '',
          fechaRegistro: usuarioFirebase.metadata.creationTime ?? DateTime.now(),
        ),
        tokenFirebase: await _tokenActual(),
      );
      if (!mounted) return;
      setState(() => _perfil = perfil);
    } on PerfilException catch (e) {
      if (!mounted) return;
      setState(() => _mensajeError = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// PUT: reemplaza el perfil con el nuevo nombre.
  Future<void> _editarNombre() async {
    final perfil = _perfil;
    if (perfil == null) return;

    final nuevoNombre = await showDialog<String>(
      context: context,
      builder: (context) => _DialogoEditarNombre(nombreActual: perfil.nombreCompleto),
    );
    if (nuevoNombre == null || nuevoNombre == perfil.nombreCompleto) return;

    await _ejecutar(() async {
      final actualizado = await _perfilService.actualizarPerfil(
        UsuarioModel(
          id: perfil.id,
          nombreCompleto: nuevoNombre,
          email: perfil.email,
          fechaRegistro: perfil.fechaRegistro,
        ),
        tokenFirebase: await _tokenActual(),
      );
      // Se mantiene coherente el nombre visible en Firebase Auth.
      await AuthService.instancia.actualizarNombre(nuevoNombre);
      if (!mounted) return;
      setState(() => _perfil = actualizado);
      _mostrarMensaje('Nombre actualizado.', Colors.green.shade700);
    });
  }

  /// DELETE: elimina el perfil de Supabase y luego la cuenta de Firebase.
  Future<void> _eliminarCuenta() async {
    final perfil = _perfil;
    if (perfil == null) return;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar tu cuenta?'),
        content: const Text(
          'Se borrarán tu perfil y tu cuenta de forma permanente. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    await _ejecutar(() async {
      await _perfilService.eliminarPerfil(perfil.id, tokenFirebase: await _tokenActual());

      String mensaje = 'Tu cuenta fue eliminada.';
      try {
        await AuthService.instancia.eliminarCuenta();
      } on AuthException catch (e) {
        // Los datos ya se borraron; Firebase puede pedir un inicio de sesión
        // reciente para borrar la cuenta. Se cierra la sesión igualmente.
        mensaje = 'Tus datos fueron eliminados. ${e.mensaje}';
        await AuthService.instancia.cerrarSesion();
      }
      if (!mounted) return;
      _mostrarMensaje(mensaje, Colors.green.shade700);
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    });
  }

  /// Ejecuta una operación mostrando progreso y traduciendo errores a mensajes.
  Future<void> _ejecutar(Future<void> Function() operacion) async {
    setState(() => _procesando = true);
    try {
      await operacion();
    } on PerfilException catch (e) {
      _mostrarMensaje(e.mensaje, Colors.red.shade700);
    } on AuthException catch (e) {
      _mostrarMensaje(e.mensaje, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  void _mostrarMensaje(String mensaje, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.fondoClaro,
      appBar: AppBar(
        title: const Text('Mi perfil'),
        backgroundColor: AppTheme.colorPrimario,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(child: _construirContenido()),
    );
  }

  Widget _construirContenido() {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }

    final perfil = _perfil;
    if (perfil == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off, size: 56, color: Colors.grey.shade500),
              const SizedBox(height: 12),
              Text(
                _mensajeError ?? 'No se pudo cargar tu perfil.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _cargarPerfil,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: CircleAvatar(
            radius: 42,
            backgroundColor: AppTheme.colorPrimario,
            child: Text(
              _inicial(perfil.nombreCompleto),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Nombre'),
                subtitle: Text(perfil.nombreCompleto),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Editar nombre',
                  onPressed: _procesando ? null : _editarNombre,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.email_outlined),
                title: const Text('Correo electrónico'),
                subtitle: Text(perfil.email),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Miembro desde'),
                subtitle: Text(_formatearFecha(perfil.fechaRegistro)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        if (_procesando) const Center(child: CircularProgressIndicator()),
        if (!_procesando)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade200),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _eliminarCuenta,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Eliminar mi cuenta'),
          ),
      ],
    );
  }

  static String _inicial(String nombre) {
    final limpio = nombre.trim();
    return limpio.isEmpty ? '?' : limpio[0].toUpperCase();
  }

  static String _formatearFecha(DateTime fecha) {
    final local = fecha.toLocal();
    String dosDigitos(int n) => n.toString().padLeft(2, '0');
    return '${dosDigitos(local.day)}/${dosDigitos(local.month)}/${local.year}';
  }
}

/// Diálogo con un formulario para editar el nombre (mínimo 3 caracteres).
class _DialogoEditarNombre extends StatefulWidget {
  final String nombreActual;

  const _DialogoEditarNombre({required this.nombreActual});

  @override
  State<_DialogoEditarNombre> createState() => _DialogoEditarNombreState();
}

class _DialogoEditarNombreState extends State<_DialogoEditarNombre> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controlador = TextEditingController(text: widget.nombreActual);

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  void _guardar() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _controlador.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar nombre'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controlador,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nombre completo'),
          validator: (valor) {
            if (valor == null || valor.trim().length < 3) {
              return 'El nombre debe tener al menos 3 caracteres';
            }
            return null;
          },
          onFieldSubmitted: (_) => _guardar(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}
