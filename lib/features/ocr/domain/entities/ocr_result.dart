import 'package:insight/features/ocr/domain/entities/text_block.dart';

class OcrResult {
  final String recognizedText;
  final String imagePath;
  final DateTime processedAt;
  final List<TextBlock> textBlocks;
  final double averageConfidence;

  const OcrResult({
    required this.recognizedText,
    required this.imagePath,
    required this.processedAt,
    required this.textBlocks,
    required this.averageConfidence,
  });

  bool get hasText => recognizedText.isNotEmpty;
}
