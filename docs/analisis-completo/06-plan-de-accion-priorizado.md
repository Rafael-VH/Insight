# Plan de Acción Priorizado

Este documento define el plan de ejecución para implementar las mejoras identificadas, organizado por prioridad (P0, P1, P2, P3) con criterios de aceptación concretos para cada tarea.

---

## Cómo leer este plan

- **P0 (Crítico):** Debe implementarse antes de cualquier release. Riesgo de pérdida de datos, crash, o fallo arquitectónico grave.
- **P1 (Alto):** Debe implementarse en el siguiente sprint. Bugs funcionales o deuda estructural relevante.
- **P2 (Medio):** Mejora de mantenibilidad y experiencia de usuario.
- **P3 (Bajo):** Limpieza y cosmética.

Cada tarea incluye: descripción, archivos afectados, criterios de aceptación, y esfuerzo estimado.

---

## P0 — Crítico (Implementar primero)

### P0.1 — Corregir borrado silencioso de historial en JSON corrupto

**Descripción:** `local_storage_datasource.dart` borra TODO el historial cuando el JSON está corrupto (líneas 88, 93). Debe degradar graceful sin destruir datos del usuario.

**Archivos afectados:**
- `lib/features/upload/data/datasources/local_storage_datasource.dart`

**Criterios de aceptación:**
- [ ] Si `json.decode()` falla, el JSON original NO se elimina de SharedPreferences
- [ ] Se devuelve lista vacía `[]` sin borrar datos existentes
- [ ] Opcional: guardar copia de seguridad del JSON corrupto para recuperación manual
- [ ] Test unitario que verifique que un JSON corrupto no borra colecciones preexistentes
- [ ] Test unitario que verifique que `getAllStatsCollections()` devuelve `[]` tras corrupción pero los datos persisten en SharedPreferences

**Esfuerzo:** 1-2 días

---

### P0.2 — Agregar permisos iOS faltantes

**Descripción:** `ios/Runner/Info.plist` falta `NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription`. La app crashea al abrir cámara o galería en iOS.

**Archivos afectados:**
- `ios/Runner/Info.plist`

**Criterios de aceptación:**
- [ ] `NSCameraUsageDescription` presente con texto descriptivo en español
- [ ] `NSPhotoLibraryUsageDescription` presente con texto descriptivo en español
- [ ] App no crashea al abrir cámara en iOS (verificación en dispositivo o simulador)
- [ ] App no crashea al abrir galería en iOS

**Esfuerzo:** Medio día

---

### P0.3 — Prevenir registros duplicados por doble clic (double-tap)

**Descripción:** `DateTime.now()` devuelve milisegundos diferentes en clicks rápidos, por lo que `indexWhere` no detecta duplicados y se crean registros duplicados.

**Archivos afectados:**
- `lib/features/upload/presentation/controllers/upload_controller.dart`
- `lib/features/upload/presentation/screens/upload/upload_screen.dart`
- `lib/features/upload/data/datasources/local_storage_datasource.dart`

**Criterios de aceptación:**
- [ ] El FAB de guardar tiene debounce de al menos 500ms entre clicks
- [ ] Opcional: usar un identificador único por sesión (UUID) además del timestamp para detección de duplicados
- [ ] Test que verifique que dos guardados rápidos no crean dos registros

**Esfuerzo:** 1 día

---

### P0.4 — Agregar umbral de confianza al OCR

**Descripción:** ML Kit proporciona confianza por bloque/línea pero no se usa. Texto con baja confianza entra al parser sin filtrado.

**Archivos afectados:**
- `lib/features/ocr/data/models/ocr_result_model.dart`
- `lib/features/ocr/domain/entities/ocr_result.dart`
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

**Criterios de aceptación:**
- [ ] Bloques con confianza < 0.6 se filtran antes de construir `OcrResult`
- [ ] `OcrResult` incluye información de confianza promedio
- [ ] Test que verifique que bloques de baja confianza se excluyen

**Esfuerzo:** 1-2 días

---

## P1 — Alto (Siguiente bloque)

### P1.1 — Preprocesado de imagen mejorado (filtros)

**Descripción:** Agregar escala de grises, reducción de ruido, CLAHE y binarización adaptativa antes del upscale actual.

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

