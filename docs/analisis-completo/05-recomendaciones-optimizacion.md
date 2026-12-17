# Recomendaciones de Optimización

Este documento detalla todas las recomendaciones técnicas para optimizar el código existente, mejorar el reconocimiento OCR, y corregir problemas de interfaz y navegación. Está organizado por área de impacto.

---

## 1. Optimización de OCR (Reconocimiento de Texto)

### 1.1 Preprocesado de imagen mejorado

**Estado actual:** Solo upscale bicúbico 2x cuando el lado corto < 800px, sin filtros de mejora.

**Recomendación:** Implementar un pipeline de preprocesado con múltiples filtros:

```
Imagen original → Escala de grises → Reducción de ruido → CLAHE → Binarización adaptativa → Upscale 2x → ML Kit
```

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

**Filtros sugeridos (usando el paquete `image` ya declarado como dependencia):**

| Filtro | Propósito | Implementación |
|--------|-----------|----------------|
| Escala de grises | Eliminar color irrelevante | `grayscale()` del paquete `image` |
| Reducción de ruido | Eliminar puntos salpicados | `gaussianBlur()` o `medianFilter()` |
| CLAHE | Mejorar contraste local | Algoritmo custom sobre canales LAB |
| Binarización | Texto nítido blanco/negro | Umbral de Otsu adaptativo |
| Unsharp mask | Nitidez de bordes de texto | `copyConvolve()` con kernel de realce |

**Código de ejemplo (estructura):**

```dart
Uint8List preprocessImageForOcrAdvanced(Uint8List bytes) {
  final image = decodeImage(bytes);
  if (image == null) return bytes;

  final grayscale = Grayscale().apply(image);
  final denoised = GaussianBlur().apply(grayscale);
  final contrast = applyClahe(denoised);
  final binarized = applyOtsuThreshold(contrast);
  final upscaled = copyResize(
    binarized,
    width: binarized.width * 2,
    height: binarized.height * 2,
    interpolation: Interpolation.cubic,
  );
  return encodePng(upscaled);
}
```

### 1.2 Umbral dinámico de upscale

**Problema:** `kOcrMinSideForUpscale = 800` es fijo para todos los dispositivos.

**Recomendación:** Calcular dinámicamente basado en `devicePixelRatio`:

```dart
final double pixelRatio = PlatformDispatcher.instance.view.devicePixelRatio;
final int dynamicThreshold = (800 / pixelRatio).round();
bool shouldUpscale(int width, int height) =>
    width > 0 && height > 0 &&
    (width < dynamicThreshold || height < dynamicThreshold);
```

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

### 1.3 Pipeline de reintentos con fallback

**Problema:** Una sola pasada de `processImage()`. Si falla, no hay segunda oportunidad.

**Recomendación:** Implementar hasta 4 intentos con diferentes preprocesados:

1. Intento 1: Imagen original sin preprocesado
2. Intento 2: Upscale 2x bicúbico (actual)
3. Intento 3: Upscale + binarización
4. Intento 4: Upscale + CLAHE + binarización

