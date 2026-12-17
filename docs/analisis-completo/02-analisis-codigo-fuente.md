# Análisis Detallado de Código Fuente

Este documento detalla el análisis capa por capa y feature por feature del proyecto Insight, identificando fortalezas, debilidades, problemas de arquitectura y oportunidades de optimización.

---

## 1. Arquitectura general

### Patrón detectado: Clean Architecture feature-first

```
lib/
├── main.dart                          # Entry point, DI initialization
├── core/
│   ├── injection/
│   │   └── injection_container.dart   # GetIt DI container (monolítico)
│   ├── errors/
│   │   └── app_failures.dart          # Clases Failure
│   ├── presentation/
│   │   └── splash/
│   │       └── splash_screen.dart
│   ├── services/
│   │   └── dialog_service.dart        # ⚠️ Importa de features (inversión de dependencia)
│   └── usecases/
│       ├── base_usecase.dart          # UseCase abstracto + ImageSourceParams
│       └── copy_to_clipboard.dart     # ⚠️ Importa OcrRepository (acoplamiento OCR en core)
└── features/
    ├── ocr/                           # Reconocimiento de texto con ML Kit
    ├── parser/                        # Parser MLBB + validador
    ├── upload/                        # Flujo de carga post-OCR
    ├── history/                       # Historial de sesiones
    ├── navigation/                    # BLoC de navegación
    ├── settings/                      # Configuración y tema
    └── insights/                      # Detalle de sesión
```

### Regla de dependencia violada

**Problema:** `core` depende de `features`, invirtiendo la regla de Clean Architecture donde `core` no debe saber nada de las features.

Archivos problemáticos:
- `lib/core/services/dialog_service.dart:3` → importa `features/insights/presentation/widgets/session_confirm_dialog.dart`
- `lib/core/usecases/copy_to_clipboard.dart:4` → importa `features/ocr/domain/repositories/ocr_repository.dart`

**Impacto:** `core` no es realmente independiente; no se puede reutilizar en otro proyecto sin arrastrar dependencias de features específicas.

---

## 2. Análisis por feature

### 2.1 OCR (features/ocr)

#### Capa de datos (data)

**ocr_datasource.dart** (155 líneas)
- `shouldUpscaleForOcr()` — Función pura, decidor de upscale basado en lado corto < 800px
- `preprocessImageForOcr()` — Función pura, decode → bakeOrientation → copyResize bicúbico → encodePNG
- `OcrDataSourceImpl.recognizeText()` — Lee archivo, preprocesa, llama a `textRecognizer.processImage()`, limpia temp file en `finally`
- `pickImage()` — Usa `image_picker` con `imageQuality: 100`

**Fortalezas:**
- Preprocesado con upscale bicúbico (mejora OCR en imágenes pequeñas)
- Corrección de orientación EXIF antes de redimensionar
- Manejo graceful: si falla el preprocesado, degrada a imagen original
- Limpieza de archivos temporales en bloque `finally`

**Debilidades:**
- Umbral fijo de 800px sin considerar densidad de pantalla del dispositivo
- No hay filtros de contraste, binarización o nitidez antes del OCR
- No hay reintentos si el reconocimiento devuelve texto vacío
- No se evalúa el umbral de confianza de ML Kit por bloque/línea
- `Clipboard.setData` envuelto en `TextRecognitionFailure` (clase de failure incorrecta para portapapeles)

#### Capa de dominio (domain)

**ocr_repository.dart** — Contrato abstracto limpio con `Either<Failure, T>`. Correcto.

**ocr_result.dart, text_block.dart, text_line.dart, ocr_image_source.dart** — Entidades simples. `TextBlock` y `TextLine` importan `dart:ui` (por `Rect`), lo cual es una fuga de framework en dominio (problema menor, `Rect` es de `dart:ui` pero es un tipo de datos puro).

**recognize_image_text.dart** — UseCase limpio. Llama a `repository.pickImage()` luego `repository.recognizeText()`.

#### Capa de presentación (presentation)

**ocr_bloc.dart** (42 líneas) — Muy delgado. 3 eventos: `ProcessImageEvent`, `CopyTextEvent`, `ResetStateEvent`. Estados: `OcrInitial`, `OcrLoading`, `OcrSuccess`, `OcrError`, `TextCopied`.

**Debilidad:** No hay estados para progreso granular (preprocesando, reconociendo, parseando). Todo va como un solo `OcrLoading`.

---

### 2.2 Parser MLBB (features/parser)

**mlbb_parser.dart** (669 líneas) — Archivo monolítico con:

- `_CompiledPatterns` — 20+ listas de `RegExp` estáticos para cada campo (winRate, totalGames, mvp, kda, teamFight, goldPerMin, heroDamagePerMin, deathsPerGame, towerDamage, achievements, max stats, etc.)
- `StatsParser` — Clase con **estado estático mutable** (`_extractionLog`, `_rawMatches` como `static final`)
- `parseFromText()` / `parseStatsWithDiagnostics()` — Extrae todos los campos usando patrones regex

