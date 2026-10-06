import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insight/features/parser/utils/mlbb_validator.dart';
import 'package:insight/features/upload/presentation/widgets/validation_result_dialog.dart';

void main() {
  group('ValidationResultDialog', () {
    testWidgets('Generar Reporte presente + callback fires for useAwesome: false',
        (tester) async {
      bool called = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValidationResultDialog(
              result: const ValidationResult(
                isValid: true,
                missingFields: [],
                warningFields: [],
                totalFields: 22,
                validFields: 22,
                extractedValues: {},
              ),
              onRetry: () {},
              onAccept: () {},
              useAwesome: false,
              showReport: true,
              onGenerateReport: () => called = true,
            ),
          ),
        ),
      );

      expect(find.text('Generar Reporte'), findsOneWidget);
      await tester.tap(find.text('Generar Reporte'));
      await tester.pump();
      expect(called, isTrue);
    });

    testWidgets('Generar Reporte presente + callback fires for useAwesome: true',
        (tester) async {
      bool called = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValidationResultDialog(
              result: const ValidationResult(
                isValid: true,
                missingFields: [],
                warningFields: [],
                totalFields: 22,
                validFields: 22,
                extractedValues: {},
              ),
              onRetry: () {},
              onAccept: () {},
              useAwesome: true,
              showReport: true,
              onGenerateReport: () => called = true,
            ),
          ),
        ),
      );

      expect(find.text('Generar Reporte'), findsOneWidget);
      await tester.tap(find.text('Generar Reporte'));
      await tester.pump();
      expect(called, isTrue);
    });

    testWidgets('ausente cuando showReport: false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValidationResultDialog(
              result: const ValidationResult(
                isValid: true,
                missingFields: [],
                warningFields: [],
                totalFields: 22,
                validFields: 22,
                extractedValues: {},
              ),
              onRetry: () {},
              onAccept: () {},
              useAwesome: false,
              showReport: false,
            ),
          ),
        ),
      );

      expect(find.text('Generar Reporte'), findsNothing);
    });

    testWidgets('no RenderFlex overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValidationResultDialog(
              result: const ValidationResult(
                isValid: true,
                missingFields: [],
                warningFields: [],
                totalFields: 22,
                validFields: 22,
                extractedValues: {},
              ),
              onRetry: () {},
              onAccept: () {},
              useAwesome: false,
              showReport: true,
              onGenerateReport: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
