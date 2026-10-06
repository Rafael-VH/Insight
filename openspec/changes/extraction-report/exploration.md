# Exploration: extraction-report

**Change**: `extraction-report` — botón "Generar Reporte" de extracción (pipeline imagen → OCR → parser → validación)
**Date**: 2026-09-27
**Mode**: BOTH (OpenSpec + Engram)

## Resumen ejecutivo

El botón es de **diagnóstico, no de corrección**: captura la evidencia del pipeline (texto OCR crudo + log del parser + auditoría de 22 campos) en un `.md` y lo comparte. Es viable **sin dependencias nuevas** (`share_plus` 12.0.1 y `path_provider` 2.1.5 ya están, y el flujo archivo→compartir ya existe y funciona en `settings_export_bottom_sheet.dart:117`).

La costura mínima es: **persistir `ocrText` por `GameMode` en `StatsUploadController`** (1 mapa nuevo, simétrico a `_extractionLogs`/`_uploadedImages`), y un **módulo puro nuevo en `lib/features/parser/utils/`** con (a) la tabla de labels OCR por campo y (b) el builder del `.md`. **Cero cambios en `mlbb_parser.dart`** — sus regex son internas (`_CompiledPatterns` es privada) y deliberadamente laxas; reusarlas para la auditoría produciría falsos negativos.

**Hallazgo raíz confirmado**: `docs/ocr-alternativas-investigacion.md:99` registra las etiquetas **reales** de la UI de MLBB — `"Daño Infligido Máx."` y `"Daño Recibido Máx. / Min"`. El parser no conoce ninguna de las dos. Para *taken* el regex laxo `Recibido[^0-9]{0,10}(\d{4,6})` (`mlbb_parser.dart:250`) **falla por 2 caracteres**: el separador real `" Máx. / Min "` mide 12, el patrón permite 10 → 0. *Dealt* sobrevive por suerte gracias al fallback más ancho `Da[ñn]o[^0-9]{0,20}` (`:229`). Esto es exactamente el bug de QA, y la auditoría del reporte lo va a exhibir campo por campo.

## Current State

### 1. Dependencias — confirmadas, sin cambios de pubspec

| Package | pubspec.yaml | pubspec.lock | Estado |
|---|---|---|---|
| `share_plus` | `^12.0.1` (l.50) | 12.0.1 | ✅ presente |
| `path_provider` | `^2.1.5` (l.52) | 2.1.5 (`path_provider_android` 2.2.22) | ✅ presente |
| `file_picker` | `^10.3.10` (l.51) | 10.3.10 | ✅ presente |
| `permission_handler` | `^12.0.1` (l.46) | — | presente, **no necesario** para este change |

Ambos siguen ahí tras la limpieza de *heroes & Supabase*. **El reporte puede usar archivo + compartir nativo sin tocar `pubspec.yaml`.**

### 2. Flujo exacto OCR → diálogo

```
OcrDataSourceImpl.recognizeText (ocr_datasource.dart:85)
  └─ RecognizedText  ── debugPrint('[OCR] ...')  ← línea 93, UNCOMMITTED
  └─ OcrResultModel.fromRecognizedText (l.100)  → OcrResult{recognizedText, imagePath, processedAt, textBlocks}
       ↓ OcrRepository → RecognizeImageText → OcrBloc → OcrSuccess
       ↓
UploadStateHandlerMixin._handleOcrSuccess (upload_state_handler_mixin.dart:54)
  └─ uploadController.handleOcrSuccessWithDiagnostics(state.result.recognizedText, state.result.imagePath)  ← l.55
       │   ⚠ITY: el `text` entra como parámetro y se PIERDE — solo se guarda
       │   `_extractionLogs[mode]` (log del parser) y `_uploadedImages[mode]` (ruta).
       │   También se descarta `parseResult.rawMatches` (disponible en l.122, nunca almacenado).
       └─ OcrProcessingResult{stats, validation, imagePath, extractionLog, processedMode}  ← SIN ocrText
       ↓
  └─ if (result.hasValidStats && result.validation != null)  → l.79
       └─ showValidationDialog(result.validation!, mode)   ← SOLO ValidationResult
```

**Dos call sites de `showValidationDialog`** — el botón debe funcionar en los dos:

