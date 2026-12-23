import 'package:flutter/material.dart';
import '../../data/services/chatbot_service.dart';
import '../../domain/models/atractivo_turistico.dart';
import '../screens/ruta_alterna_screen.dart';

class ChatbotSheet extends StatefulWidget {
  final List<AtractivoTuristico> atractivos;

  const ChatbotSheet({
    super.key,
    required this.atractivos,
  });

  static Future<void> mostrar(
      BuildContext context, {
        required List<AtractivoTuristico> atractivos,
      }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ChatbotSheet(atractivos: atractivos),
    );
  }

  @override
  State<ChatbotSheet> createState() => _ChatbotSheetState();
}

class _ChatbotSheetState extends State<ChatbotSheet> {
  static const Color _azulNoche = Color(0xFF0F172A);
  static const Color _azulNocheAcento = Color(0xFF1E293B);
  static const String _rutaAvatar = 'assets/images/chatbot_avatar.jpeg';

  final ChatbotService _service = const ChatbotService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _cargando = false;

  final List<MensajeChatbot> _mensajes = [
    const MensajeChatbot(
      texto: '¡Hola! Soy tu asistente de Turismo Seguro Cusco.\n'
          'Pregúntame lo que necesites sobre el aforo en vivo, rutas de desvío, lugares que visitar o emergencias.',
      esUsuario: false,
    ),
  ];

  Widget _construirAvatar({
    required double size,
    IconData fallbackIcon = Icons.smart_toy,
    double fallbackSize = 18,
  }) {
    return ClipOval(
      child: Image.asset(
        _rutaAvatar,
        width: size,
        height: size,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: _azulNoche,
          alignment: Alignment.center,
          child: Icon(
            fallbackIcon,
            color: Colors.white,
            size: fallbackSize,
          ),
        ),
      ),
    );
  }

  Future<void> _enviarMensaje(String texto) async {
    final limpio = texto.trim();
    if (limpio.isEmpty || _cargando) return;

    setState(() {
      _mensajes.add(MensajeChatbot(texto: limpio, esUsuario: true));
      _cargando = true;
      _controller.clear();
    });
    _bajarScroll();

    final respuesta = await _service.responderConIA(limpio, widget.atractivos);
    if (!mounted) return;

    setState(() {
      _mensajes.add(respuesta);
      _cargando = false;
    });
    _bajarScroll();
  }

  void _bajarScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.72,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Cabecera azul noche
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: _azulNoche,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24, width: 1),
                    ),
                    child: _construirAvatar(
                      size: 34,
                      fallbackIcon: Icons.smart_toy_outlined,
                      fallbackSize: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Asistente Peatonal Cusco',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Mensajes
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(12),
                itemCount: _mensajes.length + (_cargando ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_cargando && index == _mensajes.length) {
                    return const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _azulNoche,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Pensando...',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.blueGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final msg = _mensajes[index];
                  final burbuja = Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.72,
                    ),
                    decoration: BoxDecoration(
                      color: msg.esUsuario
                          ? _azulNocheAcento
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.texto,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: msg.esUsuario
                                ? Colors.white
                                : const Color(0xFF1E293B),
                          ),
                        ),
                        if (msg.circuitoSugerido != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 34,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _azulNoche,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (ctx) => RutaAlternaScreen(
                                      circuito: msg.circuitoSugerido!,
                                      origenNombre:
                                      msg.origenNombre ?? 'Origen',
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.alt_route, size: 16),
                              label: const Text(
                                'Ver ruta alterna',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );

                  if (msg.esUsuario) {
                    return Align(
                      alignment: Alignment.centerRight,
                      child: burbuja,
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6, top: 2),
                        child: _construirAvatar(size: 26, fallbackSize: 15),
                      ),
                      Flexible(child: burbuja),
                    ],
                  );
                },
              ),
            ),

            // Chips de preguntas rápidas
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: ChatbotService.preguntasRapidas.length,
                separatorBuilder: (context, index) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final pregunta = ChatbotService.preguntasRapidas[index];
                  return ActionChip(
                    label: Text(pregunta, style: const TextStyle(fontSize: 12)),
                    onPressed: _cargando ? null : () => _enviarMensaje(pregunta),
                  );
                },
              ),
            ),

            const SizedBox(height: 6),

            // Campo de texto
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        enabled: !_cargando,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _enviarMensaje,
                        decoration: InputDecoration(
                          hintText: 'Escribe tu consulta...',
                          hintStyle: const TextStyle(fontSize: 13),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style:
                      IconButton.styleFrom(backgroundColor: _azulNoche),
                      onPressed: _cargando
                          ? null
                          : () => _enviarMensaje(_controller.text),
                      icon: const Icon(Icons.send,
                          color: Colors.white, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