**Problemas críticos:**

1. **Estado estático mutable** (líneas 266-267): `_extractionLog` y `_rawMatches` son `static final`, compartidos entre todas las instancias. No es thread-safe. Si dos parseos ocurren concurrentemente (ej. dos modos en paralelo), los logs y raw matches se mezclan.

2. **Win rate sin anclaje** (línea 17): `RegExp(r'(\d{1,2}\.\d{2})\s*%')` captura CUALQUIER porcentaje en el texto, incluyendo "Participación en Equipo" u otros porcentajes no relacionados con la tasa de victorias. El auditor previo ya señaló esto.

3. **Sin validación cruzada de campos:** No hay verificación de que el KDA sea coherente con kills/deaths/assists individuales.

4. **Detección de modo por palabras clave** (línea 599): Simple `contains()` en lowercase. Si el OCR lee "clasificatoria" mal (ej. "clas1ficatoria"), falla silenciosamente y usa `GameMode.total`.

5. **Logs con `print()`** (línea 624): En producción, `print()` no debe usarse para diagnóstico. Debería usarse un logger estructurado.

6. **Campos duplicados:** `oroMaxMin`, `danoTomadoMaxMin`, `danoCausadoMaxMin` duplican `maxGold`, `maxDamageTaken`, `maxDamageDealt`.

---

### 2.3 Parser Validator (features/parser/utils/mlbb_validator.dart)

**mlbb_validator.dart** (265 líneas) — `StatsValidator.validate()`:

- Valida campos críticos: totalGames, winRate, mvpCount
- Valida campos importantes: kda, teamFightParticipation, goldPerMin, heroDamagePerMin, deathsPerGame, towerDamagePerGame
- Valida logros opcionales (13 campos)

**Problemas:**
- `winRate == 0.0` se considera "missing", pero 0% es un win rate válido técnicamente (aunque improbable). No hay distinción entre "no extraído" y "valor real 0".
- Los campos de logros siempre cuentan como válidos incluso cuando son 0, lo que infla el porcentaje de completitud.
- No hay validación de coherencia entre campos (ej. si totalGames es 0, ningún otro campo debería tener valor > 0).

---

### 2.4 Upload (features/upload)

**upload_bloc.dart** (56 líneas) — Responsabilidad: guardar una colección post-OCR y notificar a HistoryBloc.

**Problema arquitectónico crítico:**
```dart
final HistoryBloc historyBloc;  // Línea 15
// ...
historyBloc.add(LoadAllStatsCollectionsEvent());  // Línea 49
```
`UploadBloc` depende directamente de `HistoryBloc` (presentation→presentation). Esto viola los límites de Clean Architecture y dificulta testing y reutilización.

**upload_controller.dart** (277 líneas) — `ChangeNotifier` que gestiona estado por modo de juego:

- `_currentProcessingMode` / `_lastProcessedMode` — Problema de carrera: si se procesan dos modos concurrentemente, el modo actual se sobrescribe.
- `startProcessing()` — No hay bloqueo para evitar procesamiento doble del mismo modo.
- `createCollection()` (línea 198) — Crea `StatsCollection` con `createdAt: DateTime.now()`. Si se toca guardar dos veces rápido, se crean dos registros con timestamps casi idénticos pero no iguales → duplicados no detectados por `indexWhere` (compara milisegundos exactos).

**Problema P0 de duplicados:** Double-tap en el FAB de guardar crea dos registros porque `DateTime.now()` devuelve valores diferentes en milisegundos, por lo que `indexWhere` no encuentra duplicado exacto.

---

### 2.5 History (features/history)

**history_bloc.dart** (213 líneas) — Maneja carga, eliminación, renombrado, export/import.

**history_repository_impl.dart** (233 líneas) — Delegado a `LocalStorageDataSource` y `JsonExportDataSource`.

**Problema P0 de integridad de datos** (`local_storage_datasource.dart:88,93`):
```dart
try {
  decoded = json.decode(jsonString);
} catch (e) {
  await sharedPreferences.remove(_collectionsKey);  // BORRA TODO
  return [];
}
```
Si el JSON está corrupto, borra TODA la historia del usuario sin avisar.

**Problema O(n²)** (`history_repository_impl.dart:203-221`): `saveCollectionsBatch` llama a `getAllStatsCollections()` dentro del bucle (una vez antes del bucle, pero `saveStatsCollection` internamente llama a `getAllStatsCollections()` de nuevo en `local_storage_datasource.dart:31`). Para N elementos, es O(N²) lecturas/escrituras.

---

### 2.6 Settings (features/settings)

**settings_bloc.dart** (93 líneas) — Maneja 9 tipos de eventos de configuración.