| # | Ubicación | Contexto disponible |
|---|---|---|
| 1 | `upload_state_handler_mixin.dart:79` (post-OCR) | `result` completo en scope |
| 2 | `upload_screen.dart:172` (tap en badge de `UploadModeCard`) | solo `validation` del controller + `mode` |

**Intrusividad de persistir `ocrText` por modo: mínima.** El mapa es exactamente simétrico a los 4 existentes (`_uploadedImages`, `_parsedStats`, `_validationResults`, `_isProcessing`):

- declarar `late final Map<GameMode, String> _ocrTexts` + getter `ocrTextFor(mode)`
- 2 líneas en `_initializeState` (`:75-89`, dentro del `for` existente)
- 1 línea en `handleOcrSuccessWithDiagnostics` (junto a `:132`)
- 1 línea en `removeStats` (junto a `:184`) — **importante**: si no, un retry deja el texto de la captura anterior y el reporte miente
- 1 línea en `dispose` (junto a `:268`)

`OcrProcessingResult` **no necesita** campo nuevo: el mixin puede leer el texto del controller por `mode`. Añadirlo al result sería redundante.

Nota: `OcrResult.textBlocks`/`TextLine` (con bounding boxes) existen y no se persisten. `recognizedText` ya viene unido con `\n` por línea (`ocr_result_model.dart:25-27`), así que **el string crudo conserva la estructura de líneas** — suficiente para diagnosticar el bug "valor en la línea siguiente" de MVP. No hacen falta los bounding boxes.

### 3. Vocabulario de labels y la costura del audit

**Los patterns NO son exportables**: `_CompiledPatterns` es una clase **privada** (`mlbb_parser.dart:14`). No hay constantes de label exportadas en ningún lado.

**Los 22 nombres de campo SÍ están canónicos y son reutilizables**: `StatsParser.getFieldsForVerification(stats)` (`mlbb_parser.dart:627-652`) devuelve exactamente 22 `StatField` con labels **idénticos** a las keys de `ValidationResult.extractedValues` y a los `warningFields`/`missingFields` del validator. Verificado campo por campo, los tres conjuntos coinciden. `test/core/utils/stats_parser_test.dart:240` ya asserta `length == 22`.

→ **El audit debe iterar `getFieldsForVerification(stats)` y NO duplicar la lista de 22 nombres.**

**Por qué NO reusar los regex del parser para el audit** (además de ser privados):

| Patrón laxo | Efecto sobre el audit |
|---|---|
| `Da[ñn]o[^0-9]{0,20}(\d{4,6})` (`:229`) | Casa "Daño" con cualquier número a ≤20 chars → el audit reportaría `ok` para campos que el parser quizá no抓ó |
| `(?:M[aá]x\|Max)\.?[^0-9]{0,15}(\d{4,6})` (`:230`) | Casa "Máx" de *cualquier* fila → evidencia espuria |
| `MVPLoss` vs `MVP` | el audit preguntaría "¿el campo MVP capturó?" cuando el `0` vino de otra línea |

El audit responde una pregunta **distinta**: *"¿el label de este campo aparece en el texto OCR, y con qué valor?"*. Reusar los patrones de *extracción de valor* para *detección de evidencia* invierte la lógica y produce el bug de nuevo.

**Costura menos invasiva: tabla propia de labels, label-anchored, en un módulo nuevo.**

```
fieldName (de getFieldsForVerification)  →  List<RegExp> label-anchored
```

con **aliases múltiples por campo** — incluyendo los labels REALES de la UI que el parser no conoce. Solo así el reporte puede decir *"el OCR lee `Daño Recibido Máx. / Min 20348`, el parser esperaba `Daño [Tt]omado` → 0 patrones"*. Una tabla de un solo alias por campo reproduciría exactamente el bug que chaseamos.

Los 3 labels reales conocidos (de `docs/ocr-alternativas-investigacion.md:99,122`) que el parser **no** cubre:

| Campo | Label real en imagen | ¿Cubierto por el parser? |
|---|---|---|
| `Daño Causado Máx./min` | `Daño Infligido Máx.` | solo por fallback laxo `Da[ñn]o[^0-9]{0,20}` (16 chars de gap) |
| `Daño Tomado Máx./min` | `Daño Recibido Máx. / Min` | ❌ **`Recibido[^0-9]{0,10}` falla: gap de 12 chars** |
| `Daño a Torre/Partida` | `Daño a Torre 1 Partida` (valor en medio; `1`↔`I` confundido) | ❌ espera `(?:/\|por)\s*Partida` |
| `MVP` | nº en badge, layout no confirmado | ❌ sin variante `[\r\n]+` (que win-streak sí tiene, `:193`) |

