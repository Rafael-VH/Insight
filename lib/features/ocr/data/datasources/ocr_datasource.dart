import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:insight/core/errors/app_failures.dart';
import 'package:insight/features/ocr/data/models/ocr_result_model.dart';
import 'package:insight/features/ocr/domain/entities/ocr_image_source.dart';
import 'package:insight/features/ocr/domain/entities/ocr_result.dart';
import 'package:path_provider/path_provider.dart';

/// Lado más corto (px) por debajo del cual la imagen de entrada se escala 2x.
/// REQ-1 — 19% de margen: el corpus real mide 1023x632 (lado corto 632).
const int kOcrMinSideForUpscale = 800;

/// Factor de escalado del preprocesado de OCR.
const int kOcrUpscaleFactor = 2;

/// REQ-1. Función pura: decide el upscale sólo a partir del lado más corto.
/// Sin decodificar imagen y sin depender del engine de Flutter.
/// Dimensiones cero o negativas nunca escalan.
bool shouldUpscaleForOcr(int width, int height) =>
    width > 0 &&
    height > 0 &&
    (width < kOcrMinSideForUpscale || height < kOcrMinSideForUpscale);

/// REQ-2/3/5. Función pura, sin I/O: convierte los bytes de la imagen en bytes
/// PNG escalados 2x, o devuelve `null` como centinela de "usa el archivo
/// original" (tanto si falla la decodificación como si no corresponde escalar).
Uint8List? preprocessImageForOcr(Uint8List bytes) {
  final decoded = decodeImage(bytes);
  if (decoded == null) return null;

  // REQ-3 — hornear la orientación ANTES de redimensionar, si no una entrada
  // rotada se escala de costado.
  final upright = bakeOrientation(decoded);

  if (!shouldUpscaleForOcr(upright.width, upright.height)) {
    return null;
  }

  // REQ-2 — el filtro por defecto de copyResize es `nearest`; se exige bicúbico.
  return encodePng(
    copyResize(
      upright,
      width: upright.width * kOcrUpscaleFactor,
      height: upright.height * kOcrUpscaleFactor,
      interpolation: Interpolation.cubic,
    ),
  );
}

/// REQ-7. Preprocesado avanzado para OCR: aplica escala de grises, reducción
/// de ruido, mejora de contraste local y binarización antes del upscale
/// bicúbico 2x. Mejora el reconocimiento en imágenes con reflejos, baja
/// iluminación o texto de bajo contraste.
///
/// Devuelve `null` como centinela si la decodificación falla o no corresponde
/// escalar (lado corto >= umbral).
Uint8List? preprocessImageForOcrAdvanced(Uint8List bytes) {
  final decoded = decodeImage(bytes);
  if (decoded == null) return null;

  // Hornear orientación EXIF antes de cualquier transformación.
  final upright = bakeOrientation(decoded);
  if (!shouldUpscaleForOcr(upright.width, upright.height)) {
    return null;
  }

  // 1. Escala de grises: elimina información de color irrelevante.
  final grayImage = grayscale(upright);

  // 2. Reducción de ruido: filtro mediano simple 3x3.
  final denoised = _applyMedianFilter(grayImage);

  // 3. Mejora de contraste: estiramiento de histograma simple.
  final contrasted = _applyContrastStretch(denoised);

  // 4. Binarización adaptativa simple: umbral basado en la media local.
  final binarized = _applyAdaptiveThreshold(contrasted);

  // 5. Upscale bicúbico 2x para texto pequeño.
  return encodePng(
    copyResize(
      binarized,
      width: binarized.width * kOcrUpscaleFactor,
      height: binarized.height * kOcrUpscaleFactor,
      interpolation: Interpolation.cubic,
    ),
  );
}

