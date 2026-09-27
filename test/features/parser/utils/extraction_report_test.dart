import 'package:flutter_test/flutter_test.dart';
import 'package:insight/features/parser/domain/entities/game_mode.dart';
import 'package:insight/features/parser/domain/entities/player_performance.dart';
import 'package:insight/features/parser/utils/extraction_report.dart';
import 'package:insight/features/parser/utils/mlbb_parser.dart';
import 'package:insight/features/parser/utils/mlbb_validator.dart';

/// OCR real de una captura de "Todas las Temporadas Todos los Juegos".
/// Valores transcritos de `docs/ocr-alternativas-investigacion.md:99,116`
/// (motor de referencia Windows OCR sobre `docs/muestra/*.jpg`, 1023x632).
///
/// Incluye a propósito las dos etiquetas que el parser ignora:
/// `Daño Infligido Máx.` y `Daño Recibido Máx. / Min`.
const _kRealOcr = '''
Todas las Temporadas Todos los Juegos
Partidas Totales 1500
59.29 %
MVP 320
KDA 3.52
Participación en Equipo 49.2%
Oro/Min 6209
DAÑO a Héroe/Min 802
Muertes/Partida 4.70
Daño a Torre/Partida 10994
Legendario 5
Savage 3
Maniac 1
Asesinato Triple 30
Asesinato Doble 25
MVP Perdedor 4
Asesinatos Máx. 12
Asistencias Máx. 20
Racha de Victorias Máx. 8
Primera Sangre 0
Daño Infligido Máx. 20348
Daño Recibido Máx. / Min 16324
Oro Máx./min 1246
''';

/// Estadísticas parseadas que coinciden 1:1 con [_kRealOcr], salvo
/// [maxDamageTaken], que el parser no ve (gap de 12 chars > su `{0,10}`).
PlayerPerformance _stats({
  int totalGames = 1500,
  double winRate = 59.29,
  int mvpCount = 320,
  double kda = 3.52,
  double teamFightParticipation = 49.2,
  int goldPerMin = 6209,
  int heroDamagePerMin = 802,
  double deathsPerGame = 4.7,
  int towerDamagePerGame = 10994,
  int legendary = 5,
  int savage = 3,
  int maniac = 1,
  int tripleKill = 30,
  int doubleKill = 25,
  int mvpLoss = 4,
  int maxKills = 12,
  int maxAssists = 20,
  int maxWinningStreak = 8,
  int firstBlood = 0,
  int maxDamageDealt = 20348,
  int maxDamageTaken = 16324,
  int maxGold = 1246,
}) {
  return PlayerPerformance(
    mode: GameMode.total,
    totalGames: totalGames,
    winRate: winRate,
    mvpCount: mvpCount,
    legendary: legendary,
    savage: savage,
    maniac: maniac,
    tripleKill: tripleKill,
    doubleKill: doubleKill,
    mvpLoss: mvpLoss,
    maxKills: maxKills,
    maxAssists: maxAssists,
    maxWinningStreak: maxWinningStreak,
    firstBlood: firstBlood,
    maxDamageDealt: maxDamageDealt,
    maxDamageTaken: maxDamageTaken,
    maxGold: maxGold,
    kda: kda,
    teamFightParticipation: teamFightParticipation,
    goldPerMin: goldPerMin,
    heroDamagePerMin: heroDamagePerMin,
    deathsPerGame: deathsPerGame,
    towerDamagePerGame: towerDamagePerGame,
    oroMaxMin: maxGold,
    danoTomadoMaxMin: maxDamageTaken,
    danoCausadoMaxMin: maxDamageDealt,
  );
}

ExtractionFieldRow _row(CaptureAudit audit, String field) =>
    audit.rows.firstWhere((r) => r.field == field);

const _kValidation = ValidationResult(
  isValid: true,
  missingFields: ['Oro Máx./min'],
  warningFields: ['MVP (puede ser legítimamente 0)'],
  totalFields: 22,
  validFields: 20,
  extractedValues: {'Partidas Totales': 1500},
);

const _kLog = ['Modo Clásica', 'Daño Tomado Máx./min: 0 patrones', 'fin'];

final _kGeneratedAt = DateTime(2026, 9, 27, 4, 5, 6);