**Problemas:**
- 9 use cases separados para 9 configuraciones simples. Sobre-ingeniería.
- `SettingsBloc` mantiene `_currentSettings` en memoria además del estado emitido. Duplicación de estado.
- `_saveAndEmit()` guarda en repositorio y actualiza memoria, pero si falla el guardado, el estado no se actualiza (correcto), pero no hay retry.

**settings_screen.dart** (156 líneas) — Pantalla básica con `SettingsContent`. Tiene `_SettingsHeroCard` no utilizado (marcado con `// ignore: unused_element`).

---

### 2.7 Navigation (features/navigation)

**navigation_bloc.dart** (100 líneas) — Maneja historial de índices (máximo 10), badges, navegación atrás.

**main_screen.dart** (184 líneas) — `IndexedStack` con 3 pantallas. Todas las páginas se instancian en `_initializeNavigationIndex()` y se mantienen en memoria.

**Problemas:**
- `IndexedStack` mantiene las 3 pantallas vivas simultáneamente (mayor consumo de memoria).
- No hay rutas nombradas; navegación solo por índice.
- `HistoryBloc` se inyecta via `BlocProvider.value` en HistoryScreen y SettingsScreen (líneas 65, 78) — acopla main.dart con detalles de features.

---

### 2.8 Core

**injection_container.dart** (204 líneas) — GetIt container monolítico con ~30 registros.

**Problemas:**
- 7 archivos `*_injection.dart` vacíos (0 bytes) mencionados en auditoría previa — código muerto.
- `core` importa de `features` (violación de dependencia).
- `TextRecognizer` se registra como `LazySingleton` — si falla la inicialización de ML Kit, toda la app falla en `init()`.

**dialog_service.dart** (262 líneas) — Servicio unificado para diálogos y snackbars. Bien estructurado pero importa de `features/insights` (violación de core→features).

---

### 2.9 Insights (features/insights)

**session_detail_screen.dart** — Pantalla de detalle de sesión con tabs por modo de juego.

**Problemas:**
- `_activeStat` (línea 22) puede lanzar `RangeError` si `_stats` está vacío (aunque hay un check en la línea 29, el getter no está protegido).
- Usa `intl` para formateo de fecha pero no hay i18n completo de strings de UI.

---

## 3. Resumen de problemas por severidad

### Críticas (P0)

| # | Problema | Ubicación | Impacto |
|---|----------|-----------|---------|
| 1 | Borrado silencioso de historial en JSON corrupto | `local_storage_datasource.dart:88,93` | Pérdida total de datos del usuario |
| 2 | Permisos iOS faltantes (cámara/galería) | `ios/Runner/Info.plist` | Crash garantizado en iOS |
| 3 | Double-tap crea registros duplicados | `upload_controller.dart` + `local_storage_datasource.dart` | Duplicación de datos |
| 4 | `UploadBloc` depende de `HistoryBloc` | `upload_bloc.dart:15` | Violación de Clean Architecture |

### Altas (P1)

| # | Problema | Ubicación | Impacto |
|---|----------|-----------|---------|
| 5 | Estado estático mutable en StatsParser | `mlbb_parser.dart:266-267` | No thread-safe, bugs concurrency |
| 6 | Win rate sin anclaje de campo | `mlbb_parser.dart:17` | Captura porcentajes incorrectos |
| 7 | `core` depende de `features` | `dialog_service.dart`, `copy_to_clipboard.dart` | Acoplamiento arquitectónico |
| 8 | No hay retry ni umbral de confianza OCR | `ocr_datasource.dart` | Reconocimiento frágil |
| 9 | `IndexedStack` mantiene 3 pantallas en memoria | `main_screen.dart` | Consumo de RAM innecesario |

### Medias (P2)

| # | Problema | Ubicación | Impacto |
|---|----------|-----------|---------|
| 10 | 7 barriles feature.dart vacíos | `features/*/` | Código muerto |
| 11 | 7 archivos injection.dart vacíos | `core/injection/` | Código muerto |
| 12 | Sin i18n/l10n | Todo `lib/` | No preparada para otros idiomas |
| 13 | Campos duplicados en PlayerPerformance | `player_performance.dart` | Confusión de mantenimiento |
| 14 | `print()` para diagnóstico | `mlbb_parser.dart:624` | No apropiado para producción |

### Bajas (P3)

| # | Problema | Ubicación | Impacto |
|---|----------|-----------|---------|
| 15 | `_SettingsHeroCard` no usado | `settings_screen.dart:78` | Código muerto |
| 16 | `pubspec.lock` sin commitear | Raíz | Inconsistencia de dependencias |
| 17 | Falta `LICENSE` | Raíz | Problema legal menor |

---

*Fin del análisis de código fuente. Continúe con `03-ocr-reconocimiento-texto.md` para el análisis profundo de OCR.*