/// Filtro mediano 3x3 para reducir ruido salpicado.
Image _applyMedianFilter(Image image) {
  final result = Image(width: image.width, height: image.height);
  for (var y = 1; y < image.height - 1; y++) {
    for (var x = 1; x < image.width - 1; x++) {
      final pixels = <int>[];
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          pixels.add(image.getPixel(x + dx, y + dy).r.toInt());
        }
      }
      pixels.sort();
      final median = pixels[pixels.length ~/ 2];
      result.setPixelRgba(x, y, median, median, median, 255);
    }
  }
  // Copiar bordes sin cambios.
  for (var y = 0; y < image.height; y++) {
    result.setPixelRgba(0, y, image.getPixel(0, y).r.toInt(),
        image.getPixel(0, y).r.toInt(), image.getPixel(0, y).r.toInt(), 255);
    result.setPixelRgba(image.width - 1, y,
        image.getPixel(image.width - 1, y).r.toInt(),
        image.getPixel(image.width - 1, y).r.toInt(),
        image.getPixel(image.width - 1, y).r.toInt(), 255);
  }
  for (var x = 0; x < image.width; x++) {
    result.setPixelRgba(x, 0, image.getPixel(x, 0).r.toInt(),
        image.getPixel(x, 0).r.toInt(), image.getPixel(x, 0).r.toInt(), 255);
    result.setPixelRgba(x, image.height - 1,
        image.getPixel(x, image.height - 1).r.toInt(),
        image.getPixel(x, image.height - 1).r.toInt(),
        image.getPixel(x, image.height - 1).r.toInt(), 255);
  }
  return result;
}

/// Estiramiento de contraste simple: mapea el rango [min, max] a [0, 255].
Image _applyContrastStretch(Image image) {
  int minVal = 255;
  int maxVal = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final v = image.getPixel(x, y).r.toInt();
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
  }
  final range = maxVal - minVal;
  if (range == 0) return image;

  final result = Image(width: image.width, height: image.height);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final v = image.getPixel(x, y).r.toInt();
      final stretched = ((v - minVal) * 255 ~/ range).clamp(0, 255);
      result.setPixelRgba(x, y, stretched, stretched, stretched, 255);
    }
  }
  return result;
}

/// Aplica umbralización adaptativa simple: divide la imagen en bloques y
/// usa la media local como umbral. Útil para texto con iluminación desigual.
Image _applyAdaptiveThreshold(Image image) {
  final blockSize = 15;
  final c = 10; // constante restada a la media local
  final result = Image(width: image.width, height: image.height);

  for (var y = 0; y < image.height; y += blockSize) {
    for (var x = 0; x < image.width; x += blockSize) {
      final blockW = (x + blockSize < image.width) ? blockSize : image.width - x;
      final blockH = (y + blockSize < image.height) ? blockSize : image.height - y;

      // Calcular media local del bloque.
      int sum = 0;
      int count = 0;
      for (var by = 0; by < blockH; by++) {
        for (var bx = 0; bx < blockW; bx++) {
          final pixel = image.getPixel(x + bx, y + by);
          sum += pixel.r.toInt(); // en escala de grises r==g==b
          count++;
        }
      }
      final localMean = count > 0 ? (sum ~/ count).toInt() : 128;
      final threshold = localMean - c;

      // Aplicar umbral al bloque.
      for (var by = 0; by < blockH; by++) {
        for (var bx = 0; bx < blockW; bx++) {
          final pixel = image.getPixel(x + bx, y + by);
          final value = pixel.r.toInt() > threshold ? 255 : 0;
          result.setPixelRgba(
            x + bx,
            y + by,
            value,
            value,
            value,
            pixel.a.toInt(),
          );
        }
      }
    }
  }

  return result;
}

abstract class OcrDataSource {
  Future<String> pickImage(ImageSourceType source);
  Future<OcrResult> recognizeText(String imagePath);
  Future<void> copyTextToClipboard(String text);
}

class OcrDataSourceImpl implements OcrDataSource {
  final ImagePicker imagePicker;
  final TextRecognizer textRecognizer;

  OcrDataSourceImpl({required this.imagePicker, required this.textRecognizer});

  @override
  Future<String> pickImage(ImageSourceType source) async {
    try {
      final ImageSource imageSource = source == ImageSourceType.camera
          ? ImageSource.camera
          : ImageSource.gallery;

      final XFile? pickedFile = await imagePicker.pickImage(source: imageSource, imageQuality: 100);

      if (pickedFile == null) {
        return '';
      }

      return pickedFile.path;
    } catch (e) {
      throw ImagePickerFailure('Failed to pick image: ${e.toString()}');
    }
  }