**Criterios de aceptación:**
- [ ] Función `preprocessImageForOcrAdvanced()` implementada
- [ ] Upscale bicúbico 2x se mantiene como paso final
- [ ] Fallback graceful si algún filtro falla (degrada al preprocesado actual o imagen original)
- [ ] Test que verifique que el preprocesado no falla con imágenes de diferentes tamaños

**Esfuerzo:** 2-3 días

---

### P1.2 — Umbral dinámico de upscale basado en densidad de pantalla

**Descripción:** `kOcrMinSideForUpscale = 800` es fijo. Debe calcularse dinámicamente usando `devicePixelRatio`.

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

**Criterios de aceptación:**
- [ ] Umbral calculado dinámicamente: `(800 / devicePixelRatio).round()`
- [ ] En dispositivos con pixel ratio 1.0, umbral = 800
- [ ] En dispositivos con pixel ratio 3.0, umbral ≈ 267
- [ ] Test que verifique el cálculo del umbral dinámico

**Esfuerzo:** 1 día

---

### P1.3 — Pipeline de reintentos con fallback

**Descripción:** Hasta 4 intentos con diferentes preprocesados si el resultado está vacío.

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`
- `lib/features/ocr/domain/repositories/ocr_repository.dart`

**Criterios de aceptación:**
- [ ] Intento 1: imagen original
- [ ] Intento 2: upscale 2x bicúbico
- [ ] Intento 3: upscale + binarización
- [ ] Intento 4: upscale + CLAHE + binarización
- [ ] Si todos fallan, error específico al usuario
- [ ] Test que verifique el flujo de reintentos

**Esfuerzo:** 2-3 días

---

### P1.4 — Post-procesamiento numérico (OCR Text Corrector)

**Descripción:** Corregir confusiones típicas de OCR (0↔O, 1↔I, 5↔S, 8↔B) en campos numéricos antes del parseo.

**Archivos afectados:**
- Nuevo: `lib/features/ocr/data/models/ocr_text_corrector.dart`
- `lib/features/ocr/data/datasources/ocr_datasource.dart` (integrar corrector)

**Criterios de aceptación:**
- [ ] Clase `OcrTextCorrector` con método `correctNumericFields()`
- [ ] Correcciones aplicadas solo en contexto numérico (no corromper texto alfabético)
- [ ] Test que verifique correcciones: "S9.29%" → "59.29%", "O0" → "00"

**Esfuerzo:** 1-2 días

---

### P1.5 — Eliminar estado estático mutable en StatsParser

**Descripción:** `_extractionLog` y `_rawMatches` son `static final`, no thread-safe.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (líneas 266-267, 278-280, 304-308, 654-661)

**Criterios de aceptación:**
- [ ] `_extractionLog` y `_rawMatches` son campos de instancia, no estáticos
- [ ] Cada instancia de `StatsParser` tiene su propio log y raw matches
- [ ] Test que verifique que dos parseos concurrentes no mezclan logs

**Esfuerzo:** 1 día

---

### P1.6 — Anclaje de win rate en parser

**Descripción:** Win rate captura cualquier porcentaje en el texto. Debe anclarse al contexto "Tasa de Victorias" o "Win Rate".

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (línea 17)

**Criterios de aceptación:**
- [ ] Patrón de win rate anclado a contexto específico
- [ ] Test con texto que incluya "Participación en Equipo: 75.50%" y "Tasa de Victorias: 59.29%" → solo captura 59.29%

**Esfuerzo:** 1 día

---

### P1.7 — Desacoplar UploadBloc de HistoryBloc

**Descripción:** `UploadBloc` depende directamente de `HistoryBloc` (presentation→presentation), violando Clean Architecture.

**Archivos afectados:**
- `lib/features/upload/presentation/bloc/upload_bloc.dart`

**Criterios de aceptación:**
- [ ] `UploadBloc` no importa `HistoryBloc`
- [ ] Notificación de "colección guardada" se hace vía evento o callback
- [ ] `MainScreen` o coordinator escucha y notifica a `HistoryBloc`

**Esfuerzo:** 1-2 días

---

### P1.8 — Implementar rutas nombradas (GoRouter)

**Descripción:** No hay rutas nombradas, imposible deep linking o navegación programática.

**Archivos afectados:**
- `lib/main.dart`
- `lib/features/navigation/`

**Criterios de aceptación:**
- [ ] Rutas: `/`, `/inicio`, `/upload`, `/historial`, `/configuracion`, `/detalle/:id`
- [ ] Navegación programática posible desde cualquier punto
- [ ] Deep linking funcional (opcional, para futuro)

**Esfuerzo:** 2-3 días

---

### P1.9 — Feedback granular de OCR

**Descripción:** Solo estado "Procesando...". Necesita estados intermedios por etapa.

**Archivos afectados:**
- `lib/features/ocr/presentation/bloc/ocr_bloc.dart`
- `lib/features/ocr/presentation/bloc/ocr_state.dart`
- `lib/features/ocr/presentation/bloc/ocr_event.dart`

**Criterios de aceptación:**
- [ ] Estados: `OcrPickingImage`, `OcrPreprocessing`, `OcrRecognizing`, `OcrParsing`
- [ ] UI muestra etapa actual con texto descriptivo
- [ ] Barra de progreso opcional (porcentage estimado)

**Esfuerzo:** 2-3 días

---

### P1.10 — Internacionalización (i18n)

**Descripción:** Todo el texto está hardcodeado en español. `intl` está declarado pero no usado.

**Archivos afectados:**
- `pubspec.yaml` (agregar `flutter_localizations`)
- Todos los archivos con strings de UI

**Criterios de aceptación:**
- [ ] Archivos `.arb` para español y inglés
- [ ] Cambio de idioma en tiempo real sin reiniciar app
- [ ] Al menos las pantallas principales traducidas

**Esfuerzo:** 3-5 días

---

## P2 — Medio (Mantenibilidad)

### P2.1 — Corregir O(n²) en import batch

**Descripción:** `saveCollectionsBatch` hace lecturas repetidas dentro del bucle.

**Archivos afectados:**
- `lib/features/history/data/repositories/history_repository_impl.dart` (líneas 198-228)

**Criterios de aceptación:**
- [ ] `existingTimestamps` cargado una sola vez antes del bucle
- [ ] Complejidad O(N) en lugar de O(N²)
- [ ] Test de rendimiento con 100+ colecciones

**Esfuerzo:** 1 día

---

### P2.2 — Detección robusta de modo de juego

**Descripción:** `contains()` simple falla si OCR lee mal palabras clave.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (método `_detectGameMode`)

**Criterios de aceptación:**
- [ ] Expresiones regulares con tolerancia a errores de OCR
- [ ] Test con texto OCR ruidoso que aún detecte el modo correctamente

**Esfuerzo:** 1-2 días

---

### P2.3 — Eliminar código muerto

| Archivo | Acción |
|---------|--------|
| `lib/core/injection/*_injection.dart` (7 archivos, 0 bytes) | Eliminar |
| `lib/features/*/feature.dart` (7 barriles vacíos) | Eliminar o documentar |
| `lib/features/settings/presentation/screens/settings_screen.dart:_SettingsHeroCard` | Eliminar |

**Esfuerzo:** Medio día

---

### P2.4 — Validación cruzada de campos en parser

**Descripción:** Verificar coherencia entre campos (ej. si totalGames=0, ningún otro campo > 0).

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_validator.dart`