Si después de 4 intentos el texto está vacío, mostrar error específico al usuario.

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`
- `lib/features/ocr/domain/repositories/ocr_repository.dart`

### 1.4 Umbral de confianza de ML Kit

**Problema:** No se usa la información de confianza de ML Kit por bloque/línea.

**Recomendación:** Filtrar bloques con confianza baja (ej. < 0.6) antes de construir el texto completo. Esto evita que texto basura entre al parser.

**Archivos afectados:**
- `lib/features/ocr/data/models/ocr_result_model.dart`
- `lib/features/ocr/domain/entities/ocr_result.dart`

### 1.5 Post-procesamiento numérico (OCR Text Corrector)

**Problema:** Confusiones típicas de OCR no corregidas:
- `0` ↔ `O`, `1` ↔ `I`/`l`, `5` ↔ `S`, `8` ↔ `B`, `6` ↔ `G`

**Recomendación:** Crear una clase `OcrTextCorrector` que aplique correcciones específicas en campos numéricos antes del parseo:

```dart
class OcrTextCorrector {
  static String correctNumericFields(String text) {
    // Aplicar correcciones solo en contexto numérico
    // Ejemplo: "59.29%" → si OCR leyó "S9.29%", corregir S→5
    return text
        .replaceAll(RegExp(r'(?<=\d)O(?=\d)'), '0')
        .replaceAll(RegExp(r'(?<=\d)I(?=\d)'), '1')
        .replaceAll(RegExp(r'(?<=\d)S(?=\d)'), '5');
  }
}
```

**Archivos afectados:** Nuevo archivo `lib/features/ocr/data/models/ocr_text_corrector.dart`

### 1.6 Corrección de clase de failure en portapapeles

**Problema:** `copyTextToClipboard()` usa `TextRecognitionFailure` para errores de portapapeles.

**Recomendación:** Crear `ClipboardFailure` o usar `Failure` genérico.

**Archivos afectados:**
- `lib/core/errors/app_failures.dart`
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

---

## 2. Optimización del Parser MLBB

### 2.1 Eliminar estado estático mutable

**Problema:** `_extractionLog` y `_rawMatches` son `static final` en `StatsParser`, no thread-safe.

**Recomendación:** Convertirlos en campos de instancia, no estáticos. Cada instancia de parseo debe tener su propio log y raw matches.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (líneas 266-267, 278-280, 304-308, 654-661)

### 2.2 Anclaje de win rate

**Problema:** `RegExp(r'(\d{1,2}\.\d{2})\s*%')` captura CUALQUIER porcentaje, incluyendo "Participación en Equipo".

**Recomendación:** Anclar el patrón al contexto de "Tasa de Victorias" o "Win Rate":

```dart
RegExp(r'(?:Tasa\s*(?:de\s*)?Victorias?|Win\s*Rate)\s*[:\s]*(\d{1,2}\.\d{1,2})\s*%', caseSensitive: false)
```

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (línea 17)

### 2.3 Detección de modo de juego robusta

**Problema:** `contains()` simple en lowercase falla si OCR lee mal la palabra clave.

**Recomendación:** Usar expresiones regulares con tolerancia a errores de OCR, o puntuación por similitud:

```dart
// Ejemplo: buscar "clasificatoria" con tolerancia a caracteres confundidos
RegExp(r'clas[a-z]{0,2}ific[a-z]{0,2}tor[a-z]{0,2}a', caseSensitive: false)
```

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (método `_detectGameMode`, líneas 599-618)

### 2.4 Validación cruzada de campos

**Problema:** No hay verificación de coherencia entre campos (ej. KDA vs kills/deaths/assists).

**Recomendación:** Agregar validación post-parseo que verifique:
- Si `totalGames == 0`, ningún otro campo debería tener valor > 0
- Si `winRate > 100` o `< 0`, marcar como inválido
- Coherencia entre kills, deaths, assists y KDA

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_validator.dart`

### 2.5 Eliminar `print()` para diagnóstico

**Problema:** `print()` en línea 624 no es apropiado para producción.

**Recomendación:** Usar un logger estructurado o devolver los logs vía `ParseResult.extractionLog` en lugar de imprimir a consola.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (línea 624)

### 2.6 Campos duplicados en PlayerPerformance

**Problema:** `oroMaxMin`, `danoTomadoMaxMin`, `danoCausadoMaxMin` duplican `maxGold`, `maxDamageTaken`, `maxDamageDealt`.

**Recomendación:** Eliminar los campos duplicados y mantener solo los nombres en inglés (o español, pero no ambos).

**Archivos afectados:**
- `lib/features/parser/domain/entities/player_performance.dart`

---

## 3. Optimización de Persistencia (History/Upload)

### 3.1 Corregir borrado silencioso de historial

**Problema P0 Crítico:** `local_storage_datasource.dart:88,93` borra TODO el historial si el JSON está corrupto.

**Recomendación:** En lugar de borrar, degradar graceful:
1. Intentar parsear el JSON
2. Si falla, guardar una copia de seguridad del JSON corrupto y devolver lista vacía SIN borrar
3. Mostrar aviso al usuario de que el historial podría estar dañado

