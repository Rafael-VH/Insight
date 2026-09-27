import 'package:insight/features/parser/domain/entities/player_performance.dart';
import 'package:insight/features/parser/utils/mlbb_parser.dart';

/// Estado de un campo en la auditoría de evidencia.
///
/// - [ok]: el parser devolvió un valor distinto de 0.
/// - [ceroConfirmado]: el parser devolvió 0 pero el OCR muestra un 0 explícito.
/// - [fallo]: el parser devolvió 0 y el OCR no respalda ese 0.
enum ExtractionFieldStatus { ok, ceroConfirmado, fallo }

/// Una fila de la auditoría: campo, valor parseado, estado y evidencia.
class ExtractionFieldRow {
  /// `StatField.name` verbatim.
  final String field;

  /// `StatField.value` verbatim (ej. `'59.29%'`).
  final String value;

  final ExtractionFieldStatus status;

  /// Una línea con el motivo y el fragmento de OCR que lo respalda.
  final String evidence;

  /// Fragmento exacto del OCR, o `null` si el label no aparece.
  final String? matchedText;

  const ExtractionFieldRow({
    required this.field,
    required this.value,
    required this.status,
    required this.evidence,
    this.matchedText,
  });
}

/// Resultado de [buildCaptureAudit]: una fila por campo verificable.
class CaptureAudit {
  final List<ExtractionFieldRow> rows;

  const CaptureAudit(this.rows);

  /// Hay al menos un campo donde el parser devolvió 0 sin respaldo en el OCR.
  bool get needsReport =>
      rows.any((r) => r.status == ExtractionFieldStatus.fallo);

  int get failureCount =>
      rows.where((r) => r.status == ExtractionFieldStatus.fallo).length;

  /// Conteo por estado, para la línea de metadata del reporte.
  Map<ExtractionFieldStatus, int> get tally => {
        for (final s in ExtractionFieldStatus.values)
          s: rows.where((r) => r.status == s).length,
      };
}

/// Compone, por cada etiqueta OCR, el patrón con valor (`[\s:]*` absorbe el
/// `[\r\n]+` cuando el OCR parte el valor en la línea siguiente) y el patrón
/// de label pelado, que sirve para distinguir "label sin valor" de
/// "label ausente". El primer patrón con match gana.
List<RegExp> _labels(List<String> labels) => [
      for (final l in labels) ...[
        RegExp('$l[\\s:]*(\\d[\\d.,]*)', caseSensitive: false),
        RegExp(l, caseSensitive: false),
      ],
    ];

/// Tabla de evidencia OCR, indexada por los nombres exactos que devuelve
/// `StatsParser.getFieldsForVerification`.
///
/// NO es un espejo del parser: es un snapshot deliberado de las etiquetas
/// **reales de la UI** que los regex del parser no cubren
/// (`Daño Infligido`, `Daño Recibido`, `Torre 1`/`Torre I`, valores partidos en
/// dos líneas). Existe para que el parser pueda arreglarse contra evidencia, no
/// para reproducir sus errores: la deriva entre ambas tablas la atrapa el drift
/// guard de `extraction_report_test.dart`.
final Map<String, List<RegExp>> kExtractionEvidencePatterns = {
  'Partidas Totales': _labels([
    r'Partidas?\s*(?:Totales?|Jugadas?)',
    r'Juegos?\s*Jugados?',
    r'Total\s*(?:Games?|Matches?)',
  ]),
  'Tasa de Victorias': _labels([
    r'Tasa\s*(?:de\s*)?Victorias?',
    r'Win\s*Rate',
  ]),
  'MVP': _labels([r'MVP', r'Most\s*Valuable\s*Player']),
  'KDA': _labels([r'KDA', r'Kill[s]?\s*Death\s*Assist']),
  'Participación en Equipo': _labels([
    r'Participaci[oó]n\s*(?:en\s*)?Equipo',
    r'Participaci[oó]n',
    r'(?:Team\s*)?Fight\s*Participation',
  ]),
  'Oro/Min': _labels([
    r'Oro\s*(?:/|por)\s*Min',
    r'Gold\s*(?:/|per)\s*Min',
    r'\bGPM\b',
  ]),
  'DAÑO a Héroe/Min': _labels([
    r'Da[nñ]o\s*a\s*H[eé]roe\s*(?:/|por)?\s*Min',
    r'Da[nñ]o\s*(?:a\s*)?H[eé]roe',
    r'H[eé]roe\s*DMG\s*(?:/|per)?\s*Min',
  ]),
  'Muertes/Partida': _labels([
    r'Muertes?\s*(?:/|por)\s*Partida',
    r'Deaths?\s*(?:/|per)\s*(?:Game|Match)',
    r'\bDPG\b',
  ]),
  'Daño a Torre/Partida': _labels([
    r'Da[nñ]o\s*a\s*Torre\s*(?:/|por)\s*Partida',
    r'Da[nñ]o\s*a\s*Torre[^\d]{0,12}',
    r'\bTDPG\b',
  ]),
  'Legendario': _labels([r'Legendarios?', r'Legendary']),
  'Savage': _labels([r'Savage', r'Salvaje']),
  'Maniac': _labels([r'Maniac[oa]?', r'Maniac']),
  'Asesinato Triple': _labels([
    r'Asesinato\s+Triple',
    r'Asesinatos?\s+Triples?',
    r'Triple\s*Kill',
  ]),
  'Asesinato Doble': _labels([
    r'Asesinato\s+Doble',
    r'Asesinatos?\s+Dobles?',
    r'Double\s*Kill',
  ]),
  'MVP Perdedor': _labels([
    r'MVP\s*Perdedor',
    r'Losing\s*MVP',
    r'MVP\s*Loss',
  ]),
  'Asesinatos Máx.': _labels([r'Asesinatos?\s*M[aá]x\.?', r'Kills?\s*Max']),
  'Asistencias Máx.': _labels([r'Asistencias?\s*M[aá]x\.?', r'Max\.?\s*Assists?']),
  'Racha de Victorias Máx.': _labels([
    r'Racha\s*(?:de\s*)?Victorias?\s*M[aá]x\.?',
    r'Racha\s*Vic\.?\s*M[aá]x',
    r'Max\.?\s*(?:Win(?:ning)?\s*)?Streak',
  ]),
  'Primera Sangre': _labels([r'Primera\s*Sangre', r'First\s*Blood']),
  'Daño Causado Máx./min': _labels([
    r'Da[nñ]o\s*Causado\s*M[aá]x\.?\s*(?:/|por)\s*min',
    r'Da[nñ]o\s*Infligido\s*M[aá]x\.?',
    r'Da[nñ]o\s*(?:Causado|Infligido)',
  ]),
  'Daño Tomado Máx./min': _labels([
    r'Da[nñ]o\s*(?:Recibido|Tomado)\s*M[aá]x\.?\s*(?:/|por)?\s*min',
    r'Da[nñ]o\s*(?:Recibido|Tomado)[^0-9]{0,15}',
    r'Da[nñ]o\s*(?:Recibido|Tomado)',
  ]),
  'Oro Máx./min': _labels([
    r'Oro\s*M[aá]x\.?\s*(?:/|por)\s*min',
    r'Max\.?\s*Gold\s*(?:/|per)?\s*min',
  ]),
};