**El audit devuelve una clasificación de 4 estados por campo:**

| Estado | Condición | ¿Botón? |
|---|---|---|
| `ok` | valor parseado != 0 | no |
| `ceroLegitimo` | parseado == 0 ∧ label ausente del texto OCR (la imagen no lo muestra) | no |
| `ceroEnImagen` | parseado == 0 ∧ label presente con valor `0` explícito | no |
| `fallo` | parseado == 0 ∧ label presente con valor **no-cero** | **SÍ** ← MVP, Daño Tomado |

`needsReport == audit.rows.any((r) => r.status == fallo)`. Este es exactamente el criterio pedido: "visible solo si ≥1 campo no capturó valor, salvo que el valor en la imagen sea 0, confirmado vía texto OCR crudo".

**El audit es heurístico y se auto-declara así** en el `.md` (falsos negativos posibles con OCR muy degradado). Es una herramienta de debug: sesgo hacia *más*招牌_signal es correcto.

### 4. Hogar del report builder

**No existe servicio de export/report genérico.** Hay exactamente uno: `JsonExportDataSource` / `JsonExportDataSourceImpl` (`features/upload/data/datasources/json_export_datasource.dart`, 32 líneas), registrado en GetIt como `lazySingleton` (`injection_container.dart:137`).

**Cómo escribe archivos el proyecto hoy** — un único patrón, ya probado en producción:

```dart
final directory = await getApplicationDocumentsDirectory();
final file = File('${directory.path}/$fileName');
await file.writeAsString(jsonString, encoding: utf8, flush: true);
return file.path;
```

**Cómo comparte** — `SharePlus.instance.share(ShareParams(files: [XFile(path)], ...))`, en `settings_export_bottom_sheet.dart:117` y `history_screen.dart:279`.

**Recomendación: `lib/features/parser/utils/extraction_report.dart` (puro), NO un feature `report/`.**

Razones:
- El builder solo necesita `PlayerPerformance` + `GameMode` (ambos en `parser/domain/entities/`) y `ValidationResult` (en `parser/utils/`). **Cero imports cruzados entre features.**
- `insight-architecture` exige capas domain/data/presentation *por feature*. Un `features/report/` para una función de debug de un solo archivo = 1 feature con 1 archivo, sin repositorio, sin use case, sin BLoC. over-engineering puro.
- `parser/utils/` ya es el hogar de la lógica pura del dominio de extracción (`mlbb_parser.dart`, `mlbb_validator.dart`). El audit y el builder son exactamente eso.
- **No necesita GetIt**: `StatsUploadController` se instancia en `initState` (`upload_screen.dart:63`), no por DI. Una función pura no se registra.

Para el I/O (la única parte impura): **reusar `JsonExportDataSource`**. Su `writeJsonFile` ya escribe cualquier string con utf8 y devuelve la path; el nombre es engañoso pero el cuerpo es genérico. Añadir un alias de una línea `writeTextFile` al mismo archivo evita el duplicado de 10 líneas sin romper `history_repository_impl.dart:136`.

### 5. Tests

**Layout actual** (11 archivos, 191 tests, baseline verde en `openspec/config.yaml:7`):

```
test/
├── all_tests.dart                    ← aggregator: importa y llama cada suite
├── widget_test.dart
├── core/utils/stats_parser_test.dart       (333 l. — grupos por campo)
├── core/utils/stats_validator_test.dart    (274 l. — helper _buildStats({named defaults})
├── features/stats/...                     ← RUTA legacy: el código vive en features/upload
├── features/ocr/data/datasources/ocr_image_preprocess_test.dart
├── features/ocr/data/datasources/ocr_datasource_test.dart
├── features/{navigation,settings}/...
```

**Convención de fixtures**: strings `const` multilinea inline que imitan la captura MLBB (ver `stats_parser_test.dart:279-303` y `stats_upload_controller_test.dart:8-32` — idénticos), y un helper `_buildStats({...named defaults})` para construir entidades (invocado con `oroMaxMin/danoTomadoMaxMin/danoCausadoMaxMin` espejo de los 3 campos duplicados). Nombres de grupo en español, `test()` en español.

