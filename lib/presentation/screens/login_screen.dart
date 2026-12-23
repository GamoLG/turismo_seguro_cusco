import 'package:flutter/material.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'aforo_screen.dart';
import 'registro_screen.dart';
import 'package:turismo_inteligente_cusco_app/data/services/auth_service.dart';
import 'package:turismo_inteligente_cusco_app/data/services/perfil_service.dart';
import 'package:turismo_inteligente_cusco_app/domain/models/usuario_model.dart';

class LoginScreen extends StatefulWidget {
  /// Servicio de perfiles inyectable (útil en pruebas). Por defecto usa Supabase.
  final PerfilService? perfilService;

  const LoginScreen({super.key, this.perfilService});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscureText = true;
  bool _cargandoCorreo = false;
  bool _cargandoGoogle = false;
  late final PerfilService _perfilService = widget.perfilService ?? PerfilService();

  bool get _ocupado => _cargandoCorreo || _cargandoGoogle;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Inicio de sesión con correo y contraseña validado por Firebase Auth.
  Future<void> _iniciarSesion() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _cargandoCorreo = true);
    try {
      final usuario = await AuthService.instancia.iniciarSesion(
        email: _emailController.text,
        password: _passwordController.text,
      );
      await _entrarALaApp(usuario);
    } on AuthException catch (e) {
      _mostrarError(e.mensaje);
    } finally {
      if (mounted) setState(() => _cargandoCorreo = false);
    }
  }

  Future<void> _iniciarConGoogle() async {
    setState(() => _cargandoGoogle = true);
    try {
      final usuario = await AuthService.instancia.iniciarSesionConGoogle();
      await _entrarALaApp(usuario);
    } on AuthException catch (e) {
      if (e.codigo != 'CANCELADO') _mostrarError(e.mensaje);
    } finally {
      if (mounted) setState(() => _cargandoGoogle = false);
    }
  }

  void _ingresarComoInvitado() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const AforoScreen()),
    );
  }

  /// Paso común tras autenticarse: sincroniza el perfil en Supabase (GET o
  /// POST en el primer ingreso), da la bienvenida y abre el mapa. Un fallo de
  /// Supabase no impide entrar; solo se avisa al usuario.
  Future<void> _entrarALaApp(UsuarioModel usuario) async {
    final perfil = await _perfilService.sincronizarSinFallar(
      usuario,
      obtenerToken: AuthService.instancia.obtenerTokenId,
    );
    if (!mounted) return;

    final nombre = perfil?.nombreCompleto ?? usuario.nombreCompleto;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(perfil != null
            ? 'Bienvenido, $nombre'
            : 'Bienvenido, $nombre. No se pudo sincronizar tu perfil.'),
        backgroundColor: perfil != null ? Colors.green.shade700 : Colors.orange.shade800,
      ),
    );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const AforoScreen()),
    );
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: Colors.red.shade700),
    );
  }

  Future<void> _abrirRecuperarContrasena() async {
    final l10n = AppLocalizations.of(context);
    final correo = await showDialog<String>(
      context: context,
      builder: (context) => _DialogoRecuperarContrasena(
        correoInicial: _emailController.text.trim(),
      ),
    );
    if (correo == null || correo.isEmpty) return;

    try {
      await AuthService.instancia.enviarRecuperacionContrasena(correo);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.enlaceEnviado),
          backgroundColor: Colors.green.shade700,
        ),
      );
    } on AuthException catch (e) {
      _mostrarError(e.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.fondoClaro,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.colorPrimario.withValues(alpha: 0.16),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          'assets/icon/app_icon.png',
                          width: 74,
                          height: 74,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Turismo Seguro Cusco',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textoPrincipal,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Monitoreo y Desvío Peatonal Inteligente',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textoSecundario, fontSize: 13.5),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo Electrónico',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Ingrese su correo';
                      }
                      if (!value.contains('@')) {
                        return 'Ingrese un correo válido';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscureText,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureText ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _obscureText = !_obscureText),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Ingrese su contraseña';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: _ocupado ? null : _abrirRecuperarContrasena,
                      child: Text(AppLocalizations.of(context).olvideContrasena),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: AppTheme.colorPrimario,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _ocupado ? null : _iniciarSesion,
                    child: _cargandoCorreo
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Iniciar Sesión', style: TextStyle(fontSize: 16)),
                  ),
                  const SizedBox(height: 12),

                  // Botón de Google Sign-In
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Color(0xFFDADCE0)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _ocupado ? null : _iniciarConGoogle,
                    child: _cargandoGoogle
                        ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.network(
                          'https://developers.google.com/identity/images/g-logo.png',
                          height: 22,
                          width: 22,
                          // Sin conexión, mostrar una "G" en lugar del widget de error.
                          errorBuilder: (context, error, stackTrace) => const SizedBox(
                            height: 22,
                            width: 22,
                            child: Center(
                              child: Text(
                                'G',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF4285F4),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Continuar con Google',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _ingresarComoInvitado,
                    icon: const Icon(Icons.person_outline),
                    label: const Text('Continuar como Turista Invitado', style: TextStyle(fontSize: 15)),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        '¿No tienes cuenta?',
                        style: TextStyle(color: AppTheme.textoSecundario),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const RegistroScreen()),
                          );
                        },
                        child: const Text(
                          'Regístrate',
                          style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.colorAcento),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogoRecuperarContrasena extends StatefulWidget {
  final String correoInicial;

  const _DialogoRecuperarContrasena({required this.correoInicial});

  @override
  State<_DialogoRecuperarContrasena> createState() =>
      _DialogoRecuperarContrasenaState();
}

class _DialogoRecuperarContrasenaState
    extends State<_DialogoRecuperarContrasena> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.correoInicial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.recuperarContrasenaTitulo),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.recuperarContrasenaDesc, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Correo Electrónico',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancelar),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(l10n.enviarEnlace),
        ),
      ],
    );
  }
}