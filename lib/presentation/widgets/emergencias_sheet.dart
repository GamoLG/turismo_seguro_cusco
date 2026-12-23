import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/emergencia_cusco.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';

/// Hoja modal con números y puntos oficiales de asistencia turística en Cusco.
class EmergenciasSheet extends StatelessWidget {
  const EmergenciasSheet({super.key});

  static Future<void> mostrar(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const EmergenciasSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.fondoClaro,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.health_and_safety, color: AppTheme.colorSaturado, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.emergenciasTitulo,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textoPrincipal,
                          ),
                        ),
                        Text(
                          l10n.emergenciasSubtitulo,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...EmergenciaCusco.contactos.map(
                (c) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: 0,
                  color: AppTheme.superficieBlanca,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppTheme.bordeSuave),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.colorSaturado.withValues(alpha: 0.1),
                      child: const Icon(Icons.phone, color: AppTheme.colorSaturado, size: 18),
                    ),
                    title: Text(
                      c.nombre,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppTheme.textoPrincipal,
                      ),
                    ),
                    subtitle: Text(
                      c.detalle,
                      style: const TextStyle(fontSize: 11.5, color: AppTheme.textoSecundario),
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: c.telefono));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Número copiado: ${c.telefono}'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                      child: Text(
                        c.telefono,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.colorAcento,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
