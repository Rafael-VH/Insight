# Design: Extraction Report ("Generar Reporte")

## Technical Approach

One new **pure** module (`lib/features/parser/utils/extraction_report.dart`) holding (a) a 22-entry evidence regex table, (b) `buildCaptureAudit` (3-state classification), (c) `buildExtractionReport` (7-section markdown), (d) `extractionReportFileName`. All I/O and UI wiring stays in `UploadStateHandlerMixin`; `mlbb_parser.dart` is never opened for edit.

```
OCR ─→ StatsUploadController._ocrTexts[mode]        (new, 6 lines, symmetric to _extractionLogs)
        │
        ├─ showValidationDialog (mixin:238)  ← ONLY wiring point (both call sites)
        │    ├─ ocrTextFor(mode) ─┐
        │    ├─ parsedStats[mode] ─┤─→ buildCaptureAudit ─→ audit.needsReport ─→ showReport flag
        │    └─ (null ocrText) ───┘        (pure)                    │
        │                                                      ValidationResultDialog
        │                                                      ├─ classic: TextButton.icon after "Cerrar"
        │                                                      └─ awesome: TextButton.icon BELOW the Row
        └─ onGenerateReport ─→ buildExtractionReport (pure) ─→ writeJsonFile (getIt<JsonExportDataSource>)
                             ─→ SharePlus.share (generic text) ─→ snackbar(full path)
```

## Architecture Decisions

| Decision | Alternatives rejected | Rationale |
|---|---|---|
| Names anchored to `StatsParser.getFieldsForVerification`; module owns **only** evidence regexes | Duplicate 22 names in the module; export private `_CompiledPatterns` | Parser is the single source of order+names; reuse of its lax patterns (`Da[ñn]o[^0-9]{0,20}`) yields false `ok` and reproduces the bug |
| `buildExtractionReport` takes a prebuilt `CaptureAudit` | Recompute the audit inside the builder | Table in the `.md` can never disagree with the visibility gate |
| Module stays pure (no `dart:io`, no `package:image`, no GetIt) | Put the writer next to the builder | Keeps audit+builder unit-testable with zero mocks; I/O is one private mixin method |
| Reuse `JsonExportDataSourceImpl.writeJsonFile` (getIt, `injection_container.dart:137`) | New `writeTextFile` alias; write the file inline | Name is historical, body is generic utf8+flush+path. 0 new lines, 0 interface churn. Comment the name. |
| Single tap → write → share sheet → snackbar(path) | Two buttons (write / share); auto-copy | REQ-6 means "no side effect *without* a tap"; one button = one explicit tap. Share sheet is a second, independent user choice. |
| Section 6 = `StatsValidator.getDebugReport(validation)` verbatim | Re-render validation by hand | Renderer already exists and is tested |
| Image dims decoded best-effort with `image: ^4.10.1` | Omit dims; thread dims from OCR | 2 lines, already-installed package, answers "was it under the 800 px upscale threshold?" |
| Button `showReport`/`onGenerateReport` are **optional** params on the dialog | Required params; a second dialog widget | `ValidationResultDialog.show` stays source-compatible; dialog stays dumb (no audit logic inside) |

## Pure Module Contract

```dart
// lib/features/parser/utils/extraction_report.dart  — pure, no I/O, no Flutter

enum ExtractionFieldStatus { ok, ceroConfirmado, fallo }

class ExtractionFieldRow {
  final String field;                    // StatField.name  (verbatim)
  final String value;                    // StatField.value (verbatim, e.g. '59.29%')
  final ExtractionFieldStatus status;
  final String evidence;                 // one-line: verbatim match + sub-reason
  final String? matchedText;             // exact OCR fragment, null when label absent
}

class CaptureAudit {
  final List<ExtractionFieldRow> rows;
  bool get needsReport => rows.any((r) => r.status == ExtractionFieldStatus.fallo);
  int get failureCount => rows.where((r) => r.status == ExtractionFieldStatus.fallo).length;
  Map<ExtractionFieldStatus, int> get tally;   // for the metadata line
}

CaptureAudit buildCaptureAudit({
  required PlayerPerformance stats,
  required String ocrText,
});

String buildExtractionReport({
  required CaptureAudit audit,
  required String ocrText,                  // MUST be emitted byte-identical
  required List<String> extractionLog,
  required ValidationResult? validation,
  required GameMode mode,
  required DateTime generatedAt,            // required: no hidden clock
  ImageReportMetadata? image,               // path/width/height/sizeBytes, all nullable
});

class ImageReportMetadata {                 // plain data, built impurely by the mixin
  final String path; final int? width; final int? height; final int? sizeBytes;
}

String extractionReportFileName(DateTime now);   // 'ml_extraction_report_YYYYMMDD_HHMMSS.md'
```