**Criterios de aceptación:**
- [ ] Validación de coherencia post-parseo
- [ ] Test que verifique detección de campos incoherentes

**Esfuerzo:** 1-2 días

---

### P2.5 — Mejorar estados vacíos y accesibilidad

**Descripción:** Agregar `Semantics`, verificar contraste WCAG AA, estados vacíos con ilustraciones.

**Archivos afectados:**
- Todos los archivos de UI en `lib/features/*/presentation/`

**Criterios de aceptación:**
- [ ] Etiquetas `Semantics` en widgets clave (botones, tarjetas, listas)
- [ ] Contraste verificado en temas claro y oscuro (WCAG AA)
- [ ] Estados vacíos con acciones sugeridas claras

**Esfuerzo:** 3-5 días

---

### P2.6 — Reemplazar IndexedStack por navegación individual

**Descripción:** `IndexedStack` mantiene 3 pantallas en memoria simultáneamente.

**Archivos afectados:**
- `lib/features/navigation/presentation/screens/main_screen.dart`

**Criterios de aceptación:**
- [ ] Solo la pantalla activa está montada
- [ ] Transiciones suaves entre pestañas
- [ ] No hay fugas de memoria al cambiar de pestaña

**Esfuerzo:** 2-3 días

---

## P3 — Bajo (Limpieza y cosmética)