/// Clasifica los 22 campos de [stats] contra el [ocrText] crudo.
///
/// El estado nunca depende de los regex del parser: se busca el label en el
/// texto original. La ambigüedad se resuelve hacia [ExtractionFieldStatus.fallo]
/// — un reporte de más cuesta un tap, uno de menos esconde el bug.
CaptureAudit buildCaptureAudit({
  required PlayerPerformance stats,
  required String ocrText,
}) {
  return CaptureAudit([
    for (final f in StatsParser.getFieldsForVerification(stats))
      _classify(f, ocrText),
  ]);
}

ExtractionFieldRow _classify(StatField field, String ocrText) {
  final parsed = double.tryParse(
        field.value.replaceAll('%', '').replaceAll(',', ''),
      ) ??
      0;

  if (parsed != 0) {
    return ExtractionFieldRow(
      field: field.name,
      value: field.value,
      status: ExtractionFieldStatus.ok,
      evidence: 'parser: ${field.value} ≠ 0',
    );
  }

  for (final pattern in kExtractionEvidencePatterns[field.name] ?? const []) {
    final m = pattern.firstMatch(ocrText);
    if (m == null) continue;

    // El patrón de label pelado no tiene grupo 1: label presente, sin valor.
    final raw = m.groupCount > 0 ? m.group(1) : null;
    if (raw == null) {
      return ExtractionFieldRow(
        field: field.name,
        value: field.value,
        status: ExtractionFieldStatus.fallo,
        evidence: 'label presente sin valor',
        matchedText: m.group(0),
      );
    }

    final isZero = RegExp(r'^0+$').hasMatch(raw.replaceAll(RegExp(r'[^0-9]'), ''));
    return ExtractionFieldRow(
      field: field.name,
      value: field.value,
      status: isZero
          ? ExtractionFieldStatus.ceroConfirmado
          : ExtractionFieldStatus.fallo,
      evidence: isZero
          ? 'label presente, valor 0 explícito'
          : 'OCR: "${m.group(0)}" -> $raw ≠ 0 (parser: ${field.value})',
      matchedText: m.group(0),
    );
  }

  return ExtractionFieldRow(
    field: field.name,
    value: field.value,
    status: ExtractionFieldStatus.fallo,
    evidence: 'label ausente del OCR',
  );
}

/// `ml_extraction_report_YYYYMMDD_HHMMSS.md`
String extractionReportFileName(DateTime now) {
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp = '${now.year}${two(now.month)}${two(now.day)}'
      '_${two(now.hour)}${two(now.minute)}${two(now.second)}';
  return 'ml_extraction_report_$stamp.md';
}