String _build({
  CaptureAudit? audit,
  String ocrText = '$_kRealOcr\n',
  List<String> extractionLog = _kLog,
  ValidationResult? validation = _kValidation,
  GameMode mode = GameMode.total,
  DateTime? generatedAt,
  ImageReportMetadata? image = const ImageReportMetadata(
    path: '/tmp/captura.jpg',
    width: 2046,
    height: 1264,
    sizeBytes: 51234,
  ),
}) {
  return buildExtractionReport(
    audit: audit ?? buildCaptureAudit(stats: _stats(), ocrText: ocrText),
    ocrText: ocrText,
    extractionLog: extractionLog,
    validation: validation,
    mode: mode,
    generatedAt: generatedAt ?? _kGeneratedAt,
    image: image,
  );
}

void main() {
  group('kExtractionEvidencePatterns', () {
    test(
      'drift guard: las claves coinciden con los 22 getFieldsForVerification',
      () {
        final names = StatsParser.getFieldsForVerification(
          _stats(),
        ).map((f) => f.name).toSet();

        expect(names.length, 22);
        expect(kExtractionEvidencePatterns.keys.toSet(), equals(names));
      },
    );

    test('cada patrón captura el valor en el grupo 1', () {
      const matchers = {
        'Daño Tomado Máx./min': 'Daño Recibido Máx. / Min 16324',
        'Daño Causado Máx./min': 'Daño Infligido Máx. 20348',
        'Primera Sangre': 'Primera Sangre 0',
      };

      matchers.forEach((field, line) {
        final withValue = kExtractionEvidencePatterns[field]!.where(
          (p) => p.firstMatch(line)?.group(1) != null,
        );
        expect(
          withValue,
          isNotEmpty,
          reason: 'debe existir un patrón con valor para "$field" en "$line"',
        );
      });
    });
  });

  group('extractionReportFileName', () {
    test('formatea ml_extraction_report_YYYYMMDD_HHMMSS.md', () {
      expect(
        extractionReportFileName(DateTime(2026, 9, 27, 4, 5, 6)),
        'ml_extraction_report_20260927_040506.md',
      );
    });

    test('rellena con ceros los componentes de un solo dígito', () {
      expect(
        extractionReportFileName(DateTime(2026, 12, 31, 23, 59, 59)),
        'ml_extraction_report_20261231_235959.md',
      );
    });
  });

  group('buildCaptureAudit', () {
    test('audita los 22 campos y reparte los estados', () {
      final audit = buildCaptureAudit(stats: _stats(), ocrText: _kRealOcr);

      expect(audit.rows.length, 22);
      expect(
        audit.rows.map((r) => r.field).toList(),
        StatsParser.getFieldsForVerification(
          _stats(),
        ).map((f) => f.name).toList(),
      );
      expect(audit.tally[ExtractionFieldStatus.ok], 21);
      expect(audit.tally[ExtractionFieldStatus.ceroConfirmado], 1);
      expect(audit.tally[ExtractionFieldStatus.fallo], 0);
    });

    test('ok: un valor parseado distinto de 0 no exige evidencia OCR', () {
      final audit = buildCaptureAudit(
        stats: _stats(firstBlood: 418),
        ocrText: 'texto sin ninguna etiqueta reconocible',
      );

      final row = _row(audit, 'Partidas Totales');
      expect(row.status, ExtractionFieldStatus.ok);
      expect(row.value, '1500');
      expect(row.matchedText, isNull);
      expect(audit.failureCount, 0);
      expect(audit.needsReport, isFalse);
    });

    test(
      'ceroConfirmado: "Primera Sangre 0" es un cero explícito, no un fallo',
      () {
        final audit = buildCaptureAudit(stats: _stats(), ocrText: _kRealOcr);

        final row = _row(audit, 'Primera Sangre');
        expect(row.status, ExtractionFieldStatus.ceroConfirmado);
        expect(row.matchedText, 'Primera Sangre 0');
        expect(row.evidence, contains('0'));
        expect(audit.needsReport, isFalse);
      },
    );

    test('fallo: el OCR lee 16324 y el parser devolvió 0', () {
      final audit = buildCaptureAudit(
        stats: _stats(maxDamageTaken: 0),
        ocrText: _kRealOcr,
      );

      final row = _row(audit, 'Daño Tomado Máx./min');
      expect(row.status, ExtractionFieldStatus.fallo);
      expect(row.matchedText, contains('Daño Recibido'));
      expect(row.matchedText, contains('16324'));
      expect(row.evidence, contains('16324'));
      expect(audit.failureCount, 1);
      expect(audit.needsReport, isTrue);
    });

    test('fallo: label ausente del OCR', () {
      final audit = buildCaptureAudit(
        stats: _stats(legendary: 0),
        ocrText: 'Partidas Totales 1500',
      );

      final row = _row(audit, 'Legendario');
      expect(row.status, ExtractionFieldStatus.fallo);
      expect(row.matchedText, isNull);
      expect(row.evidence, 'label ausente del OCR');
      expect(audit.needsReport, isTrue);
    });

    test('fallo: label presente sin valor', () {
      final audit = buildCaptureAudit(
        stats: _stats(tripleKill: 0),
        ocrText: 'Asesinato Triple\nMVP 320',
      );

      final row = _row(audit, 'Asesinato Triple');
      expect(row.status, ExtractionFieldStatus.fallo);
      expect(row.matchedText, 'Asesinato Triple');
      expect(row.evidence, 'label presente sin valor');
      expect(audit.needsReport, isTrue);
    });

    test('fallo: el valor del OCR sobrevive a un salto de línea', () {
      final audit = buildCaptureAudit(
        stats: _stats(maxGold: 0),
        ocrText: 'Oro Máx./min\n1246',
      );

      final row = _row(audit, 'Oro Máx./min');
      expect(row.status, ExtractionFieldStatus.fallo);
      expect(row.matchedText, contains('1246'));
    });
  });

  group('buildExtractionReport', () {
    test('emite las 7 secciones en orden', () {
      final md = _build();

      const headers = [
        '# Reporte de Extracción — Diagnóstico OCR',
        '## 1. Metadata',
        '## 2. Texto OCR crudo',
        '## 3. Auditoría de campos',
        '## 4. Log del parser',
        '## 5. Validación',
        '## 6. Pie',
      ];
      for (final h in headers) {
        expect(md, contains(h), reason: 'falta la sección "$h"');
      }
      expect(
        headers.map(md.indexOf).toList(),
        equals(List.of(headers.map(md.indexOf))..sort()),
        reason: 'las secciones deben ir en orden',
      );
    });

    test('avisa de datos personales antes de cualquier contenido', () {
      expect(
        _build(),
        contains(
          '> ⚠️ **Contiene datos personales.** El texto OCR crudo incluye el alias '
          'del jugador y el ID de cuenta tal como aparecen en la captura. '
          'Revísalo antes de compartirlo.',
        ),
      );
    });

    test('emite el texto OCR byte a byte, salto final incluido', () {
      final ocr = '$_kRealOcr\n';

      expect(_build(ocrText: ocr).contains(ocr), isTrue);
    });

    test('la tabla de auditoría trae las 22 filas con su estado', () {
      final rows = RegExp(
        r'^\| .+ \| .+ \| (ok|ceroConfirmado|fallo) \|',
        multiLine: true,
      ).allMatches(_build()).length;

      expect(rows, 22);
    });

    test('el fallo del OCR queda reflejado en la tabla', () {
      final audit = buildCaptureAudit(
        stats: _stats(maxDamageTaken: 0),
        ocrText: _kRealOcr,
      );

      expect(
        _build(audit: audit),
        contains('| Daño Tomado Máx./min | 0 | fallo |'),
      );
    });

    test('el log del parser va literal y en orden', () {
      expect(_build(), contains(_kLog.join('\n')));
    });

    test('la validación va verbatim tal como la renderiza StatsValidator', () {
      expect(_build(), contains(StatsValidator.getDebugReport(_kValidation)));
    });

    test('la metadata declara modo, fecha, archivo, imagen y conteos', () {
      final md = _build();

      expect(md, contains('| Modo | Total |'));
      expect(md, contains('| Generado | 2026-09-27 04:05:06 |'));
      expect(
        md,
        contains('| Archivo | ml_extraction_report_20260927_040506.md |'),
      );
      expect(md, contains('| Imagen | /tmp/captura.jpg |'));
      expect(md, contains('2046 x 1264'));
      expect(md, contains('51234'));
      expect(md, contains('| Caracteres OCR | ${'$_kRealOcr\n'.length} |'));
      expect(md, contains('| needsReport | false |'));
      expect(md, contains('ok 21 · ceroConfirmado 1 · fallo 0'));
    });

    test('un OCR vacío no rompe la construcción', () {
      final md = _build(ocrText: '');

      expect(md, contains('## 2. Texto OCR crudo'));
      expect(md, contains('## 6. Pie'));
    });

    test('sin validación la sección 5 lo dice en vez de callar', () {
      final md = _build(validation: null);

      expect(md, contains('## 5. Validación'));
      expect(md, isNot(contains('=== REPORTE DE DEPURACIÓN ===')));
    });

    test('sin imagen la metadata no inventa dimensiones', () {
      expect(_build(image: null), isNot(contains('/tmp/captura.jpg')));
    });

    test('el pie declara que la auditoría es heurística', () {
      expect(_build(), contains('puede marcar `fallo`'));
    });
  });
}