**Classification** (iterates `StatsParser.getFieldsForVerification(stats)`; names are never re-listed):

```
numeric = double.tryParse(value.replaceAll('%','').replaceAll(',','')) ?? 0   // bias to auditing
if (numeric != 0)                                   -> ok
else match kExtractionEvidencePatterns[field]  (first pattern with a match wins)
  none / no group(1)  -> fallo   evidence: 'label ausente del OCR'
                         or       'label presente sin valor'
  group(1) == '0'      -> ceroConfirmado  evidence: 'label presente, valor 0 explícito'
  group(1) != '0'      -> fallo   evidence: 'OCR: "<group(0)>" -> <group(1)> ≠ 0 (parser: 0)'
```

`buildExtractionReport` derives the same numbers; it never re-derives status.

## Evidence Table

`final Map<String, List<RegExp>> kExtractionEvidencePatterns` — module-level, **public** (so a test can assert drift), keyed by the exact `getFieldsForVerification` names, 22 entries, 1–3 aliases each. Aliases must include the **real** UI labels the parser ignores: `Daño\s*Infligido` (→ `Daño Causado Máx./min`), `Daño\s*(?:Recibido|Tomado)[^0-9]{0,15}(\d[\d.,]*)` (→ `Daño Tomado Máx./min`; gap 12 > parser's `{0,10}`), `Daño\s*a\s*Torre[^\d]{0,12}(\d[\d.,]*)` (tolerates `Torre 1` / `Torre I`), `[\r\n]+` after the label for values OCR split onto the next line. Every pattern captures the value in group 1. Documented in-file as a deliberate snapshot, not a parser mirror.

**Drift guard (test, not runtime):** `kExtractionEvidencePatterns.keys.toSet()` == names of `getFieldsForVerification`. A new parser field without evidence fails the suite.

## Controller Wiring (5 lines, symmetric to `_extractionLogs`)

| Site | Change |
|---|---|
| field decl (`:38`) | `late final Map<GameMode, String?> _ocrTexts;` |
| `_initializeState` (`:80`,`:87`) | `= {};` + `_ocrTexts[mode] = null;` inside the existing `for` |
| `handleOcrSuccessWithDiagnostics` (`:132`) | `_ocrTexts[mode] = text;` |
| `removeStats` (`:184`) | `_ocrTexts[mode] = null;` — **mandatory**: a retry must not leave the previous capture's text |
| `dispose` (`:271`) | `_ocrTexts.clear();` |
| getter next to `getExtractionLog` (`:71`) | `String? ocrTextFor(GameMode mode) => _ocrTexts[mode];` |

`OcrProcessingResult` gains **no** field: the mixin reads the controller by mode. Everything else the report needs already exists — `parsedStats`, `getExtractionLog(mode)`, `getValidationResult(mode)`, `uploadedImages[mode]`.

## Mixin / Dialog Wiring

```dart
void showValidationDialog(ValidationResult validation, GameMode? mode) {   // :238
  final stats = mode == null ? null : uploadController.parsedStats[mode];
  final ocr   = mode == null ? null : uploadController.ocrTextFor(mode);
  final audit = (stats != null && ocr != null) ? buildCaptureAudit(stats: stats, ocrText: ocr) : null;
  ValidationResultDialog.show(
    context: context, result: validation, useAwesome: _useAwesome,
    showReport: audit?.needsReport ?? false,          // D-2: no ocrText -> no button
    onRetry: ..., onAccept: ...,
    onGenerateReport: audit == null ? null : () => _generateExtractionReport(mode, audit),
  );
}

Future<void> _generateExtractionReport(GameMode mode, CaptureAudit audit) async {
  if (_isGeneratingReport) return;   // anti-double-tap; field on the mixin, no setState needed
  _isGeneratingReport = true;
  try {
    final now = DateTime.now();
    final md = buildExtractionReport(
      audit: audit, ocrText: uploadController.ocrTextFor(mode)!,
      extractionLog: uploadController.getExtractionLog(mode),
      validation: uploadController.getValidationResult(mode),
      mode: mode, generatedAt: now, image: _readImageMetadata(uploadController.uploadedImages[mode]),
    );
    final path = await getIt<JsonExportDataSource>()
        .writeJsonFile(extractionReportFileName(now), md);
    if (!mounted) return;
    await SharePlus.instance.share(ShareParams(          // settings_export_bottom_sheet.dart:117
      files: [XFile(path)],
      subject: 'Insight — Reporte de extracción',
      text: 'Reporte de diagnóstico de extracción OCR generado por Insight.',
    ));
    if (mounted) _showSuccess('Reporte generado: $path');   // existing helper :276
  } catch (e) {
    if (mounted) _showWarning('No se pudo generar el reporte: $e');
  } finally {
    _isGeneratingReport = false;
  }
}
```

The button pops the dialog first (`Navigator.pop` then callback), same as the existing actions, so the button is gone before the await. `_readImageMetadata` = `File.statSync` for `sizeBytes` + `decodeImage` for `width/height`, `null` on any failure (never throws into the report).

## Dialog Signature + Placement

```dart
const ValidationResultDialog({ super.key, required result, required onRetry, required onAccept,
  this.useAwesome = true, this.showReport = false, this.onGenerateReport });
final bool showReport;  final VoidCallback? onGenerateReport;
// same two optional params added to static show({...})
```

- **classic** `_buildClassicActions` (`:641`): after the `Cerrar` `TextButton` →
  `if (showReport) ...[SizedBox(height: 8), TextButton.icon(onPressed: onGenerateReport, icon: Icon(Icons.bug_report_outlined, size: 18), label: Text('Generar Reporte'))]`
- **awesome** `_buildAwesomeActions` (`:646`): return `Column(children: [Row(existing…unchanged), if (showReport) ...[SizedBox(height: 8), TextButton.icon(…, full width, center)]])` — **below** the `Row`, never a third `Expanded`.

## Exact Copy

| Surface | Text |
|---|---|
| Button (both variants) | **Generar Reporte** · `Icons.bug_report_outlined` |
| PII notice (§1) | `> ⚠️ **Contiene datos personales.** El texto OCR crudo incluye el alias del jugador y el ID de cuenta tal como aparecen en la captura. Revísalo antes de compartirlo.` |
| Share `text` | `Reporte de diagnóstico de extracción OCR generado por Insight.` (no alias, no path) |
| Share `subject` | `Insight — Reporte de extracción` |
| Success feedback | `Reporte generado: <fullPath>` (existing `_showSuccess`, 2s snackbar / awesome snackbar) |
| Failure feedback | `No se pudo generar el reporte: <e>` (existing `_showWarning`) |

`.md` skeleton (fenced block so the raw text stays byte-identical; 4-backtick fence so OCR text can never break it):

```markdown
# Reporte de Extracción — Diagnóstico OCR
> ⚠️ **Contiene datos personales.** …

## 1. Metadata
| Clave | Valor |            ← mode, generado, archivo, imagen(path/w/h/bytes), chars OCR, 22-fields tally
## 2. Texto OCR crudo
````
<ocrText verbatim — untrimmed>
````
## 3. Auditoría de campos
| Campo | Valor | Estado | Evidencia |        ← 22 rows, status printed as the enum name
## 4. Log del parser
````
<extractionLog verbatim>
````
## 5. Validación
<StatsValidator.getDebugReport(validation) verbatim>
## 6. Pie
Generado por Insight · auditoría heurística basada en regex de evidencia sobre el texto OCR; puede marcar `fallo` donde la imagen no muestra el campo. `needsReport = hay ≥1 fallo`.
```

## Testing Strategy

| Layer | What | How |
|---|---|---|
| Unit — audit | 3 states incl. `fallo` on `Daño Recibido Máx. / Min 20348` with parsed 0; `ceroConfirmado` on `Primera Sangre 0`; label absent → `fallo`; label w/o value → `fallo`; `rows.length == 22`; **drift guard** `kExtractionEvidencePatterns.keys == getFieldsForVerification names` | `test/features/parser/utils/extraction_report_test.dart`; fixture = real labels/values from `docs/ocr-alternativas-investigacion.md:99,116` (`Daño Infligido Máx. 20348`, `Daño Recibido Máx. / Min 16324`, `10994`, `1246`) as a `const` multiline string |
| Unit — builder | 7 headers present; `report.contains(ocrText)` byte-identical with trailing `\n`; 22 table rows; parser-log line present; `StatsValidator.getDebugReport` text present; empty `ocrText` doesn't throw | same file |
| Unit — `needsReport` | true with ≥1 `fallo`; false when worst state is `ceroConfirmado` | same file |
| Unit — filename | `extractionReportFileName(DateTime(2026,9,27,4,5,6))` == `ml_extraction_report_20260927_040506.md` | same file |
| Unit — controller | `ocrTextFor` returns text after `handleOcrSuccessWithDiagnostics(_sampleOcrText, …)`; `null` after `removeStats(mode)`; `null` for all modes after `dispose` | extend existing `stats_upload_controller_test.dart` (reuses its real parser fixture — **no parser change**) |
| Widget — dialog | `Generar Reporte` present & callback fires with `useAwesome: false` and `true`; absent with `showReport: false`; no `RenderFlex` overflow (fails the test automatically) | new `test/features/upload/presentation/widgets/validation_result_dialog_test.dart`; `show()` from a `TextButton` in `MaterialApp` |
| Registration | both new suites imported + `.main()` called | `test/all_tests.dart` (manual aggregator) |
| Manual | `git diff lib/features/parser/utils/mlbb_parser.dart` is empty; on-device tap writes + shares | apply/verify |

## File Changes

| File | Action | Description |
|------|--------|-------------|
| `lib/features/parser/utils/extraction_report.dart` | Create | evidence table, `buildCaptureAudit`, `buildExtractionReport`, `extractionReportFileName` (pure) |
| `lib/features/upload/presentation/controllers/upload_controller.dart` | Modify | `_ocrTexts` + `ocrTextFor` (6 lines) |
| `lib/features/upload/presentation/widgets/validation_result_dialog.dart` | Modify | 2 optional params + button in both variants |
| `lib/features/upload/presentation/screens/upload/widgets/upload_state_handler_mixin.dart` | Modify | flag at `:238` + `_generateExtractionReport` + `_readImageMetadata` |
| `test/features/parser/utils/extraction_report_test.dart` | Create | audit + builder + needsReport + filename |
| `test/features/upload/presentation/widgets/validation_result_dialog_test.dart` | Create | both variants, flag on/off |
| `test/features/stats/presentation/controllers/stats_upload_controller_test.dart` | Modify | `ocrTextFor` lifecycle |
| `test/all_tests.dart` | Modify | register 2 suites |
| `lib/features/parser/utils/mlbb_parser.dart` | **Unchanged** | acceptance criterion |

## Work Units (review budget)

Forecast ~560 changed lines → **over the 400-line budget**. Two autonomous units:

- **W1 — pure module + unit tests** (~360 lines): `extraction_report.dart` + its suite + `all_tests.dart`. Green, shippable, no UI. The parser-fix change can consume it alone as a fixture generator.
- **W2 — wiring** (~200 lines): controller, dialog, mixin, dialog widget test, controller test.

`Decision needed before apply: No` · `Chained PRs recommended: Yes (if strategy is auto-chain; else one PR, two commits)` · `400-line budget risk: Medium`

## Migration / Rollout

No migration, no schema change, no new persisted state (the `.md` is an orphan file in the app sandbox). Rollback = revert the 8 files; `mlbb_parser.dart` is untouched so the revert cannot land it half-applied.

## Open Questions

- ~~D-1~~ **Resolved** — the proposal's closing note is stale wording; design implements the spec's table (label absent → `fallo`).
- ~~D-2~~ **Resolved** — no `ocrText` for the mode ⇒ `needsReport = false` ⇒ no button. A report with an empty §2 has zero diagnostic value and REQ-3 requires the raw text.
