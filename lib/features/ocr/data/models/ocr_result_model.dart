import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:insight/features/ocr/data/models/ocr_text_corrector.dart';
import 'package:insight/features/ocr/domain/entities/ocr_result.dart';
import 'package:insight/features/ocr/domain/entities/text_block.dart' as entities;
import 'package:insight/features/ocr/domain/entities/text_line.dart' as entities;

class OcrResultModel extends OcrResult {
  const OcrResultModel({
    required super.recognizedText,
    required super.imagePath,
    required super.processedAt,
    required super.textBlocks,
    required super.averageConfidence,
  });

  factory OcrResultModel.fromRecognizedText(RecognizedText recognizedText, String imagePath) {
    const double kMinBlockConfidence = 0.6;

    final textBlocks = <entities.TextBlock>[];
    final allLineConfidences = <double>[];

    for (final block in recognizedText.blocks) {
      final blockLineConfidences = <double>[];
      final lines = <entities.TextLine>[];

      for (final line in block.lines) {
        final lineConfidence = line.confidence ?? 0.0;
        allLineConfidences.add(lineConfidence);
        blockLineConfidences.add(lineConfidence);

        lines.add(entities.TextLine(text: line.text, boundingBox: line.boundingBox));
      }

      // Filtrar bloques cuyo promedio de confianza de líneas esté bajo el umbral.
      if (blockLineConfidences.isNotEmpty) {
        final blockAvgConfidence =
            blockLineConfidences.reduce((a, b) => a + b) / blockLineConfidences.length;
        if (blockAvgConfidence < kMinBlockConfidence) {
          continue;
        }
      }

      textBlocks.add(
        entities.TextBlock(
          text: block.text,
          boundingBox: block.boundingBox,
          lines: lines,
        ),
      );
    }

    final fullText = textBlocks
        .map((block) => block.lines.map((line) => line.text).join('\n'))
        .join('\n');

    final averageConfidence = allLineConfidences.isEmpty
        ? 0.0
        : allLineConfidences.reduce((a, b) => a + b) / allLineConfidences.length;

    return OcrResultModel(
      recognizedText: fullText,
      imagePath: imagePath,
      processedAt: DateTime.now(),
      textBlocks: textBlocks,
      averageConfidence: averageConfidence,
    );
  }

  /// Como [fromRecognizedText], pero aplica [OcrTextCorrector.correctNumericFields]
  /// a cada línea antes de construir los bloques, corrigiendo confusiones
  /// típicas de OCR (0/O, 1/I/l, 5/S, 8/B, 6/G) en campos numéricos.
  factory OcrResultModel.fromRecognizedTextWithCorrection(
    RecognizedText recognizedText,
    String imagePath,
  ) {
    const double kMinBlockConfidence = 0.6;

    final textBlocks = <entities.TextBlock>[];
    final allLineConfidences = <double>[];

    for (final block in recognizedText.blocks) {
      final blockLineConfidences = <double>[];
      final lines = <entities.TextLine>[];

      for (final line in block.lines) {
        final lineConfidence = line.confidence ?? 0.0;
        allLineConfidences.add(lineConfidence);
        blockLineConfidences.add(lineConfidence);

        final correctedText = OcrTextCorrector.correctNumericFields(line.text);
        lines.add(
          entities.TextLine(text: correctedText, boundingBox: line.boundingBox),
        );
      }

      if (blockLineConfidences.isNotEmpty) {
        final blockAvgConfidence =
            blockLineConfidences.reduce((a, b) => a + b) /
            blockLineConfidences.length;
        if (blockAvgConfidence < kMinBlockConfidence) {
          continue;
        }
      }

      final correctedBlockText =
          OcrTextCorrector.correctNumericFields(block.text);
      textBlocks.add(
        entities.TextBlock(
          text: correctedBlockText,
          boundingBox: block.boundingBox,
          lines: lines,
        ),
      );
    }

    final fullText = textBlocks
        .map((block) => block.lines.map((line) => line.text).join('\n'))
        .join('\n');

    final averageConfidence = allLineConfidences.isEmpty
        ? 0.0
        : allLineConfidences.reduce((a, b) => a + b) / allLineConfidences.length;

    return OcrResultModel(
      recognizedText: fullText,
      imagePath: imagePath,
      processedAt: DateTime.now(),
      textBlocks: textBlocks,
      averageConfidence: averageConfidence,
    );
  }
}