⚠️ **Tests NO sonJAKE de `lib/`**: `test/core/utils/*` y `test/features/stats/*` están desalineados con `lib/features/parser/utils/*` y `lib/features/upload/*`. Son legacy. Para código nuevo, seguir el path de `lib/` (como ya hacen los 2 tests de OCR) — `test/features/parser/utils/extraction_report_test.dart`.

**Dónde van los tests nuevos** (y hay que registrarlos en `test/all_tests.dart` — es un aggregator manual, no se auto-descubre):

| Suite | Ubicación | Cubre |
|---|---|---|
| `extraction_report_test.dart` | `test/features/parser/utils/` | clasificación 4-estados por campo; `needsReport`; `.md` no vacío y con secciones; `getDebugReport` reusado |
| extender `stats_upload_controller_test.dart` | existente | `ocrTextFor(mode)` devuelve el texto; se limpia en `removeStats`; null tras `dispose` |

Fixtures: usar el bloque de texto crudo que el reporte producirá en QA (el `debugPrint('[OCR] ...')` de `ocr_datasource.dart:93` ya lo emite) pegado como `const` multilínea. `docs/muestra/{temporadaActual,todasLasTemporadas}.jpg` son el corpus real pero **no son OCR-eables en un test unitario** — sirven para generar el fixture, no para el test.

### 6. OpenSpec layout (modo BOTH)

`openspec/changes/` tiene solo `archive/` — **no hay change activo**; `extraction-report` es el primero, carpeta recién creada por esta fase.

```
openspec/
├── config.yaml                                  ← leido: strict_tdd:true, feature-first, 
│                                                  Dependency Rule, 191 tests verdes
├── specs/                                       ← 6 dominios: stats-parser-extraction,
│                                                  ocr-image-preprocessing, dead-code-removal,
│                                                  di-nav-consistency, docs-sync, test-suite-health
└── changes/
    ├── archive/2026-09-07-cleanup-and-parser-fixes/
    ├── archive/2026-09-27-ocr-preprocess-upscale/    ← precedente: trae exploration.md
    └── extraction-report/                      ← NUEVO (solo exploration.md por ahora)
```

Próximos archivos: `proposal.md` → `specs/extraction-diagnostics/spec.md` (dominio nuevo, bajo `changes/`, no en `specs/`) → `design.md` → `tasks.md` → `verify-report.md`. `state.yaml` lo crea el orchestrator.

**Precisión importante de reglas del proyecto** (`config.yaml:29-31`): design **DEBE** respetar la Dependency Rule (domain sin imports a data/presentation) y documentar decisiones con rationale. `strict_tdd: true` + `test_command: flutter test`.

### 7. Diálogo — AMBAS variantes

`_useAwesome` = `settings.useAwesomeSnackbar ?? true` (`upload_state_handler_mixin.dart:42`) — es un **setting de usuario real** toggleable desde Ajustes (`app_settings.dart:31`, default `true`, con su propio use case `UpdateAwesomeSnackbar` registrado en `injection_container.dart:123`). **Ambas variantes están vivas en producción; no se puede implementar solo en la default.**

Puntos de inserción exactos (ambos siguen el patrón "pop → callback" de los botones existentes):

| Variante | Método | Línea | Inserción |
|---|---|---|---|
| classic | `_buildClassicActions` | `validation_result_dialog.dart:606` | `TextButton` nuevo después de `Cerrar` (l.641) — no desplaza el layout de `Reintentar`/`Aceptar` |
| awesome | `_buildAwesomeActions` | `validation_result_dialog.dart:646` | el `Row` ya está lleno con `Expanded` ×2; añadir un `TextButton.icon` **debajo** del `Row`, no como tercer `Expanded` (rompería el layout en pantallas angostas) |

El widget necesita 1 parámetro nuevo: `bool showReport` (+ `VoidCallback? onGenerateReport`). El cálculo del flag ocurre **en el mixin** (que tiene el `uploadController`), no dentro del dialog — el dialog sigue siendo tonto, como ahora.