### P3.1 — Eliminar `print()` para diagnóstico

**Descripción:** `print()` en `mlbb_parser.dart:624` no es apropiado para producción.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart`

**Esfuerzo:** Medio día

---

### P3.2 — Eliminar campos duplicados en PlayerPerformance

**Descripción:** `oroMaxMin`, `danoTomadoMaxMin`, `danoCausadoMaxMin` duplican `maxGold`, `maxDamageTaken`, `maxDamageDealt`.

**Archivos afectados:**
- `lib/features/parser/domain/entities/player_performance.dart`

**Esfuerzo:** 1 día

---

### P3.3 — Corregir nombres inconsistentes de archivos

| Archivo actual | Nombre correcto | Razón |
|---------------|----------------|-------|
| `game_session_model.dart` | `stats_collection_model.dart` | Clase es `StatsCollectionModel` |
| `upload_mode.dart` | `upload_type.dart` | Enum es `StatsUploadType` |
| `save_game_session.dart` | `save_stats_collection.dart` | Clase es `SaveStatsCollection` |

**Esfuerzo:** Medio día

---

### P3.4 — Agregar CI mínimo (GitHub Actions)

**Descripción:** Workflow que ejecute `flutter analyze` y `flutter test` en cada PR.

**Archivos afectados:**
- `.github/workflows/ci.yml` (nuevo)

**Esfuerzo:** 1 día

---

### P3.5 — Agregar LICENSE

**Descripción:** El README declara MIT pero no existe archivo LICENSE.

**Archivos afectados:**
- `LICENSE` (nuevo)

**Esfuerzo:** Medio día

---

## Resumen de esfuerzo total por prioridad

| Prioridad | Tareas | Esfuerzo estimado |
|-----------|--------|-------------------|
| P0 | 4 tareas | 4-5 días |
| P1 | 10 tareas | 14-21 días |
| P2 | 6 tareas | 9-15 días |
| P3 | 6 tareas | 4-6 días |
| **Total** | **26 tareas** | **31-47 días** |

---

## Orden recomendado de ejecución

### Semana 1: Estabilización crítica (P0)
1. P0.1 — Corregir borrado silencioso de historial
2. P0.2 — Permisos iOS
3. P0.3 — Prevenir duplicados double-tap
4. P0.4 — Umbral de confianza OCR

### Semana 2-3: OCR y parser (P1)
5. P1.1 — Preprocesado con filtros
6. P1.2 — Umbral dinámico
7. P1.3 — Reintentos con fallback
8. P1.4 — Corrector numérico OCR
9. P1.5 — Estado estático StatsParser
10. P1.6 — Anclaje win rate

### Semana 4: Arquitectura y navegación (P1)
11. P1.7 — Desacoplar UploadBloc de HistoryBloc
12. P1.8 — Rutas nombradas
13. P1.9 — Feedback granular OCR
14. P1.10 — Internacionalización

### Semana 5-6: Mantenibilidad y UI (P2 + P3)
15. P2.1 — O(n²) import batch
16. P2.2 — Detección modo robusta
17. P2.3 — Código muerto
18. P2.4 — Validación cruzada
19. P2.5 — Accesibilidad y estados vacíos
20. P2.6 — IndexedStack → navegación individual
21. P3.1-P3.5 — Limpieza, CI, LICENSE

---

## Métricas de éxito post-implementación

| Métrica | Antes | Objetivo después |
|---------|-------|------------------|
| Tests pasando | 191/191 | 191+/191+ (sin regresiones) |
| Análisis estático | 11 infos, 0 errores | 0 infos, 0 errores |
| Tasa de éxito OCR | No medida | > 95% |
| Campos extraídos correctamente | No medido | > 90% |
| Pérdida de datos por JSON corrupto | Riesgo real | 0 incidentes |
| Crash iOS por permisos | Garantizado | 0 crash |

---

*Fin del plan de acción. Para implementar, comenzar por las tareas P0 en orden y verificar cada criterio de aceptación antes de pasar a la siguiente prioridad.*
