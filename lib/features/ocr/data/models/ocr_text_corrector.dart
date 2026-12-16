/// Corrige confusiones típicas de OCR en campos numéricos antes del parseo MLBB.
///
/// Confusiones corregidas (solo en contexto numérico, entre dígitos):
///   - `0` ↔ `O` (cero vs letra O)
///   - `1` ↔ `I` ↔ `l` (uno vs I mayúscula vs L minúscula)
///   - `5` ↔ `S` (cinco vs letra S)
///   - `8` ↔ `B` (ocho vs letra B)
///   - `6` ↔ `G` (seis vs letra G)
///
/// Usa lookbehind/lookahead para aplicar la corrección solo cuando el carácter
/// está rodeado por dígitos, evitando corromper texto alfabético legítimo.
class OcrTextCorrector {
  static const _ocrConfusions = {
    'O': '0',
    'I': '1',
    'l': '1',
    'S': '5',
    'B': '8',
    'G': '6',
  };

  /// Corrige confusiones típicas de OCR en campos numéricos.
  ///
  /// Aplica correcciones solo cuando el carácter ambiguo está entre dígitos,
  /// preservando el texto alfabético intacto.
  static String correctNumericFields(String text) {
    if (text.isEmpty) return text;

    var result = text;

    _ocrConfusions.forEach((confused, correct) {
      result = _replaceConfusedInNumericContext(result, confused, correct);
    });

    return result;
  }

  /// Reemplaza [confused] por [correct] solo cuando ambos lados son dígitos.
  static String _replaceConfusedInNumericContext(
    String text,
    String confused,
    String correct,
  ) {
    final buffer = StringBuffer();
    final len = text.length;
    final confusedLen = confused.length;

    for (int i = 0; i < len;) {
      final ch = text[i];

      // Verificar si coincide con el carácter confuso en esta posición.
      bool match = false;
      if (confusedLen == 1 && ch == confused) {
        match = true;
      } else if (i + confusedLen <= len &&
          text.substring(i, i + confusedLen) == confused) {
        match = true;
      }

      if (match) {
        final beforeDigit = i > 0 && text[i - 1].contains(RegExp(r'\d'));
        final afterDigit =
            i + confusedLen < len && text[i + confusedLen].contains(RegExp(r'\d'));

        if (beforeDigit && afterDigit) {
          buffer.write(correct);
          i += confusedLen;
        } else {
          buffer.write(confused);
          i += confusedLen;
        }
      } else {
        buffer.write(ch);
        i++;
      }
    }

    return buffer.toString();
  }
}