Firma actual a extender: `ValidationResultDialog.show({context, result, onRetry, onAccept, useAwesome})` (`:691-708`) y el mixin `showValidationDialog(validation, mode)` (`:238`).

**Punto de inserción upstream**: `showValidationDialog` (mixin `:238`) es el único punto por donde pasan los DOS call sites → un solo lugar resuelve la visibilidad del botón en ambos.

### 8. Android scoped storage — viable, sin permisos

**Confirmado por evidencia del propio repo, no por teoría:**

- `getApplicationDocumentsDirectory()` en Android mapea al **directorio interno de la app** (`/data/user/0/com.rafaelvilla.insight/app_flutter/`) vía `path_provider_android` 2.2.22. Storage interno de app: **sin permisos, sin restricción de scoped storage** (scoped storage restringe el acceso a archivos *de otras apps*; el sandbox propio siempre fue escribible sin permisos).
- **Ya se hace exactamente esto en producción**: `JsonExportDataSourceImpl.writeJsonFile` (`:13-18`) escribe JSON ahí y la función de exportar backup del Historial/Ajustes está **enlazada y usada**. Si esto no funcionara, el backup JSON ya estaría roto.
- **Sacar el archivo de la app** tampoco necesita permisos: `share_plus` levanta el share sheet y expone el archivo vía `FileProvider` del plugin. Ya usado en `settings_export_bottom_sheet.dart:117` y `history_screen.dart:279`.
- El manifest declara `READ_EXTERNAL_STORAGE`/`WRITE_EXTERNAL_STORAGE` (sin `maxSdkVersion`) — **innecesarios para este change**, ya inertes desde API 29 para el sandbox propio. No hace falta tocarlos (y borrarlos es scope creep).

**Copy-to-clipboard** ya existe en dos capas: `OcrDataSource.copyTextToClipboard` (`:152`, envuelto en `TextRecognitionFailure`) y el use case `core/usecases/copy_to_clipboard.dart`. Para "copiar el .md al portapapeles" el camino más corto es `Clipboard.setData` directo desde el handler, o reusar el use case si se quiere ir por BLoC.

## Affected Areas

- `lib/features/upload/presentation/controllers/upload_controller.dart` — persistir `ocrText` por modo (5 puntos de edición, todos de 1 línea)
- `lib/features/parser/utils/extraction_report.dart` — **NUEVO**: tabla de labels + audit 4-estados + builder del `.md` (puro)
- `lib/features/upload/presentation/widgets/validation_result_dialog.dart` — `showReport` + `onGenerateReport`; botón en `_buildClassicActions:606` y `_buildAwesomeActions:646`
- `lib/features/upload/presentation/screens/upload/widgets/upload_state_handler_mixin.dart` — calcular el flag con el audit, cablear `onGenerateReport`, escribir+compartir el archivo
- `lib/features/upload/data/datasources/json_export_datasource.dart` — (opcional) alias `writeTextFile` de 1 línea
- `test/features/parser/utils/extraction_report_test.dart` — **NUEVO**; + registro en `test/all_tests.dart`
- `test/features/stats/presentation/controllers/stats_upload_controller_test.dart` — casos de `ocrTextFor`
- `lib/features/ocr/data/datasources/ocr_datasource.dart` — **solo referencia**: el `debugPrint:93` sin commitear es parte de este change (el texto que hoy va a consola debe llegar al reporte). Decidir si se mantiene o se quita al final.

## Approaches

### 1. Tabla de labels propia + módulo puro en `parser/utils/` ← RECOMENDADA

Módulo nuevo con `fieldName → List<RegExp>` (aliases reales + aliases del parser), audit de 4 estados, y builder del `.md` como función pura. Se itera `getFieldsForVerification` para los 22 nombres.

- **Pros**: `mlbb_parser.dart` intacto; la tabla puede incluir los labels reales que el parser ignora (que es el objetivo); el audit es testeable sin regex del parser; el `.md` es un artefacto determinista y testeable; sin feature folder, sin DI, sin capas nuevas.
- **Cons**: duplica 22 labels en una tabla (mantenimiento en 2 lugares si el parser cambia); el audit es heurístico y puede fallar; ~150-200 líneas nuevas (tabla + builder) + ~40 en el diálogo.
- **Esfuerzo**: Medio

### 2. Exportar `_CompiledPatterns` y reusar los regex del parser

