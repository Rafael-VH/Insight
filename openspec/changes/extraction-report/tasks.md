# Tasks: Extraction Report ("Generar Reporte")

## Review Workload Forecast

| Field | Value |
|-------|-------|
| Estimated changed lines | ~560 (W1 ~360, W2 ~200) |
| 400-line budget risk | Medium |
| Chained PRs recommended | Yes |
| Suggested split | W1 pure module + unit tests → W2 wiring |
| Delivery strategy | ask-always |
| Chain strategy | pending |
| Session budget | 800 lines — 560 fits |

Decision needed before apply: Yes
Chained PRs recommended: Yes
Chain strategy: pending
400-line budget risk: Medium

> **Apply W1 (2026-09-27)** — chain strategy resolved by the orchestrator to
> `stacked-to-main`; W1 is PR #1. Actual W1 size came in at ~735 changed lines
> (forecast said ~360): the 22-entry evidence table plus its suite were
> under-counted. Reported as a budget risk in the apply-progress artifact.

### Suggested Work Units

| Unit | Goal | Likely PR | Notes |
|------|------|-----------|-------|
| W1 | Pure module `extraction_report.dart` + unit suite | PR 1 | Green, no UI. Doubles as fixture generator for the parser-fix change. |
| W2 | Controller + dialog + mixin wiring | PR 2 | Depends on W1. Needs `size` split or chained base = PR 1 branch. |

## Phase 1: W1 — Pure module (strict TDD)

- [x] 1.1 **RED** `test/features/parser/utils/extraction_report_test.dart`: drift guard `kExtractionEvidencePatterns.keys.toSet()` == 22 `getFieldsForVerification` names; `extractionReportFileName(DateTime(2026,9,27,4,5,6))` == `ml_extraction_report_20260927_040506.md`. *unit-testable*
- [x] 1.2 **RED** Same file, 3-state audit: `fallo` on `Daño Recibido Máx. / Min 16324` with parsed `0`; `ceroConfirmado` on `Primera Sangre 0`; `fallo` label absent; `fallo` label w/o value; `rows.length == 22`. Fixture = real labels from `docs/ocr-alternativas-investigacion.md:99,116`. *unit-testable*
- [x] 1.3 **GREEN** `lib/features/parser/utils/extraction_report.dart`: `ExtractionFieldStatus`, `ExtractionFieldRow`, `CaptureAudit` (`needsReport`/`failureCount`/`tally`), public `kExtractionEvidencePatterns` (22 keys, value in group 1; aliases `Daño\s*Infligido`, `Daño\s*(?:Recibido|Tomado)[^0-9]{0,15}`, `Daño\s*a\s*Torre`, `[\r\n]+` continuation). No `dart:io`/`image`/GetIt. *unit-testable*
- [x] 1.4 **GREEN** Same module: `buildExtractionReport` 7 sections (PII notice, metadata, OCR verbatim, 22-row table, parser log, `StatsValidator.getDebugReport` verbatim, footer); 4-backtick fences. *unit-testable*
- [x] 1.5 **RED+GREEN** Builder tests: 7 headers present, `report.contains(ocrText)` byte-identical with trailing `\n`, 22 rows, `needsReport` true/false, empty `ocrText` no throw. *unit-testable*
- [x] 1.6 Register both new suites in `test/all_tests.dart`; `flutter analyze` clean, `flutter test` green. *unit-testable* — only 1 of the 2 suites exists in W1; the dialog suite is task 2.3 (W2).

## Phase 2: W2 — Wiring (strict TDD)

- [ ] 2.1 **RED** `test/features/stats/presentation/controllers/stats_upload_controller_test.dart`: `ocrTextFor` returns raw text after `handleOcrSuccessWithDiagnostics`, `null` after `removeStats`, `null` for all modes after `dispose`. *unit-testable*
- [ ] 2.2 **GREEN** `upload_controller.dart`: `_ocrTexts` (`:38`,`:80`,`:87`), set `:132`, clear `:184` + `dispose` `:271`, getter `ocrTextFor` beside `getExtractionLog` (`:71`). No new `OcrProcessingResult` field. *unit-testable*
- [ ] 2.3 **RED** `test/features/upload/presentation/widgets/validation_result_dialog_test.dart`: "Generar Reporte" present + callback fires for `useAwesome: false` and `true`; absent when `showReport: false`; no `RenderFlex` overflow. *widget-testable*
- [ ] 2.4 **GREEN** `validation_result_dialog.dart`: optional `showReport = false` / `onGenerateReport` on ctor + `show({})`; classic button after "Cerrar" (`:641`), awesome `Column[Row, button]` **below** (`:646`). *widget-testable*
- [ ] 2.5 **GREEN** `upload_state_handler_mixin.dart`: audit in `showValidationDialog` (`:238`) → `showReport` + `onGenerateReport`; `_generateExtractionReport` (guard, `writeJsonFile` reusado, `SharePlus` generic text, `_showSuccess('Reporte generado: $path')`, `_showWarning` on throw, `finally` reset); `_readImageMetadata` (`statSync` + `decodeImage`, null on failure). *manual-verify*
- [ ] 2.6 On-device: tap writes file + offers share sheet + snackbar shows full path; dismiss writes nothing. *manual*
- [ ] 2.7 Acceptance: `git diff lib/features/parser/utils/mlbb_parser.dart` empty; `flutter analyze` clean; `flutter test` ≥ 191 baseline + new. *manual*

## Dependency Order

1.1 → 1.2 → 1.3 → 1.4 → 1.5 → 1.6 (W1, no UI) → 2.1 → 2.2 → 2.3 → 2.4 → 2.5 → 2.6 → 2.7 (W2).
`mlbb_parser.dart` is **untouched by every task** — acceptance criterion, verified in 2.7.
