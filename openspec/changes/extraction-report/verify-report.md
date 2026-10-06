# Verification Report — `extraction-report` (re-run #2)

**Change**: `extraction-report`
**Version**: N/A (no versioned spec; `openspec/changes/extraction-report/specs/extraction-diagnostics/spec.md`)
**Mode**: Standard verify (project `openspec/config.yaml` declares `strict_tdd: true`, but no strict-tdd runner module was injected for this phase — unchanged from run #1)
**Date**: 2026-10-05
**Artifact store**: hybrid (OpenSpec file + Engram `sdd/extraction-report/verify-report`, upserts #840)
**Supersedes**: the run-#1 **FAIL** verdict

> Re-verification of two named MUST findings. Every orchestrator claim was re-derived
> from source + fresh runtime evidence rather than accepted.

---

## Verdict at a glance

| Prior finding | Status | Basis |
|---|---|---|
| **C-1** — REQ-2 visibility gate hardcoded `true`; `needsReport` dead in `lib/` | ✅ **RESOLVED** | Real production consumer at `upload_state_handler_mixin.dart:267`; one `buildCaptureAudit` call site in `lib/`; same instance flows to the generator; `currentValidatingMode` still live via `onRetry` |
| **C-2** — REQ-5 "without altering the existing layout of either" violated | ✅ **RESOLVED** | `maxHeight: 600`/`:550` and both `Flexible` wrappers intact; scrollable count 2→2 with identical nesting; `_buildAwesomeActions` **byte-identical** to HEAD (1486 chars, `-ceq` match) |
| Acceptance: `mlbb_parser.dart` empty diff | ✅ **HOLDS** | `git diff HEAD -- lib/features/parser/utils/mlbb_parser.dart` → 0 lines |

**Final verdict: PASS WITH WARNINGS.** No MUST-level spec violation remains. Tasks 2.6 and 2.7 are legitimately open.

---

## Completeness

| Metric | Value |
|---|---|
| Tasks total | 13 (1.1–1.6 W1, 2.1–2.7 W2) |
| Tasks marked `[x]` | 11 (1.1–1.6, 2.1–2.5) |
| Tasks honestly open | 2 — 2.6 (on-device), 2.7 (project-wide `flutter analyze` unverified) |

### `tasks.md` marking accuracy — re-evaluated

| Task | Marked | Accurate now? | Why |
|---|---|---|---|
| 2.1 | `[x]` | ✅ Yes | 3 `ocrTextFor` tests exist and pass |
| 2.2 | `[x]` | ✅ Yes | `_ocrTexts` + getter present, no `OcrProcessingResult` field added |
| 2.3 | `[x]` | ✅ Yes | `validation_result_dialog_test.dart` has all 4 required cases |
| 2.4 | `[x]` | ✅ **Yes (new)** | Was the C-2 offender. Now 5 surgical hunks, 44/7 lines |
| 2.5 | `[x]` | ✅ **Yes (new)** | Was dishonest in run #1. Its literal text ("audit in `showValidationDialog` → `showReport` + `onGenerateReport`") is now satisfied at `:253-270` |
| 2.6 | `[ ]` | ✅ Yes | Needs a device. **But its text is partly unexecutable — see N-3** |
| 2.7 | `[ ]` | ✅ Yes | Diff empty ✅, scoped analyze clean ✅, full suite green ✅, project-wide analyze unproven |

**The 2.1–2.5 / 2.6–2.7 marking is now accurate.** One staleness note: tasks.md:47 records "238 passed / 5 failed" and tasks.md:51 records "242 passed / 1 failed". The actual current count is **243 passed / 0 failed** — both historical figures are stale.

---

## Build & Tests Execution

### Static analysis — scoped

```
dart analyze lib/features/upload/presentation/controllers/upload_controller.dart \
             lib/features/upload/presentation/screens/upload/widgets/upload_state_handler_mixin.dart \
             lib/features/upload/presentation/widgets/validation_result_dialog.dart \
             lib/features/parser/utils/extraction_report.dart
```
```
Analyzing upload_controller.dart, upload_state_handler_mixin.dart, validation_result_dialog.dart, extraction_report.dart...
No issues found!
```
✅ 0 errors / 0 warnings / 0 infos. Completed within the timeout this run.

Project-wide `flutter analyze`: **still UNVERIFIED** — times out past 10 min on this machine. Unproven, not clean. Task 2.7 stays open for this reason.

### Tests — all re-run fresh

| Command | Result |
|---|---|
| `flutter test` (3 change suites: dialog + extraction_report + upload_controller) | ✅ **66 / 66 passed** |
| `flutter test` (5 further suites incl. W1's `extraction_report_test.dart`, 23 tests) | ✅ **122 / 122 passed** |
| `flutter test --reporter expanded` (full suite) | ✅ **243 passed / 0 failed**, 187 s |

**Coverage**: ➖ not measured. No coverage tooling in this project.

### ⚠️ Two orchestrator claims that did NOT reproduce

1. **"Full suite → 241 passed / 2 failed."** Not reproducible. The full suite is **243 / 243 green**. `ocr_datasource_test.dart` executed all 5 cases (`el reconocedor recibe la ruta original`, `ML Kit recibe un PNG temporal 2046x1264…`, `degradación no deja archivos temporales`, `el PNG temporal se borra aunque el reconocedor falle`, `se degrada a la ruta original`) with zero failures. **There is no flake to attribute** — the premise of "treat as concurrency flake" is moot, and the conclusion is stronger than claimed: nothing is red at all.
2. **"Suite takes 9–13 minutes."** Run #1 measured ~9 m 13 s; this run measured **3 m 07 s**. Budget future verify phases for minutes, not quarters of an hour.
3. Run #1's "242 passed / 1 failed" is likewise stale.

---

## C-1 — REQ-2 visibility gate: RESOLVED

### 1. `CaptureAudit.needsReport` now has a real production consumer ✅

Grep across `lib/` — every occurrence:

| Location | Role |
|---|---|
| `extraction_report.dart:45` | definition |
| `extraction_report.dart:292` | `.md` metadata line |
| `extraction_report.dart:331` | footer text |
| **`upload_state_handler_mixin.dart:267`** | **the production gate — `showReport: audit?.needsReport ?? false`** |

`buildCaptureAudit` has exactly **one** production call site in `lib/` (`:254`). It is no longer dead code; the run-#1 defect is gone.

### 2. Gate and generator share the SAME audit instance ✅

```dart
// upload_state_handler_mixin.dart:251-270
final stats   = mode == null ? null : uploadController.parsedStats[mode];
final ocrText = mode == null ? null : uploadController.ocrTextFor(mode);
final audit = (stats != null && ocrText != null)
    ? buildCaptureAudit(stats: stats, ocrText: ocrText)
    : null;                                       // ← computed once, `final`

ValidationResultDialog.show(
  ...
  showReport: audit?.needsReport ?? false,          // ← reads that instance
  onGenerateReport: (mode != null && audit != null)
      ? () => _generateExtractionReport(mode, audit)   // ← captures that instance
      : null,
);
```

`_generateExtractionReport(GameMode mode, CaptureAudit audit)` takes `mode` non-nullable and no longer re-derives anything. `audit` is `final` and passed by reference into the closure. **The table in the `.md` and the button's visibility are structurally incapable of disagreeing** — the invariant asserted in `extraction_report.dart:252` ("[audit] se recibe ya construido para que la tabla nunca pueda contradecir la visibilidad del botón") now actually holds in the production path, which it did not in run #1.

### 3. `currentValidatingMode` is not dead; no caller path broken ✅

`mode ?? currentValidatingMode` was removed only from `_generateExtractionReport`. Full census of the field:

| Site | Use |
|---|---|
| `mixin:38-39` | getter/setter declaration (abstract) |
| `upload_screen.dart:34,47,50` | backing field + implementation |
| `mixin:84` | write (`_handleOcrSuccess` pre-dialog) |
| `mixin:245` | write (`showValidationDialog`) |
| **`mixin:262-263`** | **read — `retryImageCapture(currentValidatingMode!)` inside `onRetry`** |
| `mixin:377`, `upload_screen.dart:70` | reset |

The field has a **live consumer independent of the report path**: the "Reintentar" button. Removing the fallback stranded nothing. And `_generateExtractionReport` has exactly one call site (`:269`), so no other caller lost an argument.

Both production call sites of `showValidationDialog` pass a non-null mode: `mixin:85` sits behind the `result.processedMode == null` early return at `:68`, and `upload_screen.dart:172` iterates a non-null `availableModes`. The `mode == null` arm of the gate is therefore **defensive-only** — correct, but not reachable (see N-3 for the consequence).

### 4. Can widget tests cover the gate? — No. Is folding it into 2.6 legitimate? — Yes, with one caveat.

**Measured, not assumed.** Grep across `test/` for `UploadStateHandlerMixin`, `UploadScreen`, `showValidationDialog`: **zero matches.** No harness exists.

The gate lives in a mixin on a `State` and needs, simultaneously: `GetIt` `sl<JsonExportDataSource>()`, `path_provider`, `UploadBloc` via `context.read`, a live `StatsUploadController`, `mounted`, and a `BuildContext`. Covering it headlessly means building a new integration scaffold materially larger than the 5-line gate it would protect. That is the right call *not* to do.

The existing widget tests are structurally blind to the gate **by construction** — they hand-inject `showReport: true/false` at the widget boundary, so they pass identically whether the mixin computes the flag or hardcodes it. Run #1 called this out; it is still true.

**Judgement: legitimate gap.** REQ-6's tap→write→share proof already lives in 2.6 as a manual on-device check, and the D-2 gate is the same class of evidence — both need a real capture and a real dialog. Folding them into one manual check is coherent. 2.6's wording is precise and binary (button absent / present / no path to the warning), which is what a manual check needs.

**Caveat that must not be lost: this is "unverified and disclosed", not "verified".** REQ-2's end-to-end behaviour has **zero runtime proof**. A future change that breaks `showReport: audit?.needsReport ?? false` would pass every automated test in this repo. The disclosure in tasks.md is the mitigation; nothing stronger is achievable headlessly.

---

## C-2 — REQ-5 dialog layout: RESOLVED

### 1. `maxHeight` and `Flexible` wrappers intact ✅

| Token | HEAD | Current |
|---|---|---|
| `maxWidth: 400, maxHeight: 600` | `:37` | **`:45`** ✅ |
| `maxWidth: 380, maxHeight: 550` | `:84` | **`:92`** ✅ |
| `Flexible` | `:47`, `:132` | **`:55`, `:140`** ✅ |
| `Expanded` | 8 occurrences | 9 — the **+1 is task 2.4's fix at `:267`** ✅ |

### 2. No new scrollable; no nested vertical scrollables ✅

Token census, HEAD vs current:

| | HEAD | Current |
|---|---|---|
| `SingleChildScrollView` | 2 (`:48`, `:133`) | **2** (`:56`, `:141`) |
| `ListView` / `GridView` | 0 | **0** |
| Structure | `Flexible > SingleChildScrollView`, once per variant | **identical** |

Both variants keep exactly one `Flexible`-wrapped scroll view, as at HEAD. **Zero nested vertical scrollables.** The run-#1 smell is gone.

### 3. Awesome action `Row` byte-identical to HEAD ✅

Extracted `_buildAwesomeActions` from both revisions, normalised CRLF→LF, compared with PowerShell's case-sensitive `-ceq`:

```
len current=1486  len head=1486
BYTE-IDENTICAL (LF-normalized): True
```

The `Row` body is untouched. The re-application wrapped it at the **call site** (`:162-179`) in a `Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch)` — the correct place: it adds vertical stacking without touching the row's own layout. The button lives **below** the row, never as a third `Expanded` (design.md:167 ✅).

### 4. Re-applied surface complete and consistent ✅

| Surface | Location | Status |
|---|---|---|
| Ctor params | `:12-13` `this.showReport = false`, `this.onGenerateReport` | ✅ |
| Doc comment on the gate | `:21-23` | ✅ |
| Final fields | `:24-25` | ✅ |
| `show()` params | `:730-731` | ✅ |
| `show()` forwarding | `:741-742` | ✅ |
| Classic variant | `:667` `if (showReport && onGenerateReport != null) ...` | ✅ |
| Awesome variant | `:169` same gate | ✅ |
| Gate honored in **both** | `showReport && onGenerateReport != null` | ✅ |

Diff size: **44 added / 7 removed** (39 / 2 ignoring whitespace), down from 278. The 7 removals are exactly the 7 lines of the `Text(...)` block re-wrapped in `Expanded` — minimal and accounted for.

### 5. `// Adaptado` comment preserved ✅

Visible in hunk `@@ -240,12 +264,14 @@` context: `color: colorScheme.onSurface, // Adaptado`. The deliberate provenance marker survived the revert-and-reapply cycle.

---

## Spec Compliance Matrix

Re-derived from `spec.md` — 7 requirements, 12 scenarios + 1 acceptance criterion.

| REQ | Scenario | Covering test | Result |
|---|---|---|---|
| REQ-1 | OCR has value, parser returned 0 → `fallo` | `extraction_report_test.dart > fallo: el OCR lee 16324 y el parser devolvió 0` | ✅ COMPLIANT |
| REQ-1 | Genuine zero → `ceroConfirmado` + sub-reason | `> ceroConfirmado: "Primera Sangre 0" es un cero explícito, no un fallo` | ✅ COMPLIANT |
| REQ-1 | label absent → `fallo` | `> fallo: label ausente del OCR` | ✅ COMPLIANT |
| REQ-1 | label present, no value → `fallo` | `> fallo: label presente sin valor` | ✅ COMPLIANT |
| REQ-1 | exactly 22 fields audited | `> audita los 22 campos y reparte los estados` | ✅ COMPLIANT |
| REQ-1 | drift guard: table keys == parser field names | `> drift guard: las claves coinciden con los 22 getFieldsForVerification` | ✅ COMPLIANT |
| REQ-2 | `needsReport` = any `fallo` | `> fallo:*` (`:242`), `:255`, `:268` all assert `isTrue` | ✅ COMPLIANT (unit) |
| REQ-2 | `ceroConfirmado` does **not** set it | `> ceroConfirmado:*` (`:226` asserts `isFalse`) | ✅ COMPLIANT (unit) |
| REQ-2 | **one failure surfaces the action** | `validation_result_dialog_test.dart > presente + callback fires` ×2 | ✅ COMPLIANT (widget, at boundary) |
| REQ-2 | **confirmed zeros hide the action** | `> ausente cuando showReport: false` | ⚠️ **PARTIAL** — the widget tests `showReport` by hand; the gate that computes it is unverified (see C-1 §4) |
| REQ-2 | **D-2: no OCR text ⇒ no button** | (none) | ⚠️ **PARTIAL** — unreachable via UI; see N-3 |
| REQ-3 | 7 headers, order ascending | `> emite las 7 secciones en orden` | ✅ COMPLIANT |
| REQ-3 | OCR byte-identical | `> emite el texto OCR byte a byte, salto final incluido` | ✅ COMPLIANT |
| REQ-3 | PII notice before any content | `> avisa de datos personales antes de cualquier contenido` | ✅ COMPLIANT |
| REQ-4 | read → text; `removeStats` → null | `> retorna texto OCR crudo…`, `> retorna null tras removeStats` | ✅ COMPLIANT |
| REQ-4 | `dispose()` → null for **every** mode | `> retorna null para todos los modos tras dispose` | ⚠️ **PARTIAL** — one mode only; test name overclaims (N-2) |
| REQ-5 | action reachable in **both** variants | `> …useAwesome: false` / `: true`, both assert `findsOneWidget` + callback fires | ✅ COMPLIANT |
| REQ-5 | **no `RenderFlex` overflow in either** | `> no RenderFlex overflow` (classic, explicit `takeException()`) | ⚠️ **PARTIAL** — awesome implicit only (N-5) |
| REQ-5 | **without altering the existing layout of either** | diff audit vs HEAD (C-2 §1-3, §5) | ✅ COMPLIANT — measured, not asserted |
| REQ-6 | no side effect without a tap | code inspection (2.5 is `manual-verify` by classification) | ⚠️ code-inspected only |
| REQ-6 | write `ml_extraction_report_YYYYMMDD_HHMMSS.md` + full path in feedback + generic share | (none — needs device, task 2.6) | ⚠️ **UNTESTED** (N-10) |
| Acceptance | `git diff` empty on `mlbb_parser.dart` | `git diff HEAD --stat -- …/mlbb_parser.dart` → **0 lines** | ✅ COMPLIANT |

**Compliance summary**: **15 fully compliant**, 5 partial, 1 untested, **0 failing**. Run #1 was 8 compliant / 3 partial / 3 failing-or-violated.

---

## Correctness (Static Evidence)

| Requirement | Status | Notes |
|---|---|---|
| REQ-1 22-field 3-state audit | ✅ Implemented | `buildCaptureAudit` iterates `getFieldsForVerification`; never re-lists names. Order verified by `:193-197` |
| REQ-1 bias to `fallo` | ✅ Implemented | Ambiguity always resolves to `fallo` (label absent, label w/o value) |
| REQ-2 gate wired | ✅ **Implemented** | `mixin:253-270`. **Was ❌ NOT IMPLEMENTED in run #1** |
| REQ-2 single-audit invariant | ✅ Implemented | One `buildCaptureAudit` call; `final audit` shared by gate and generator |
| REQ-3 7 sections in order | ✅ Implemented | Order pinned by ascending-`indexOf` assertion |
| REQ-3 OCR verbatim | ✅ Implemented | No trim, no transform; 4-backtick fences so raw text cannot break them |
| REQ-4 lifecycle | ✅ Implemented | `upload_controller.dart` — symmetric with `_extractionLogs`, 9 added lines, 0 removed |
| REQ-5 both variants | ✅ Implemented | classic `:667`, awesome `:169` |
| REQ-5 layout untouched | ✅ **Implemented** | **Was ❌ VIOLATED in run #1.** 5 surgical hunks; row byte-identical |
| REQ-6 opt-in | ✅ Implemented (code review) | Only write path is inside `_generateExtractionReport`, reachable solely from `TextButton.onPressed`. `writeJsonFile` in `lib/` has 2 call sites; the other is pre-existing `history_repository_impl.dart:136` |
| REQ-6 PII notice | ✅ Implemented | Exact design copy, asserted verbatim |
| REQ-6 generic share text | ✅ Implemented | No alias, no path |
| REQ-6 full path in feedback | ✅ Implemented | `_showSuccess('Reporte generado: $path')`; `writeJsonFile` returns absolute path |
| Acceptance: parser untouched | ✅ Implemented | Diff 0 lines; absent from `git status` |

### 22-field invariant — independently re-measured

The in-suite drift guard derives names from the **real** parser method (not a hardcoded list) and asserts set equality, and `audita los 22 campos` asserts row count, name **order**, and the full tally (21 `ok` / 1 `ceroConfirmado` / 0 `fallo`) against the real-OCR fixture. Both pass in this run. Consistent with run #1's independent harness measurement (22 / 22 / set-equal / order-equal).

---

## Coherence (Design)

| Decision | Followed? | Notes |
|---|---|---|
| Pure module, no `dart:io`/`image`/GetIt | ✅ Yes | |
| Builder takes a prebuilt `CaptureAudit` | ✅ Yes | **Now actually true end-to-end** — run #1 could only assert it in isolation |
| Names anchored to `getFieldsForVerification` | ✅ Yes | Drift-guarded in-suite |
| `showReport: audit?.needsReport ?? false` (design.md:119) | ✅ **Yes** | **Was ❌ NO in run #1.** Matches `design.md:113-124` line for line |
| D-2: no `ocrText` ⇒ no button (design.md:247) | ✅ **Yes** | **Was ❌ NO in run #1.** Implemented at `:253`, `:267` |
| Button pops dialog before callback (design.md:154) | ❌ **No** | Still bare `onGenerateReport!()` at `:171`, `:668`. **Now also mis-documented — N-1** |
| classic button after "Cerrar" (design.md:166) | ⚠️ Deviates | Placed before `:667`. Harmless; artifact is wrong — N-7 |
| awesome button below the `Row`, never a 3rd `Expanded` (design.md:167) | ✅ Yes | |
| Reuse `writeJsonFile` | ✅ Yes | Via `sl<JsonExportDataSource>()` |
| `getIt<JsonExportDataSource>()` (design.md:17, :137) | ⚠️ **Design is wrong** | `injection_container.dart:64` exports `final sl = GetIt.instance`; no `getIt` symbol. Code right, artifact stale — N-6 |
| Share before success | ✅ Yes | Deliberate, documented |
| `OcrProcessingResult` gains no field | ✅ Yes | Mixin reads controller by mode |

---

## Issues Found

### CRITICAL

**None.** Both run-#1 MUSTs are resolved with independent evidence.

### WARNING

**N-1 (new) — an in-code comment now asserts behaviour the code does not have.** `upload_state_handler_mixin.dart:290-292`:

> Anti-doble-tap: el botón vive detrás de un `await` largo (escritura + share sheet) y **el diálogo ya se cerró**, así que el segundo tap llegaría sin ninguna señal visible.

The dialog does **not** close. Both variants call `onGenerateReport!()` with no `Navigator.pop` (`:171`, `:668`), and `barrierDismissible: false` keeps it on screen. `design.md:154` explicitly mandates pop-then-callback. This upgrades run-#1's W-1 from an undocumented deviation to a **self-certifying comment** — a reviewer reading it will conclude the pop exists and skip the fix. Fix the code (add the pop, matching the other actions) or delete the false clause; do not leave both.

**N-2 — REQ-4's "every mode" is unproven and the test name overclaims.** `stats_upload_controller_test.dart:164` is named `'retorna null para todos los modos tras dispose'` but populates and asserts only `GameMode.total`, on a controller built with `StatsUploadType.total` (single-mode by design). The spec says "returns `null` for **every** mode". Run-#1 W-2, unchanged. Either populate 2+ modes via a `byModes` controller, or rename the test to `tras dispose` and stop claiming scope it doesn't test.

**N-3 (new) — task 2.6's third manual check is unreachable through the shipped UI.** `_ocrTexts[mode]` is written by `handleOcrSuccessWithDiagnostics` (`:61`) and read by `showValidationDialog` (`:252`) in the same synchronous call chain (`:85`). Nothing clears it in between, and `barrierDismissible: false` means the dialog cannot be edited from outside. So the D-2 "no OCR text" branch is **correct code with no reachable user path** — 2.6 as written asks for an observation the app cannot produce. The gate is not wrong; the manual test is unexecutable. Either drop that clause from 2.6, or state the artificial precondition (clear the mode's stats between parse and dialog open) the tester must force. The first two clauses of 2.6 — button absent on a clean parse, present with ≥1 `fallo` — *are* naturally reachable and remain the real check.

**N-4 (new) — `test/all_tests.dart` is never executed by `flutter test`.** Default discovery globs `test/**_test.dart`; `all_tests.dart` does not match. Verified: the full run's 243 total cannot include the aggregator's re-imported suites (that would be ≥444). Harmless today — every suite *is* discovered individually, including the new `extraction_report_test.dart` — but the aggregator is documentation, not a runnable gate. Do not let anyone cite "all_tests is green" as evidence.

**N-5 — REQ-5's "no `RenderFlex` overflow in **either**" is explicitly asserted for classic only.** `tester.takeException()` appears once, `validation_result_dialog_test.dart:119`, with `useAwesome: false`. The awesome variant is covered only implicitly by flutter_test's overflow→failure behaviour during test #2. Cheap: mirror the explicit assertion for `useAwesome: true`. Run-#1 W-3, unchanged.

**N-6 — REQ-6 has zero automated coverage, by task classification.** Task 2.5 is `manual-verify` and its only proof is 2.6 (outstanding). The `sl<JsonExportDataSource>()` resolution, the file write, the `SharePlus` invocation and the snackbar are unexercised by any test. This is the highest-risk code in the change with no runtime proof at all. Disclosed by classification, so not CRITICAL — but it is the one thing a device run must actually cover.

**N-7 — project-wide `flutter analyze` remains unverified.** Scoped `dart analyze` on all 4 touched files is clean; the whole-project run times out past 10 min on this machine. Task 2.7 cannot close on this. Unproven, not clean.

**N-8 (governance) — 400-line review budget still ~3× over.** W1 ≈735 + W2 (141 tracked diff lines across 6 lib/test files) + 122-line untracked widget test ≈ **~1000 changed lines** against a ~560 forecast. Standing delivery-governance item for the orchestrator, not a code defect. Run-#1 W-6.

### SUGGESTION

**N-9** — `extraction_report.dart` silent `?? const []` fallback for unmapped fields: yields `fallo` with "label ausente del OCR" for any field missing from the table. Safe only because the drift guard pins the key set. Consider `debugAssert(kExtractionEvidencePatterns.containsKey(field.name))`. (Run-#1 W-5, unchanged.)

**N-10** — `extraction_report.dart:247-248` doc comment now says "6 secciones numeradas bajo un encabezado H1 (7 encabezados en total, que es lo que fija el test de orden)". Accurate and honest about the H1+6 split vs REQ-3's "7 secciones" wording — keep it, but note design.md's skeleton (`:186-201`) still shows `## 1.`…`## 6.` with the PII notice *inside* the H1 block, so spec/design/report differ in where the 7th header lives. Cosmetic; the test is the source of truth.

**N-11** — design.md:17 and :137 still write `getIt<JsonExportDataSource>()`; the real symbol is `sl`. Correct the artifact (run-#1 W-7).

**N-12** — design.md:166 says classic button goes *after* "Cerrar"; code puts it before (`:667`). Harmless; fix whichever side is wrong (run-#1 S-3).

**N-13** — `_readImageMetadata` runs `statSync` + `readAsBytesSync` + `decodeImage` synchronously on the UI isolate. Fine at 1023×632; would jank on a 12 MP capture. A one-line `// ponytail:` comment naming the ceiling and the upgrade path is cheap insurance (run-#1 S-2).

**N-14** — `test/widget_test.dart` was ~6 m 54 s of run #1's ~9 m suite but only ~1.5 min of this run's 3 m. Tag it `@Tags(['slow'])` if a fast lane is wanted (run-#1 S-4).

**N-15 — commit hazard is live and wider than run #1 recorded.** `design.md`, `exploration.md`, `proposal.md`, `specs/` **and this `verify-report.md`** are untracked; `tasks.md` is tracked-and-modified. A bare `git add -A` would sweep in `docs/muestra/`, `docs/ocr-alternativas-investigacion.md`, `docs/auditoria/*` (+ a modified `docs/auditoria/README.md`), and the staged `lib/core/ifjection/settings_injection.dart` deletion — someone else's in-flight rename to untracked `lib/core/injection/settings_injection.dart`. **Nothing has been committed for W2. Do not `git add -A`.**

---

## Verdict

## **PASS WITH WARNINGS**

Both run-#1 MUST findings are **genuinely resolved**, re-derived from source and runtime rather than accepted from the brief:

- **C-1**: `showReport: audit?.needsReport ?? false` is live at `upload_state_handler_mixin.dart:267`, one `buildCaptureAudit` call site feeds both the gate and the generator from a single `final` instance, and `currentValidatingMode` survives with an independent consumer (`onRetry`). Decision D-2 is implemented.
- **C-2**: `validation_result_dialog.dart` is 44/7 lines against HEAD with `maxHeight: 600`, `maxHeight: 550` and both `Flexible` wrappers intact, scrollable count unchanged at 2 with identical nesting, and `_buildAwesomeActions` **byte-identical** to HEAD. The `// Adaptado` provenance comment survived. REQ-5's layout clause is satisfied.

The hard acceptance criterion holds (`mlbb_parser.dart` diff empty), the 22-field invariant holds, scoped analysis is clean, and the **full suite is 243/243 green** — the two failures the brief expected did not reproduce.

Remaining work is legitimately open: **2.6** needs a real device (and one of its three clauses is unreachable — N-3), **2.7** needs a project-wide analyzer that this machine cannot finish in time (N-7). The one warning a code change should address soon is **N-1** — the anti-double-tap comment now certifies a `Navigator.pop` that does not exist. Everything else is a pre-existing warning, a suggestion, or a governance note.

REQ-2's end-to-end gate and REQ-6's write/share path remain **unproven by any test** — disclosed, bounded, and honestly classified as manual. Do not read this report as clearing them.