```dart
} catch (e) {
  // No borrar: guardar copia de seguridad y devolver []
  await _saveCorruptBackup(jsonString);
  return [];
}
```

**Archivos afectados:**
- `lib/features/upload/data/datasources/local_storage_datasource.dart`

### 3.2 Guardado atómico

**Problema:** No hay escritura atómica. Si la app se cierra durante escritura, el JSON puede corromperse.

**Recomendación:** Escribir a archivo temporal y renombrar (o usar transacción de SharedPreferences si estuviera disponible). Como SharedPreferences no soporta transacciones, usar copia de seguridad antes de escribir.

**Archivos afectados:**
- `lib/features/upload/data/datasources/local_storage_datasource.dart`

### 3.3 Eliminar O(n²) en import batch

**Problema:** `saveCollectionsBatch` llama a `getAllStatsCollections()` internamente en cada iteración vía `saveStatsCollection`.

**Recomendación:** Cargar existentes una sola vez antes del bucle y mantener en memoria:

```dart
final existing = await localDataSource.getAllStatsCollections();
final existingTimestamps = existing.map((c) => c.createdAt.millisecondsSinceEpoch).toSet();
for (final collection in collections) {
  if (!existingTimestamps.contains(collection.createdAt.millisecondsSinceEpoch)) {
    await localDataSource.saveStatsCollection(collection);
    existingTimestamps.add(collection.createdAt.millisecondsSinceEpoch);
  }
}
```

**Archivos afectados:**
- `lib/features/history/data/repositories/history_repository_impl.dart` (líneas 198-228)

### 3.4 Prevenir duplicados por double-tap

**Problema:** `DateTime.now()` devuelve valores diferentes en milisegundos, por lo que `indexWhere` no detecta duplicados si se toca guardar dos veces rápido.

**Recomendación:** Agregar debounce en el FAB de guardar (mínimo 500ms entre guards) o usar un identificador único por sesión en lugar de solo timestamp.

**Archivos afectados:**
- `lib/features/upload/presentation/controllers/upload_controller.dart`
- `lib/features/upload/presentation/screens/upload/upload_screen.dart`

---

## 4. Optimización de Arquitectura y Código

### 4.1 Eliminar inversión de dependencia (core → features)

**Problema:** `core` importa de `features`, violando Clean Architecture.

**Archivos afectados:**
- `lib/core/services/dialog_service.dart:3` → importa `features/insights/presentation/widgets/session_confirm_dialog.dart`
- `lib/core/usecases/copy_to_clipboard.dart:4` → importa `features/ocr/domain/repositories/ocr_repository.dart`
- `lib/core/usecases/base_usecase.dart:3` → importa `features/ocr/domain/entities/ocr_image_source.dart`
- `lib/core/presentation/splash/splash_screen.dart` → importa `features/navigation/presentation/screens/main_screen.dart`

**Recomendación:**
1. Mover `dialog_service.dart` a una feature correspondiente o crear `core/services` sin dependencias de features
2. Mover `CopyToClipboard` al dominio de OCR (donde pertenece)
3. Mover `ImageSourceParams` al dominio de OCR
4. `SplashScreen` no debería importar `MainScreen` directamente; usar una ruta nombrada o callback

### 4.2 Desacoplar UploadBloc de HistoryBloc

**Problema:** `UploadBloc` depende directamente de `HistoryBloc` (presentation→presentation).

**Recomendación:** Usar un evento o callback en lugar de dependencia directa. `UploadBloc` debe emitir un evento de "colección guardada" y `MainScreen` o un coordinator escucha y notifica a `HistoryBloc`.

**Archivos afectados:**
- `lib/features/upload/presentation/bloc/upload_bloc.dart`

### 4.3 Eliminar código muerto

| Archivo | Problema | Acción |
|---------|----------|--------|
| `lib/core/injection/*_injection.dart` (7 archivos, 0 bytes) | Vacíos | Eliminar |
| `lib/features/*/feature.dart` (7 barriles) | Sin consumidor | Eliminar o documentar |
| `lib/features/settings/presentation/screens/settings_screen.dart:_SettingsHeroCard` | No usado | Eliminar |
| `lib/core/services/dialog_service.dart` → imports de features/insights | Acoplamiento innecesario | Revisar |

