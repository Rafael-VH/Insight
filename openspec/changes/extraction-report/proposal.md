# Proposal: Extraction Report (botón "Generar Reporte")

## Intent

MVP y `Daño Tomado Máx./min` se guardan como `0` aunque la captura tiene valores. El validator decide por **valor parseado**, no por evidencia OCR, así que solo emite un warning genérico. Este change construye la **herramienta de evidencia**: un `.md` estilo consola que captura todo el pipeline (texto OCR crudo → log del parser → auditoría de los 22 campos → validación) para poder diagnosticar el bug con datos reales.

**Root cause ya confirmado** (`parser/label-mismatch-root-cause`): el parser no conoce los labels reales de la UI (`Daño Infligido Máx.`, `Daño Recibido Máx. / Min`); `Recibido[^0-9]{0,10}` falla por **2 caracteres** (gap real = 12). Los tests pasan porque sus fixtures usan los labels que el *parser* espera, no los que la *imagen* tiene — son circulares.

> **Este change NO arregla el parser.** Recolecta evidencia. El fix va en el change siguiente, con este reporte como fixture.

## Requirements

| # | Requirement | Verification |
|---|---|---|
| REQ-1 | El sistema MUST auditar los 22 campos de `StatsParser.getFieldsForVerification` y clasificarlos en `ok` / `ceroConfirmado` / `fallo` | Test unitario de la clasificación con fixture OCR real |
| REQ-2 | El botón MUST ser visible solo si ≥1 campo es `fallo`; `ceroConfirmado` (label presente con valor `0` en el texto OCR) MUST NOT contar como fallo | Test de `needsReport`; test del diálogo con el flag on/off |
| REQ-3 | El `.md` MUST incluir las 7 secciones: header+aviso, metadata, **texto OCR crudo verbatim**, tabla campo→valor→estado→evidencia, log del parser, validación, footer | Test que asserta las 7 cabeceras y que el OCR crudo aparece sin transformar |
| REQ-4 | El texto OCR MUST persistirse por `GameMode` y MUST limpiarse en `removeStats` | Test de `ocrTextFor`: devuelve texto, `null` tras `removeStats` y `dispose` |
| REQ-5 | El botón MUST funcionar en las variantes classic **y** awesome | Test/análisis de `_buildClassicActions` + `_buildAwesomeActions` |
| REQ-6 | La escritura y el compartir MUST ser **opt-in** (nunca automáticos) | Revisión de código: sin side-effect sin tap |

Escenarios Given/When/Then completos → fase `sdd-spec`.

## Decisiones (para tu revisión)

| # | Decisión | Elección | Por qué |
|---|---|---|---|
| D1 | Entrega | **archivo + compartir nativo**. Sin botón de portapapeles | El share sheet cubre pegar en WhatsApp/email/GitHub. Dos botones que hacen lo mismo es menú sin decisión; el path completo va en el snackbar de confirmación como red de seguridad |
| D2 | Privacidad | Aviso explícito en el `.md`; share opt-in; texto del share genérico (sin alias) | El OCR crudo trae alias/ID de cuenta. Auto-copy filtraría datos sin que el usuario lo elija |
| D3 | Nombre | **`ml_extraction_report_YYYYMMDD_HHMMSS.md`** |Sigue la convención real `ml_stats_YYYYMMDD_HHMMSS.json` (`history_repository_impl.dart:132`). Rechazo `insight-report-{timestamp}`: otro prefijo, otra forma de timestamp. El picker de import filtra `['json']` → el `.md` es inerte ahí |
| D4 | Trigger | `needsReport == rows.any(fallo)`. **`fallo` = parsed==0 ∧ NO hay `0` confirmado en el OCR** | Incluye: label con valor no-cero, label sin valor, **y label ausente del OCR** |
| D5 | `debugPrint('[OCR]')` uncommitted | **Se queda** en este change | Ciclo de diagnóstico activo: es señal gratis. Se borra en el change del fix del parser, cuando el `.md` sea el hogar durable |
| D6 | Escritura a disco | Reusar `JsonExportDataSourceImpl.writeJsonFile` | Ya escribe cualquier string utf8 y devuelve la path. 0 líneas duplicadas |