Hacer pública la clase y reusar las listas en el audit.

- **Pros**: cero duplicación de labels.
- **Cons**: **técnicamente incorrecto** — los patrones laços (`Da[ñn]o[^0-9]{0,20}`, `(?:M[aá]x|Max)\.?[^0-9]{0,15}`) devuelven falsos positivos de evidencia; el audit terminaría reportando `ok` donde el parser falló, que es justo el bug a cazar. Además ata el audit a una clase que el scope pide no reestructurar.
- **Esfuerzo**: Bajo (y por eso es la trampa)

### 3. Feature `lib/features/report/` con capas Clean Architecture

- **Pros**: "correcto" según `insight-architecture` si seowychara con 3 capas.
- **Cons**: 1 feature para 1 función de debug. Dominio sin entidades propias, data sin datasource real (reusa `path_provider`), presentation sin pantalla. Todo ceremonial.
- **Esfuerzo**: Medio (y ~3× el código del mismo comportamiento)

### 4. Botón solo en la variante awesome

- **Pros**: 1 punto de inserción.
- **Cons**: **roto para los usuarios con `useAwesomeSnackbar = false`** (un setting de usuario real). Aceptable solo si el usuario decide explícitamente sacrificar la variante classic.
- **Esfuerzo**: Bajo

## Recommendation

**Approach 1.** Es la única que cumple tres cosas a la vez: (a) no toca `mlbb_parser.dart` (scope respetado), (b) puede incluir los labels **reales** de la UI que el parser no reconoce — sin lo cual el reporte no puede distinguir "fallo del parser" de "el campo no está en la imagen", y (c) produce un `.md` determinista y testeable con `strict_tdd: true`.

**Ladder de ponytail aplicada**: `share_plus`/`path_provider` ya están (rung 5) → el write de archivos reusa `JsonExportDataSource` (rung 2) → el builder es una función pura sin DI (rung 6) → **cero features nuevas** (rung 1, el reject).

**Frontera de scope que hay que fijar en la proposal**: este change **NO arregla el parser**. Recolecta la evidencia. Los labels reales (`Daño Infligido`, `Daño Recibido Máx. / Min`, la variante `[\r\n]+` de MVP) se descubren con el reporte y se arreglan en un change siguiente. Si se mete el fix del parser aquí, el reporte nunca se construye y el bug sigue sin diagnosticar.

**Detalle de implementación a no olvidar**: limpiar `_ocrTexts[mode]` en `removeStats` (junto a `:184`). Sin eso, un "Reintentar" deja el texto de la captura anterior y el reporte reporta evidencia de una imagen que ya no está en pantalla — el peor fallo posible en una herramienta de diagnóstico.

## Risks

1. **El audit puede dar falsos negativos en OCR degradado** → el botón no aparece y el usuario no tiene cómo reportar. Mitigación: cuando `parsed == 0`, clasificar como `fallo` por defecto ante duda, sesgando hacia *más* señal. Y declarar la naturaleza heurística dentro del propio `.md`.
2. **La tabla de labels se duplica y se desincroniza del parser** (dos fuentes de verdad para los 22 labels). Mitigación: anclar los **nombres** a `getFieldsForVerification` (fuente única) y dejar la tabla solo con los *regex de evidencia*; documentar en el archivo que es un snapshot deliberado, no un espejo del parser.
3. **El texto OCR crudo contiene datos personales** (alias de jugador, ID de cuenta, nombre de jugador en la captura) y se persiste en memoria del controller + se escribe a disco. Mitigación: el `.md` es un artefacto de debug que el usuario comparte a mano — es aceptable *si* el reporte lo advierte explícitamente y el copy-to-clipboard es opt-in, no automático. **Decisión de producto a confirmar en la proposal.**

## Ready for Proposal

**Yes** — con una pregunta abierta para el usuario:

> ¿El `.md` debe ofrecerse con **compartir nativo** (`share_plus`, ya instalado, 1 llamada) + **copiar al portapapeles**, o solo **escribir el archivo** y que el usuario lo busque? La opción lazy es *escribir + copiar* (sin `share_plus`, sin FileProvider, ~3 líneas). La opción útil es *escribir + compartir* (reusa el patrón ya probado en Ajustes, 0 dependencias nuevas).

**No** a mergear el fix del parser en este change.
