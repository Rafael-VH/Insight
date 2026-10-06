import 'package:insight/features/parser/domain/entities/game_mode.dart';
import 'package:insight/features/parser/domain/entities/player_performance.dart';
import 'package:insight/features/parser/utils/mlbb_parser.dart';
import 'package:insight/features/parser/utils/mlbb_validator.dart';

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
  'Tasa de Victorias': _labels([r'Tasa\s*(?:de\s*)?Victorias?', r'Win\s*Rate']),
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
  'MVP Perdedor': _labels([r'MVP\s*Perdedor', r'Losing\s*MVP', r'MVP\s*Loss']),
  'Asesinatos Máx.': _labels([r'Asesinatos?\s*M[aá]x\.?', r'Kills?\s*Max']),
  'Asistencias Máx.': _labels([
    r'Asistencias?\s*M[aá]x\.?',
    r'Max\.?\s*Assists?',
  ]),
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
  final parsed =
      double.tryParse(field.value.replaceAll('%', '').replaceAll(',', '')) ?? 0;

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

    final isZero = RegExp(
      r'^0+$',
    ).hasMatch(raw.replaceAll(RegExp(r'[^0-9]'), ''));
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
  final stamp =
      '${now.year}${_two(now.month)}${_two(now.day)}'
      '_${_two(now.hour)}${_two(now.minute)}${_two(now.second)}';
  return 'ml_extraction_report_$stamp.md';
}

String _two(int v) => v.toString().padLeft(2, '0');

/// Metadata de la imagen capturada. La arma el mixin de upload de forma
/// best-effort; acá solo viaja como dato plano.
class ImageReportMetadata {
  final String path;
  final int? width;
  final int? height;
  final int? sizeBytes;

  const ImageReportMetadata({
    required this.path,
    this.width,
    this.height,
    this.sizeBytes,
  });
}

/// Arma el `.md`: 6 secciones numeradas bajo un encabezado H1 (7 encabezados
/// en total, que es lo que fija el test de orden).
///
/// [ocrText] se emite byte a byte: los fences usan 4 backticks justamente para
/// que el texto crudo no pueda romper el markdown. [audit] se recibe ya
/// construido para que la tabla nunca pueda contradecir la visibilidad del botón.
String buildExtractionReport({
  required CaptureAudit audit,
  required String ocrText,
  required List<String> extractionLog,
  required ValidationResult? validation,
  required GameMode mode,
  required DateTime generatedAt,
  ImageReportMetadata? image,
}) {
  final dims = (image?.width != null && image?.height != null)
      ? '${image!.width} x ${image.height}'
      : '—';

  final b = StringBuffer()
    ..writeln('# Reporte de Extracción — Diagnóstico OCR')
    ..writeln(
      '> ⚠️ **Contiene datos personales.** El texto OCR crudo incluye el alias '
      'del jugador y el ID de cuenta tal como aparecen en la captura. '
      'Revísalo antes de compartirlo.',
    )
    ..writeln()
    ..writeln('## 1. Metadata')
    ..writeln('| Clave | Valor |')
    ..writeln('|---|---|')
    ..writeln('| Modo | ${mode.shortName} |')
    ..writeln(
      '| Generado | ${generatedAt.year}-${_two(generatedAt.month)}-'
      '${_two(generatedAt.day)} ${_two(generatedAt.hour)}:'
      '${_two(generatedAt.minute)}:${_two(generatedAt.second)} |',
    )
    ..writeln('| Archivo | ${extractionReportFileName(generatedAt)} |')
    ..writeln('| Imagen | ${image?.path ?? '—'} |')
    ..writeln('| Imagen (px) | $dims |')
    ..writeln('| Imagen (bytes) | ${image?.sizeBytes ?? '—'} |')
    ..writeln('| Caracteres OCR | ${ocrText.length} |')
    ..writeln(
      '| Estado de campos | '
      '${audit.tally.entries.map((e) => '${e.key.name} ${e.value}').join(' · ')} |',
    )
    ..writeln('| needsReport | ${audit.needsReport} |')
    ..writeln()
    ..writeln('## 2. Texto OCR crudo')
    ..writeln()
    ..writeln('````')
    ..write(ocrText)
    ..writeln()
    ..writeln('````')
    ..writeln()
    ..writeln('## 3. Auditoría de campos')
    ..writeln()
    ..writeln('| Campo | Valor | Estado | Evidencia |')
    ..writeln('|---|---|---|---|');
  for (final r in audit.rows) {
    b.writeln(
      '| ${r.field} | ${r.value} | ${r.status.name} | ${_cell(r.evidence)} |',
    );
  }

  b
    ..writeln()
    ..writeln('## 4. Log del parser')
    ..writeln()
    ..writeln('````')
    ..writeln(extractionLog.join('\n'))
    ..writeln('````')
    ..writeln()
    ..writeln('## 5. Validación')
    ..writeln()
    ..write(
      validation == null
          ? '_(sin validación)_\n'
          : StatsValidator.getDebugReport(validation),
    )
    ..writeln()
    ..writeln('## 6. Pie')
    ..writeln(
      'Generado por Insight · auditoría heurística basada en regex de evidencia '
      'sobre el texto OCR; puede marcar `fallo` donde la imagen no muestra el '
      'campo. `needsReport = hay ≥1 fallo`.',
    );

  return b.toString();
}

/// Una celda de tabla no puede traer saltos de línea ni pipes del OCR.
String _cell(String text) =>
    text.replaceAll(RegExp(r'\s+'), ' ').replaceAll('|', r'\|');