### 4.4 Eliminar estado estático en StatsParser

**Problema:** `_extractionLog` y `_rawMatches` son `static final`.

**Recomendación:** Convertir a campos de instancia.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart`

---

## 5. Optimización de UI y Navegación

### 5.1 Implementar rutas nombradas

**Problema:** No hay rutas nombradas; imposible deep linking.

**Recomendación:** Implementar `GoRouter` o `onGenerateRoute` con rutas como:
- `/` → Splash
- `/inicio` → UploadHomeScreen
- `/upload` → UploadScreen
- `/historial` → HistoryScreen
- `/configuracion` → SettingsScreen
- `/detalle/:sessionId` → SessionDetailScreen

**Archivos afectados:**
- `lib/main.dart`
- `lib/features/navigation/`

### 5.2 Feedback granular de OCR

**Problema:** Solo estado "Procesando..." sin progreso.

**Recomendación:** Agregar estados intermedios en OcrBloc:
```
OcrInitial → OcrPickingImage → OcrPreprocessing → OcrRecognizing → OcrParsing → OcrSuccess/OcrError
```

**Archivos afectados:**
- `lib/features/ocr/presentation/bloc/ocr_bloc.dart`
- `lib/features/ocr/presentation/bloc/ocr_state.dart`
- `lib/features/ocr/presentation/bloc/ocr_event.dart`

### 5.3 Reemplazar IndexedStack

**Problema:** Mantiene 3 pantallas en memoria simultáneamente.

**Recomendación:** Usar navegación con páginas individuales montadas solo cuando están activas.

**Archivos afectados:**
- `lib/features/navigation/presentation/screens/main_screen.dart`

### 5.4 Internacionalización (i18n)

**Problema:** Todo el texto está hardcodeado en español. `intl` está declarado pero no usado.

**Recomendación:** Implementar `intl` con archivos `.arb` para español e inglés.

**Archivos afectados:**
- `pubspec.yaml` (agregar `flutter_localizations`)
- Todos los archivos con strings de UI

### 5.5 Mejorar estados vacíos y accesibilidad

**Recomendaciones:**
- Agregar `Semantics` en widgets clave
- Verificar contraste WCAG AA en temas claro y oscuro
- Estados vacíos con ilustraciones y acciones sugeridas
- Soporte para tamaños de fuente del sistema

---

## 6. Optimización de Testing

### 6.1 Agregar tests para casos críticos

| Área | Test necesario | Archivo sugerido |
|------|---------------|------------------|
| Persistencia | JSON corrupto no borra historial | `test/features/upload/data/datasources/local_storage_datasource_test.dart` |
| OCR | Preprocesado con diferentes tamaños | `test/features/ocr/data/datasources/ocr_datasource_test.dart` |
| Parser | Win rate anclado correctamente | `test/features/parser/utils/mlbb_parser_test.dart` |
| Navegación | Rutas nombradas funcionan | `test/features/navigation/` |

### 6.2 Agregar CI mínimo

**Recomendación:** Agregar workflow de GitHub Actions que ejecute `flutter analyze` y `flutter test` en cada PR.

**Archivos afectados:**
- `.github/workflows/ci.yml` (nuevo)

---

## 7. Resumen de esfuerzo estimado

| Área | Tareas | Esfuerzo estimado |
|------|--------|-------------------|
| OCR | Preprocesado, umbral dinámico, reintentos, confianza, corrector numérico | 5-8 días |
| Parser | Estado estático, anclaje win rate, detección modo, validación cruzada | 3-5 días |
| Persistencia | Borrado silencioso, atómico, O(n²), duplicados | 3-4 días |
| Arquitectura | Inversión dependencia, desacoplar BLoCs, código muerto | 2-3 días |
| UI/Navegación | Rutas nombradas, feedback OCR, i18n, accesibilidad | 5-7 días |
| Testing | Tests críticos, CI | 3-5 días |
| **Total** | | **21-32 días** |

---

*Fin de recomendaciones. Continúe con `06-plan-de-accion-priorizado.md` para el plan de ejecución con criterios de aceptación.*
