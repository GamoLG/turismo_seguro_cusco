import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turismo_inteligente_cusco_app/data/datasources/atractivos_locales_datasource.dart';
import 'package:turismo_inteligente_cusco_app/data/services/chatbot_service.dart';
import 'package:turismo_inteligente_cusco_app/domain/models/atractivo_turistico.dart';
import 'package:turismo_inteligente_cusco_app/presentation/screens/ruta_alterna_screen.dart';
import 'package:turismo_inteligente_cusco_app/presentation/widgets/chatbot_sheet.dart';

Widget _appConBotonModal(List<AtractivoTuristico> atractivos) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () => ChatbotSheet.mostrar(
            context,
            atractivos: atractivos,
          ),
          child: const Text('Abrir chat'),
        ),
      ),
    ),
  );
}

void main() {
  late List<AtractivoTuristico> atractivos;

  setUp(() {
    atractivos = AtractivosLocalesDatasource.obtenerAtractivosBase();
  });

  testWidgets('abre el modal, muestra cabecera/saludo/chips y cierra con X', (
      tester,
      ) async {
    await tester.pumpWidget(_appConBotonModal(atractivos));
    await tester.tap(find.text('Abrir chat'));
    await tester.pumpAndSettle();

    expect(find.text('Asistente Peatonal Cusco'), findsOneWidget);
    expect(
      find.textContaining('¡Hola! Soy tu asistente de Turismo Seguro Cusco.'),
      findsOneWidget,
    );
    expect(find.byType(Image), findsWidgets);
    expect(
      find.widgetWithText(ActionChip, ChatbotService.preguntasRapidas.first),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.text('Asistente Peatonal Cusco'), findsNothing);
  });

  testWidgets(
    'ignora mensaje vacío, responde vía botón/teclado/chip y navega a RutaAlternaScreen',
        (tester) async {
      await tester.pumpWidget(_appConBotonModal(atractivos));
      await tester.tap(find.text('Abrir chat'));
      await tester.pumpAndSettle();

      // 1. Texto vacío o solo espacios: no agrega burbuja en la lista de mensajes
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ListView).first,
          matching: find.text('   '),
        ),
        findsNothing,
      );

      // 2. Envío con el botón Icons.send
      await tester.enterText(find.byType(TextField), 'Emergencias');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(ListView).first,
          matching: find.text('Emergencias'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('POLTUR'), findsOneWidget);
      final campo = tester.widget<TextField>(find.byType(TextField));
      expect(campo.controller?.text, isEmpty);

      // 3. Envío con acción del teclado (onSubmitted)
      await tester.enterText(find.byType(TextField), 'Zonas libres');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Zonas con tránsito libre recomendadas:'),
        findsOneWidget,
      );

      // 4. Tap en chip rápido que genera sugerencia de desvío y botón "Ver ruta alterna"
      await tester.tap(find.widgetWithText(ActionChip, '¿Qué está saturado?'));
      await tester.pumpAndSettle();

      final botonRuta = find.text('Ver ruta alterna');
      expect(botonRuta, findsOneWidget);
      await tester.ensureVisible(botonRuta);
      await tester.pumpAndSettle();

      // 5. Navegación a RutaAlternaScreen (pump con duración para evitar bloqueos de animación)
      await tester.tap(botonRuta);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RutaAlternaScreen), findsOneWidget);
    },
  );
}