> ⚠️ **Desviación de exploración (justificada):** la exploración definiendo `ceroLegitimo` (label ausente → NO fallo) como estado que **oculta** el botón. Eso contradice el requerimiento: si el campo no está en la imagen, el valor sigue siendo desconocido, y eso es justo lo que el usuario quiere reportar. Fusioné `ceroLegitimo` + `ceroEnImagen` en `ceroConfirmado` y dejé 3 estados. El sub-motivo se conserva en la columna de evidencia del `.md`.

## Scope

**In:** `extraction_report.dart` (módulo puro: tabla de evidencia + audit 3-estados + builder del `.md`); `_ocrTexts` por `GameMode` en `StatsUploadController`; `showReport`/`onGenerateReport` en `ValidationResultDialog` (classic: `TextButton` tras *Cerrar*; awesome: `TextButton.icon` **debajo** del `Row`, no como tercer `Expanded`); wiring + flag en `showValidationDialog` (único punto por donde pasan los 2 call sites).

**Out:** cualquier cambio en `mlbb_parser.dart` (**diff debe quedar vacío**); feature `report/`; dependencia nueva; parseo de `textBlocks`/bounding boxes; el fix del parser.

## Approach

`lib/features/parser/utils/extraction_report.dart`, función pura, sin GetIt (el controller se instancia en `initState`). Ancla de los 22 **nombres** en `getFieldsForVerification` (fuente única); la tabla propia tiene solo los **regex de evidencia** (presencia de label + valor), con aliases reales que el parser ignora — reusar `_CompiledPatterns` (privada, y laxas) daría falsos positivos y reproduciría el bug. Sesgo deliberado: ante duda, `fallo`.

## Affected Areas

| Path | Impact |
|---|---|
| `lib/features/parser/utils/extraction_report.dart` | New — audit + builder (puro) |
| `.../upload/presentation/controllers/upload_controller.dart` | Modified — `_ocrTexts` (5 líneas) |
| `.../upload/presentation/widgets/validation_result_dialog.dart` | Modified — 2 variantes |
| `.../upload/widgets/upload_state_handler_mixin.dart:238` | Modified — flag + `onGenerateReport` |
| `test/features/parser/utils/extraction_report_test.dart` | New — + registro en `test/all_tests.dart` (aggregator manual) |
| `lib/features/parser/utils/mlbb_parser.dart` | **Unchanged** |

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| Audit con falsos negativos en OCR degradado → el botón no aparece y no hay cómo reportar | Med | Sesgo a `fallo`: solo `ceroConfirmado` suprime. Natureza heurística declarada en el `.md` |
| Tabla de labels desincronizada del parser (22 labels en 2 lugares) | Med | Nombres anclados a `getFieldsForVerification`; tabla solo con regex de evidencia, documentada como snapshot deliberado |
| PII (alias, ID de cuenta) en el `.md` persistido + compartido | Med | Aviso en el archivo, share opt-in, sin auto-copy, texto del share genérico |

## Rollback Plan

Revert de los 5 archivos de `Affected Areas`. Sin migración, sin cambio de esquema, sin estado persistido nuevo (el `.md` es un archivo huérfano en el sandbox). `mlbb_parser.dart` nunca se tocó → el revert no puede dejarlo a medias.

## Dependencies

Ninguna nueva. `share_plus ^12.0.1` y `path_provider ^2.1.5` ya instalados; `getApplicationDocumentsDirectory()` = sandbox interno (sin permisos, ya en producción con el export JSON).

## Success Criteria

- [ ] `mlbb_parser.dart` con diff vacío
- [ ] Botón visible solo con ≥1 `fallo`, en classic **y** awesome
- [ ] `.md` con las 7 secciones y el OCR crudo verbatim
- [ ] `ocrTextFor(mode)` devuelve texto; `null` tras `removeStats` y `dispose`
- [ ] `flutter analyze` limpio; `flutter test` ≥ 191 (baseline verde) con la suite nueva registrada en `test/all_tests.dart`
