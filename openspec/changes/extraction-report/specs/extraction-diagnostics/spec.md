# Extraction Diagnostics Specification

## Purpose

New capability. A pure-function evidence tool that audits the 22 fields of `StatsParser.getFieldsForVerification(stats)` against the **raw OCR text** and — opt-in only — writes a 7-section `.md` diagnostics artifact. This change **collects evidence; it does NOT fix the parser.**

## Requirements

### Requirement: Three-state evidence audit (REQ-1)

The system MUST audit exactly the 22 fields returned by `StatsParser.getFieldsForVerification` and classify each as `ok` / `ceroConfirmado` / `fallo`. Classification MUST use OCR evidence (label presence + value in the raw text), never the parser's own regexes.

| Parsed | OCR label | State |
|---|---|---|
| ≠ 0 | any | `ok` |
| 0 | present, value `0` | `ceroConfirmado` |
| 0 | present, value ≠ 0 | `fallo` |
| 0 | present, no value | `fallo` |
| 0 | absent | `fallo` |

Classifying to `fallo` on ambiguity is deliberate: a missed report hides the bug; an extra report costs one tap.

#### Scenario: OCR has the value, parser returned 0

- GIVEN raw OCR text containing `Daño Recibido Máx. / Min 20348`
- AND a parsed `maxDamageTaken` of `0`
- WHEN the audit runs
- THEN the `Daño Tomado Máx./min` row is `fallo`
- AND its evidence cell records the label and value the OCR actually read

#### Scenario: Genuine zero is not a failure

- GIVEN raw OCR text containing `Primera Sangre 0` and a parsed `firstBlood` of `0`
- WHEN the audit runs
- THEN the row is `ceroConfirmado`
- AND the evidence cell keeps the sub-reason (label present, explicit `0`)

**Verification**: unit-testable.

> **DECISION NEEDED (D-1)** — the proposal's closing note says `ceroLegitimo` (label absent) was *merged into* `ceroConfirmado`, but decision D4 and that same note's trigger list classify label-absent as `fallo`. This spec implements D4 (label absent → `fallo`). Confirm the note's wording is stale.

### Requirement: Button visibility gated on failures (REQ-2)

The system MUST derive `needsReport` = `rows.any(state == fallo)`. The "Generar Reporte" action MUST render iff `needsReport` is true. `ceroConfirmado` MUST NOT set it.

#### Scenario: One failure surfaces the action

- GIVEN an audit with exactly one `fallo` and the rest `ok` / `ceroConfirmado`
- WHEN the dialog is shown with `needsReport: true`
- THEN the "Generar Reporte" action is present

#### Scenario: Confirmed zeros hide the action

- GIVEN an audit whose worst state is `ceroConfirmado`
- WHEN the dialog is shown with `needsReport: false`
- THEN no "Generar Reporte" action is present

**Verification**: unit (`needsReport`) + widget (same dialog, flag on/off).

### Requirement: 7-section `.md` artifact (REQ-3)

The generated `.md` MUST contain, in order: (1) header + PII notice, (2) metadata, (3) raw OCR text, (4) field table `campo → valor → estado → evidencia`, (5) parser log, (6) validation, (7) footer. Section 3 MUST be the OCR string **verbatim** — untrimmed, unreordered, untransformed.

#### Scenario: All sections present, OCR unaltered

- GIVEN OCR text with trailing newline and an interior `Daño Recibido Máx. / Min` line
- WHEN the report is built
- THEN all 7 section headers appear
- AND the raw text appears byte-identical to the input

**Verification**: unit-testable.

### Requirement: OCR text lifecycle (REQ-4)

`StatsUploadController` MUST expose `ocrTextFor(GameMode)`, storing the raw OCR text per mode. `removeStats(mode)` MUST clear that mode's entry; `dispose()` MUST clear all.

#### Scenario: Read, then cleared

- GIVEN a successful OCR capture for `GameMode.classic`
- WHEN `ocrTextFor(GameMode.classic)` is read
- THEN it returns the raw text
- WHEN `removeStats(GameMode.classic)` is called
- THEN `ocrTextFor(GameMode.classic)` returns `null`
- WHEN `dispose()` is called
- THEN `ocrTextFor` returns `null` for every mode

**Verification**: unit-testable.

> **DECISION NEEDED (D-2)** — behavior when `ocrTextFor(mode)` is `null` at tap time (dialog opened, no OCR text for the mode). The audit then has no evidence and defaults every row to `fallo`. Hide the action, or emit a report with an empty section 3? Not stated in the proposal.

### Requirement: Both dialog variants (REQ-5)

The action MUST work in the `useAwesome: false` (classic) and `useAwesome: true` (awesome) variants without altering the existing layout of either.

#### Scenario: Action reachable in each variant

- GIVEN `needsReport: true`
- WHEN the dialog is built with `useAwesome: false`, then with `useAwesome: true`
- THEN the action is present in both
- AND no `RenderFlex` overflow is raised in either

**Verification**: widget-testable (both flags) — plus manual on-device confirmation.

### Requirement: Opt-in delivery and PII notice (REQ-6)

Writing the file and invoking the share sheet MUST each require an explicit user tap. The system MUST NOT auto-write, auto-copy, or auto-share. The `.md` MUST carry an explicit PII warning (the raw OCR contains the player's alias and account ID), and the share text MUST be generic — it MUST NOT include the alias.

#### Scenario: No side effects without a tap

- GIVEN the dialog is shown with `needsReport: true`
- WHEN it is dismissed via "Cerrar" / "Cancelar" without tapping "Generar Reporte"
- THEN no file is written
- AND no share sheet is invoked

#### Scenario: Confirmed write reports the path

- GIVEN the user taps "Generar Reporte"
- WHEN generation succeeds
- THEN a file named `ml_extraction_report_YYYYMMDD_HHMMSS.md` is written to the app documents directory
- AND the full path appears in the confirmation feedback
- AND the share sheet is offered with generic text

**Verification**: manual (code review — no side effect without a tap) + on-device tap.

### Requirement: Parser left untouched (acceptance criterion)

The system MUST NOT modify `lib/features/parser/utils/mlbb_parser.dart`.

#### Scenario: Empty diff on the parser

- GIVEN the change is implemented
- WHEN `git diff` is inspected for `lib/features/parser/utils/mlbb_parser.dart`
- THEN the diff is empty

**Verification**: manual.

## Coverage

| REQ | Unit | Widget | Manual |
|---|---|---|---|
| 1 audit | ✅ | — | — |
| 2 visibility | ✅ (`needsReport`) | ✅ | — |
| 3 `.md` | ✅ | — | — |
| 4 lifecycle | ✅ | — | — |
| 5 variants | — | ✅ | ✅ |
| 6 opt-in | — | — | ✅ |
| parser untouched | — | — | ✅ |

Open: **D-1** (state table wording), **D-2** (null OCR text at tap time). Neither blocks design.