  @override
  Future<OcrResult> recognizeText(String imagePath) async {
    // Pipeline de reintentos: hasta 3 estrategias de preprocesado.
    // Si el reconocedor lanza excepción en un intento, se propaga como
    // TextRecognitionFailure sin seguir con más intentos. Solo se reintenta
    // cuando el texto reconocido está vacío.
    final strategies = <Future<(InputImage, File?)> Function(String)>[
      _prepareInputImageAdvanced,   // Intento 1: preprocesado avanzado
      _prepareInputImageSimple,     // Intento 2: upscale bicúbico 2x
      _prepareInputImageOriginal,   // Intento 3: archivo original
    ];

    OcrResult? result;
    for (int i = 0; i < strategies.length; i++) {
      final (inputImage, upscaledTemp) = await strategies[i](imagePath);
      try {
        final RecognizedText recognizedText =
            await textRecognizer.processImage(inputImage);

        if (recognizedText.text.isNotEmpty) {
          // REQ-6 — siempre la ruta original: alimenta la miniatura de la UI.
          // REQ-8 — aplicar corrección numérica de OCR a campos reconocidos.
          result = OcrResultModel.fromRecognizedTextWithCorrection(
            recognizedText,
            imagePath,
          );
          break;
        }
        // Texto vacío: probar la siguiente estrategia.
      } catch (e) {
        // Excepción del reconocedor: propagar como TextRecognitionFailure
        // sin seguir con más intentos.
        throw TextRecognitionFailure(
          'Failed to recognize text: ${e.toString()}',
        );
      } finally {
        // Borrar archivo temporal si se creó.
        final File? temp = upscaledTemp;
        if (temp != null) {
          try {
            await temp.delete();
          } catch (_) {
            // Mejor esfuerzo.
          }
        }
      }
    }

    if (result == null) {
      throw const TextRecognitionFailure(
        'No text found in image after all OCR attempts',
      );
    }

    return result;
  }

  /// Prepara la imagen que se le entrega a ML Kit usando el archivo original
  /// sin preprocesado. Devuelve el archivo original y `null` (no hay temp).
  Future<(InputImage, File?)> _prepareInputImageOriginal(String imagePath) async {
    return (InputImage.fromFile(File(imagePath)), null);
  }

  /// Prepara la imagen que se le entrega a ML Kit usando solo upscale
  /// bicúbico 2x (preprocesado simple). Devuelve el PNG temporal y el temp
  /// para eliminar, o el archivo original si falla el preprocesado.
  Future<(InputImage, File?)> _prepareInputImageSimple(String imagePath) async {
    Uint8List? bytes;
    try {
      bytes = await File(imagePath).readAsBytes();
    } catch (_) {
      bytes = null;
    }

    if (bytes == null) {
      return (InputImage.fromFile(File(imagePath)), null);
    }

    Uint8List? upscaled;
    try {
      upscaled = preprocessImageForOcr(bytes);
    } catch (_) {
      upscaled = null;
    }

    if (upscaled == null) {
      return (InputImage.fromFile(File(imagePath)), null);
    }

    final Directory dir = await getTemporaryDirectory();
    final File temp = File(
      '${dir.path}/ocr_upscale_${DateTime.now().microsecondsSinceEpoch}.png',
    );
    await temp.writeAsBytes(upscaled, flush: true);
    return (InputImage.fromFile(temp), temp);
  }

  /// Prepara la imagen que se le entrega a ML Kit usando preprocesado
  /// avanzado (grises, ruido, contraste, binarización + upscale bicúbico 2x).
  /// Devuelve el PNG temporal y el temp para eliminar, o el archivo original
  /// si falla el preprocesado.
  Future<(InputImage, File?)> _prepareInputImageAdvanced(
    String imagePath,
  ) async {
    Uint8List? bytes;
    try {
      bytes = await File(imagePath).readAsBytes();
    } catch (_) {
      bytes = null;
    }

    if (bytes == null) {
      return (InputImage.fromFile(File(imagePath)), null);
    }

    Uint8List? upscaled;
    try {
      upscaled = preprocessImageForOcrAdvanced(bytes);
    } catch (_) {
      upscaled = null;
    }

    if (upscaled == null) {
      return (InputImage.fromFile(File(imagePath)), null);
    }

    final Directory dir = await getTemporaryDirectory();
    final File temp = File(
      '${dir.path}/ocr_upscale_${DateTime.now().microsecondsSinceEpoch}.png',
    );
    await temp.writeAsBytes(upscaled, flush: true);
    return (InputImage.fromFile(temp), temp);
  }

  @override
  Future<void> copyTextToClipboard(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (e) {
      throw TextRecognitionFailure('Failed to copy text to clipboard: ${e.toString()}');
    }
  }
}
