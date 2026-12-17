# Plan Detallado de Implementación — Proyecto Insight

Este documento expande el plan priorizado (`06-plan-de-accion-priorizado.md`) en pasos concretos, accionables y verificables para resolver **todos** los problemas identificados en la revisión completa del código.

**Estado:** Listo para ejecutar  
**Idioma:** Español  
**Alcance:** Todo el código fuente en `lib/`, configuración de plataforma (`android/`, `ios/`), tests, y documentación

---

## Tabla de contenidos

1. [Cómo usar este plan](#1-como-usar-este-plan)
2. [Fase 1 — Estabilización crítica (P0)](#2-fase-1---estabilizacion-critica-p0)
3. [Fase 2 — OCR y Parser (P1)](#3-fase-2---ocr-y-parser-p1)
4. [Fase 3 — Arquitectura y navegación (P1/P2)](#4-fase-3---arquitectura-y-navegacion-p1p2)
5. [Fase 4 — UI, UX y mantenibilidad (P2/P3)](#5-fase-4---ui-ux-y-mantenibilidad-p2p3)
6. [Fase 5 — Testing y CI (P3)](#6-fase-5---testing-y-ci-p3)
7. [Cronograma por semanas](#7-cronograma-por-semanas)
8. [Matriz de trazabilidad](#8-matriz-de-trazabilidad)
9. [Riesgos globales y mitigaciones](#9-riesgos-globales-y-mitigaciones)
10. [Definición de "hecho" por fase](#10-definicion-de-hecho-por-fase)

---

## 1. Cómo usar este plan

- Cada tarea tiene: **objetivo**, **archivos afectados**, **pasos de implementación**, **fragmentos de código clave**, **pruebas a escribir**, y **criterios de aceptación**.
- Ejecutar en el orden indicado. Las tareas de una fase son independientes entre sí salvo que se indique lo contrario.
- Antes de iniciar cualquier tarea, ejecutar `flutter analyze` y `flutter test` para tener una línea de base verde.
- Después de cada tarea, volver a ejecutar `flutter analyze` y `flutter test` para verificar que no hay regresiones.
- Confirmar cambios en git al finalizar cada tarea con un mensaje de Conventional Commits (ej. `fix:`, `feat:`, `refactor:`).

---

## 2. Fase 1 — Estabilización crítica (P0)

Estas 4 tareas bloquean cualquier release. Deben completarse antes de pasar a la Fase 2.

---

### Tarea P0.1 — Corregir borrado silencioso de historial en JSON corrupto

**Objetivo:** Que un JSON corrupto en SharedPreferences nunca borre el historial existente del usuario.

**Archivos afectados:**
- `lib/features/upload/data/datasources/local_storage_datasource.dart`

**Pasos de implementación:**

1. Abrir `local_storage_datasource.dart`.
2. En `getAllStatsCollections()`, reemplazar el bloque `catch (e)` del `json.decode` (líneas 86-90) para que NO llame a `sharedPreferences.remove(_collectionsKey)`.
3. En su lugar, guardar una copia de seguridad del JSON corrupto con un sufijo `.corrupt` y devolver `[]`.
4. Aplicar el mismo patrón en las líneas 92-94 cuando `decoded is! List`.
5. Agregar un método privado `_saveCorruptBackup(String jsonString)` que escriba el contenido corrupto en una clave separada para posible recuperación manual.

**Fragmento de código clave:**

```dart
dynamic decoded;
String? corruptJson;
try {
  decoded = json.decode(jsonString);
} catch (e) {
  // NUNCA borrar el historial. Guardar copia de seguridad y devolver vacío.
  corruptJson = jsonString;
  await _saveCorruptBackup(jsonString);
  return [];
}

if (decoded is! List) {
  corruptJson = jsonString;
  await _saveCorruptBackup(jsonString);
  return [];
}

Future<void> _saveCorruptBackup(String jsonString) async {
  final backupKey = '$_collectionsKey.corrupt_${DateTime.now().millisecondsSinceEpoch}';
  await sharedPreferences.setString(backupKey, jsonString);
}
```

**Pruebas a escribir:**
- Archivo: `test/features/upload/data/datasources/local_storage_datasource_test.dart`
- Test 1: `getAllStatsCollections()` con JSON válido → retorna colecciones.
- Test 2: `getAllStatsCollections()` con JSON corrupto → retorna `[]` Y la clave original sigue en SharedPreferences (no se borró).
- Test 3: Se crea una clave de backup `.corrupt` cuando el JSON está corrupto.

**Criterios de aceptación:**
- [ ] `sharedPreferences.remove(_collectionsKey)` nunca se ejecuta por un error de parseo JSON.
- [ ] Los datos existentes persisten tras un JSON corrupto.
- [ ] 100% de tests nuevos pasando.
- [ ] `flutter analyze` sin errores nuevos.

---

### Tarea P0.2 — Agregar permisos iOS faltantes

**Objetivo:** Evitar crash garantizado en iOS al abrir cámara o galería.

**Archivos afectados:**
- `ios/Runner/Info.plist`

**Pasos de implementación:**

1. Abrir `ios/Runner/Info.plist`.
2. Agregar las dos claves faltantes con descripciones en español:

```xml
<key>NSCameraUsageDescription</key>
<string>Insight necesita acceso a la cámara para capturar capturas de pantalla de Mobile Legends y extraer estadísticas mediante OCR.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Insight necesita acceso a la galería para seleccionar capturas de pantalla y extraer estadísticas mediante OCR.</string>
```

3. Verificar que `android/app/src/main/AndroidManifest.xml` tenga los permisos de cámara y almacenamiento (revisar, no necesariamente agregar si ya existen).

**Pruebas a escribir:**
- No hay pruebas unitarias para esto. Verificación manual en simulador/dispositivo iOS.

**Criterios de aceptación:**
- [ ] `NSCameraUsageDescription` presente en `Info.plist`.
- [ ] `NSPhotoLibraryUsageDescription` presente en `Info.plist`.
- [ ] App no crashea al abrir cámara en iOS (verificación manual).
- [ ] App no crashea al abrir galería en iOS (verificación manual).

---

### Tarea P0.3 — Prevenir registros duplicados por doble clic (double-tap)

**Objetivo:** Que dos clicks rápidos en "Guardar estadísticas" no creen dos registros distintos.

**Archivos afectados:**
- `lib/features/upload/presentation/controllers/upload_controller.dart`
- `lib/features/upload/presentation/screens/upload/upload_screen.dart`
- `lib/features/upload/data/datasources/local_storage_datasource.dart`

**Pasos de implementación:**

1. En `upload_controller.dart`, agregar una propiedad `bool _isSaving = false` y un getter `isSaving`.
2. En `createCollection()`, antes de crear, verificar `if (_isSaving) return null;` (o lanzar estado de ocupado).
3. En `upload_screen.dart`, deshabilitar el FAB mientras `isSaving` es true (ya está parcialmente hecho con `_isSaving`, pero necesita conectarse al controller).
4. En `local_storage_datasource.dart`, en `saveStatsCollection()`, agregar tolerancia a duplicados: si existe una colección con el mismo `createdAt` dentro de una ventana de 2 segundos, actualizar en lugar de agregar.

**Fragmento de código clave (upload_controller.dart):**

```dart
bool _isSaving = false;
bool get isSaving => _isSaving;

Future<StatsCollection?> createCollection() async {
  _assertNotDisposed();
  if (_isSaving) return null; // Prevenir doble guarda
  _isSaving = true;
  notifyListeners();
  
  try {
    return StatsCollection(
      totalStats: _parsedStats[GameMode.total],
      rankedStats: _parsedStats[GameMode.ranked],
      classicStats: _parsedStats[GameMode.classic],
      brawlStats: _parsedStats[GameMode.brawl],
      createdAt: DateTime.now(),
    );
  } finally {
    _isSaving = false;
    notifyListeners();
  }
}
```

**Pruebas a escribir:**
- Archivo: `test/features/upload/presentation/controllers/upload_controller_test.dart`
- Test: `createCollection()` llamado dos veces en rápida sucesión → solo retorna una colección válida la segunda vez (o null).

**Criterios de aceptación:**
- [ ] FAB deshabilitado durante el guardado.
- [ ] `createCollection()` previene doble ejecución concurrente.
- [ ] Tests pasando.
- [ ] `flutter analyze` sin errores nuevos.

---

### Tarea P0.4 — Agregar umbral de confianza al OCR

**Objetivo:** Filtrar bloques de ML Kit con baja confianza antes de que entren al parser.

**Archivos afectados:**
- `lib/features/ocr/data/models/ocr_result_model.dart`
- `lib/features/ocr/domain/entities/ocr_result.dart`
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

**Pasos de implementación:**

1. En `ocr_result.dart`, agregar un campo opcional `double? averageConfidence` a `OcrResult`.
2. En `ocr_result_model.dart`, en `fromRecognizedText()`, calcular la confianza promedio de todos los bloques y líneas de `RecognizedText`.
3. Filtrar bloques con confianza < 0.6 antes de incluirlos en `textBlocks`.
4. En `ocr_datasource.dart`, si el texto resultante está vacío tras el filtrado, lanzar `TextRecognitionFailure('No text with sufficient confidence found')`.

**Fragmento de código clave (ocr_result_model.dart):**

```dart
factory OcrResultModel.fromRecognizedText(RecognizedText recognizedText, String imagePath) {
  const double kMinConfidence = 0.6;
  
  final textBlocks = recognizedText.blocks
      .where((block) => block.confidence >= kMinConfidence)
      .map((block) {
        return entities.TextBlock(
          text: block.text,
          boundingBox: block.boundingBox,
          lines: block.lines
              .where((line) => line.confidence >= kMinConfidence)
              .map((line) => entities.TextLine(
                    text: line.text,
                    boundingBox: line.boundingBox,
                  ))
              .toList(),
        );
      })
      .toList();
  
  final fullText = textBlocks
      .map((block) => block.lines.map((line) => line.text).join('\n'))
      .join('\n');
  
  final allConfidences = recognizedText.blocks
      .expand((b) => b.lines.map((l) => l.confidence))
      .toList();
  final averageConfidence = allConfidences.isEmpty
      ? 0.0
      : allConfidences.reduce((a, b) => a + b) / allConfidences.length;
  
  return OcrResultModel(
    recognizedText: fullText,
    imagePath: imagePath,
    processedAt: DateTime.now(),
    textBlocks: textBlocks,
    averageConfidence: averageConfidence,
  );
}
```

**Pruebas a escribir:**
- Archivo: `test/features/ocr/data/models/ocr_result_model_test.dart`
- Test: Bloques con confianza 0.3 y 0.9 → solo el de 0.9 se incluye en `textBlocks`.
- Test: `averageConfidence` calculado correctamente.

**Criterios de aceptación:**
- [ ] Bloques con confianza < 0.6 se filtran.
- [ ] `OcrResult` incluye `averageConfidence`.
- [ ] Si todo el texto tiene baja confianza, se lanza error específico.
- [ ] Tests pasando.

---

## 3. Fase 2 — OCR y Parser (P1)

Mejorar el reconocimiento de texto y la extracción de estadísticas MLBB.

---

### Tarea P1.1 — Preprocesado de imagen mejorado (filtros)

**Objetivo:** Agregar escala de grises, reducción de ruido, CLAHE y binarización antes del upscale.

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

**Pasos de implementación:**

1. Agregar función `preprocessImageForOcrAdvanced(Uint8List bytes)` que aplique:
   - `Grayscale().apply()`
   - `GaussianBlur().apply()` (reducción de ruido ligera)
   - CLAHE custom (mejora de contraste local)
   - Binarización por umbral de Otsu
   - `copyResize` bicúbico 2x (mantener el actual)
2. Modificar `_prepareInputImage()` para intentar el avanzado primero, y si falla, degradar al preprocesado actual, y si falla también, usar la imagen original.
3. Mantener `shouldUpscaleForOcr()` para decidir si aplicar upscale.

**Fragmento de código clave:**

```dart
Uint8List? preprocessImageForOcrAdvanced(Uint8List bytes) {
  final decoded = decodeImage(bytes);
  if (decoded == null) return null;
  
  final upright = bakeOrientation(decoded);
  if (!shouldUpscaleForOcr(upright.width, upright.height)) return null;
  
  final grayscale = Grayscale().apply(upright);
  final denoised = GaussianBlur().apply(grayscale);
  final contrast = applyClahe(denoised);
  final binarized = applyOtsuThreshold(contrast);
  
  return encodePng(
    copyResize(
      binarized,
      width: binarized.width * kOcrUpscaleFactor,
      height: binarized.height * kOcrUpscaleFactor,
      interpolation: Interpolation.cubic,
    ),
  );
}
```

**Pruebas a escribir:**
- Archivo: `test/features/ocr/data/datasources/ocr_datasource_test.dart`
- Test: `preprocessImageForOcrAdvanced()` no retorna null para una imagen válida.
- Test: El tamaño de salida es 2x el de entrada.

**Criterios de aceptación:**
- [ ] Función avanzada implementada y usada.
- [ ] Fallback graceful si algún filtro falla.
- [ ] Tests pasando.

---

### Tarea P1.2 — Umbral dinámico de upscale basado en densidad de pantalla

**Objetivo:** El umbral de 800px se ajusta según `devicePixelRatio`.

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`

**Pasos de implementación:**

1. Reemplazar `const int kOcrMinSideForUpscale = 800;` por un getter dinámico.
2. `shouldUpscaleForOcr(int width, int height)` ahora acepta opcionalmente el `pixelRatio` o lo lee de `PlatformDispatcher.instance.view.devicePixelRatio`.
3. Umbral = `(800 / pixelRatio).round()`.

**Fragmento de código clave:**

```dart
int get _dynamicUpscaleThreshold {
  final pixelRatio = PlatformDispatcher.instance.view.devicePixelRatio;
  return (800 / pixelRatio).round();
}

bool shouldUpscaleForOcr(int width, int height) =>
    width > 0 &&
    height > 0 &&
    (width < _dynamicUpscaleThreshold || height < _dynamicUpscaleThreshold);
```

**Pruebas a escribir:**
- Test: Con pixel ratio 1.0, umbral = 800.
- Test: Con pixel ratio 3.0, umbral ≈ 267.

**Criterios de aceptación:**
- [ ] Umbral calculado dinámicamente.
- [ ] Tests pasando.

---

### Tarea P1.3 — Pipeline de reintentos con fallback

**Objetivo:** Hasta 4 intentos con diferentes preprocesados si el resultado está vacío.

**Archivos afectados:**
- `lib/features/ocr/data/datasources/ocr_datasource.dart`
- `lib/features/ocr/domain/repositories/ocr_repository.dart`

**Pasos de implementación:**

1. En `recognizeText()`, envolver la llamada a `textRecognizer.processImage()` en un bucle de hasta 4 intentos.
2. Intento 1: imagen original (sin preprocesado).
3. Intento 2: preprocesado actual (upscale 2x bicúbico).
4. Intento 3: preprocesado avanzado + binarización.
5. Intento 4: preprocesado avanzado + CLAHE + binarización.
6. Si todos devuelven texto vacío, lanzar error específico.

**Fragmento de código clave:**

```dart
Future<OcrResult> recognizeText(String imagePath) async {
  final originalBytes = await File(imagePath).readAsBytes();
  final strategies = [
    (_) => null, // Imagen original, sin preprocesado
    (_) => preprocessImageForOcr(originalBytes),
    (_) => preprocessImageForOcrAdvanced(originalBytes),
    (_) => preprocessImageForOcrAdvanced(originalBytes), // con CLAHE adicional si se implementa
  ];
  
  for (int i = 0; i < strategies.length; i++) {
    final upscaled = strategies[i](originalBytes);
    final inputImage = upscaled != null
        ? await _inputImageFromBytes(upscaled, imagePath)
        : InputImage.fromFile(File(imagePath));
    
    try {
      final recognizedText = await textRecognizer.processImage(inputImage);
      if (recognizedText.text.isNotEmpty) {
        return OcrResultModel.fromRecognizedText(recognizedText, imagePath);
      }
    } catch (_) {
      // Continuar al siguiente intento
    } finally {
      // Limpiar temp file si se creó
    }
  }
  
  throw const TextRecognitionFailure('No text found after all OCR attempts');
}
```

**Pruebas a escribir:**
- Test: Con imagen que falla en intento 1 pero pasa en intento 2 → retorna resultado.
- Test: Con imagen que falla en todos → lanza `TextRecognitionFailure`.

**Criterios de aceptación:**
- [ ] Hasta 4 intentos con diferentes preprocesados.
- [ ] Error específico si todos fallan.
- [ ] Tests pasando.

---

### Tarea P1.4 — Post-procesamiento numérico (OCR Text Corrector)

**Objetivo:** Corregir confusiones típicas de OCR (0↔O, 1↔I, 5↔S, 8↔B) en campos numéricos.

**Archivos afectados:**
- Nuevo: `lib/features/ocr/data/models/ocr_text_corrector.dart`
- `lib/features/ocr/data/datasources/ocr_datasource.dart` (integrar antes de retornar)

**Pasos de implementación:**

1. Crear `ocr_text_corrector.dart` con clase `OcrTextCorrector` y método estático `correctNumericFields(String text)`.
2. Aplicar correcciones solo en contexto numérico (usando lookbehind/lookahead regex).
3. Integrar en `ocr_datasource.dart` antes de construir `OcrResultModel`.

**Fragmento de código clave:**

```dart
class OcrTextCorrector {
  static String correctNumericFields(String text) {
    return text
        .replaceAll(RegExp(r'(?<=\d)O(?=\d)'), '0')
        .replaceAll(RegExp(r'(?<=\d)I(?=\d)'), '1')
        .replaceAll(RegExp(r'(?<=\d)l(?=\d)'), '1')
        .replaceAll(RegExp(r'(?<=\d)S(?=\d)'), '5')
        .replaceAll(RegExp(r'(?<=\d)B(?=\d)'), '8')
        .replaceAll(RegExp(r'(?<=\d)G(?=\d)'), '6');
  }
}
```

**Pruebas a escribir:**
- Test: `"S9.29%"` → `"59.29%"`.
- Test: `"O0"` → `"00"`.
- Test: `"HERO"` (texto alfabético) → sin cambios.

**Criterios de aceptación:**
- [ ] Clase `OcrTextCorrector` implementada.
- [ ] Correcciones aplicadas en `ocr_datasource.dart`.
- [ ] Tests pasando.

---

### Tarea P1.5 — Eliminar estado estático mutable en StatsParser

**Objetivo:** Que `_extractionLog` y `_rawMatches` sean de instancia, no estáticos.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart`

**Pasos de implementación:**

1. Cambiar `static final List<String> _extractionLog = [];` a `final List<String> _extractionLog = [];`
2. Cambiar `static final Map<String, dynamic> _rawMatches = {};` a `final Map<String, dynamic> _rawMatches = {};`
3. Hacer que `parseStats()`, `parseStatsWithDiagnostics()`, `parseFromText()`, `_parseFromTextWithLogging()`, `_extractWinRateWithValidation()`, `_extractWithPatterns()`, `_detectGameMode()`, `_log()`, `getExtractionLog()`, `clearLog()` sean métodos de instancia, no estáticos.
4. Actualizar todos los llamadores (`upload_controller.dart`) para crear instancia de `StatsParser` en lugar de llamar estáticamente.

**Pruebas a escribir:**
- Test: Dos instancias de `StatsParser` con logs separados no se mezclan.

**Criterios de aceptación:**
- [ ] No hay miembros `static` mutable en `StatsParser`.
- [ ] Thread-safe para parseos concurrentes.
- [ ] Tests pasando.

---

### Tarea P1.6 — Anclaje de win rate en parser

**Objetivo:** Win rate solo capture porcentajes en contexto "Tasa de Victorias" o "Win Rate".

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (línea 17)

**Pasos de implementación:**

1. Reemplazar `RegExp(r'(\d{1,2}\.\d{2})\s*%')` por un patrón anclado:

```dart
RegExp(r'(?:Tasa\s*(?:de\s*)?Victorias?|Win\s*Rate)\s*[:\s]*(\d{1,2}\.\d{1,2})\s*%', caseSensitive: false)
```

2. Mantener patrones de fallback pero con menor prioridad.

**Pruebas a escribir:**
- Test: Texto con "Participación en Equipo: 75.50%" y "Tasa de Victorias: 59.29%" → captura solo 59.29%.

**Criterios de aceptación:**
- [ ] Win rate anclado a contexto específico.
- [ ] Tests pasando.

---

### Tarea P1.7 — Desacoplar UploadBloc de HistoryBloc

**Objetivo:** `UploadBloc` no importe directamente `HistoryBloc`.

**Archivos afectados:**
- `lib/features/upload/presentation/bloc/upload_bloc.dart`
- `lib/core/injection/injection_container.dart` (posible ajuste de DI)

**Pasos de implementación:**

1. Eliminar `final HistoryBloc historyBloc;` de `UploadBloc`.
2. Agregar un callback `VoidCallback? onCollectionSaved` al constructor de `UploadBloc`.
3. En lugar de `historyBloc.add(LoadAllStatsCollectionsEvent())`, invocar `onCollectionSaved?.call()`.
4. En `injection_container.dart`, al crear `UploadBloc`, pasar un callback que acceda a `HistoryBloc` desde GetIt.
5. O alternativamente, emitir un evento `StatsCollectionSaved` que escuche un coordinador en `main.dart`.

**Fragmento de código clave:**

```dart
class UploadBloc extends Bloc<UploadEvent, UploadState> {
  final SaveStatsCollection saveStatsCollection;
  final VoidCallback? onCollectionSaved;

  UploadBloc({required this.saveStatsCollection, this.onCollectionSaved})
    : super(StatsInitial()) {
    on<SaveStatsCollectionEvent>(_onSaveStatsCollection);
  }

  // En _onSaveStatsCollection, tras éxito:
  onCollectionSaved?.call();
}
```

**Pruebas a escribir:**
- Test: `UploadBloc` no importa `HistoryBloc` (verificación de imports).
- Test: `onCollectionSaved` se invoca tras guardar exitosamente.

**Criterios de aceptación:**
- [ ] `UploadBloc` no depende de `HistoryBloc`.
- [ ] `flutter analyze` sin errores de import circular.
- [ ] Tests pasando.

---

### Tarea P1.8 — Implementar rutas nombradas (GoRouter)

**Objetivo:** Permitir deep linking y navegación programática.

**Archivos afectados:**
- `lib/main.dart`
- `pubspec.yaml` (agregar `go_route` o usar `onGenerateRoute`)
- `lib/features/navigation/`

**Pasos de implementación:**

1. Agregar `go_router: ^14.0.0` a `pubspec.yaml` (o usar `onGenerateRoute` de MaterialApp si se prefiere no agregar dependencia).
2. Definir rutas: `/`, `/inicio`, `/upload`, `/historial`, `/configuracion`, `/detalle/:sessionId`.
3. Reemplazar `Navigator.push()` en `UploadHomeScreen` y `HistoryScreen` por `context.go()` o `Navigator.pushNamed()`.
4. Actualizar `MainScreen` para usar el router.

**Criterios de aceptación:**
- [ ] Al menos 6 rutas nombradas definidas.
- [ ] Navegación programática funcional.
- [ ] `flutter analyze` sin errores.

---

### Tarea P1.9 — Feedback granular de OCR

**Objetivo:** Mostrar etapas intermedias (seleccionando → preprocesando → reconociendo → parseando).

**Archivos afectados:**
- `lib/features/ocr/presentation/bloc/ocr_bloc.dart`
- `lib/features/ocr/presentation/bloc/ocr_state.dart`
- `lib/features/ocr/presentation/bloc/ocr_event.dart`
- `lib/features/upload/presentation/screens/upload/upload_screen.dart` (UI)

**Pasos de implementación:**

1. Agregar estados `OcrPickingImage`, `OcrPreprocessing`, `OcrRecognizing`, `OcrParsing` a `ocr_state.dart`.
2. Agregar eventos correspondientes si es necesario, o manejar transiciones internamente en el bloc.
3. En `upload_screen.dart`, mostrar texto diferente según el estado actual.

**Criterios de aceptación:**
- [ ] Al menos 4 estados intermedios en OCR.
- [ ] UI refleja la etapa actual.
- [ ] Tests pasando.

---

### Tarea P1.10 — Internacionalización (i18n)

**Objetivo:** Soportar español e inglés con `intl`.

**Archivos afectados:**
- `pubspec.yaml` (agregar `flutter_localizations`)
- Todos los archivos con strings de UI en `lib/features/*/presentation/`

**Pasos de implementación:**

1. Agregar `flutter_localizations` y `intl` (ya está) a `pubspec.yaml`.
2. Crear `lib/l10n/app_es.arb` y `lib/l10n/app_en.arb`.
3. Configurar `flutter_intl` en `pubspec.yaml`.
4. Reemplazar strings hardcodeados por `AppLocalizations.of(context)!` o similar.
5. Agregar delegados de localización en `MaterialApp`.

**Criterios de aceptación:**
- [ ] App funciona en español e inglés.
- [ ] Cambio de idioma sin reiniciar.
- [ ] Strings principales traducidos.

---

## 4. Fase 3 — Arquitectura y navegación (P1/P2)

---

### Tarea P2.1 — Corregir O(n²) en import batch

**Objetivo:** `saveCollectionsBatch` no haga lecturas repetidas dentro del bucle.

**Archivos afectados:**
- `lib/features/history/data/repositories/history_repository_impl.dart` (líneas 198-228)

**Pasos de implementación:**

1. Cargar colecciones existentes una sola vez antes del bucle.
2. Mantener un `Set` de timestamps en memoria.
3. Solo llamar a `saveStatsCollection` para colecciones nuevas.

**Fragmento de código clave:**

```dart
final existing = await localDataSource.getAllStatsCollections();
final existingTimestamps = existing
    .map((c) => c.createdAt.millisecondsSinceEpoch)
    .toSet();

int savedCount = 0;
for (final collection in collections) {
  final ts = collection.createdAt.millisecondsSinceEpoch;
  if (!existingTimestamps.contains(ts)) {
    await localDataSource.saveStatsCollection(collection);
    existingTimestamps.add(ts);
    savedCount++;
  }
}
```

**Criterios de aceptación:**
- [ ] Complejidad O(N) en lugar de O(N²).
- [ ] Test de rendimiento con 100+ colecciones.
- [ ] Tests pasando.

---

### Tarea P2.2 — Detección robusta de modo de juego

**Objetivo:** Detección de modo tolerante a errores de OCR.

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_parser.dart` (método `_detectGameMode`)

**Pasos de implementación:**

1. Reemplazar `contains()` simple por expresiones regulares con tolerancia:

```dart
static GameMode _detectGameMode(String text) {
  final lowerText = text.toLowerCase();
  if (RegExp(r'clas[a-z]{0,2}ific[a-z]{0,2}tor[a-z]{0,2}a|ranked', caseSensitive: false).hasMatch(lowerText)) {
    return GameMode.ranked;
  }
  // ... similar para otros modos
  return GameMode.total;
}
```

**Criterios de aceptación:**
- [ ] Detección funciona con texto OCR ruidoso.
- [ ] Tests pasando.

---

### Tarea P2.3 — Eliminar código muerto

**Archivos a eliminar:**
- `lib/core/injection/*_injection.dart` (7 archivos vacíos, 0 bytes)
- `lib/features/*/feature.dart` (7 barriles sin consumidor)
- `lib/features/settings/presentation/screens/settings_screen.dart:_SettingsHeroCard` (clase no usada)

**Pasos de implementación:**
1. Eliminar físicamente los archivos vacíos.
2. Eliminar la clase `_SettingsHeroCard`.
3. Ejecutar `flutter analyze` para verificar que no hay referencias rotas.

**Criterios de aceptación:**
- [ ] Archivos eliminados sin romper la compilación.
- [ ] `flutter analyze` sin errores nuevos.

---

### Tarea P2.4 — Validación cruzada de campos en parser

**Objetivo:** Verificar coherencia entre campos (ej. totalGames=0 → ningún otro campo > 0).

**Archivos afectados:**
- `lib/features/parser/utils/mlbb_validator.dart`

**Pasos de implementación:**

1. Agregar método `validateConsistency(PlayerPerformance stats)` que retorne lista de advertencias.
2. Integrar en `validate()` o llamar desde el UI después de la validación principal.

**Criterios de aceptación:**
- [ ] Validación de coherencia implementada.
- [ ] Tests pasando.

---

### Tarea P2.5 — Mejorar estados vacíos y accesibilidad

**Objetivo:** Agregar `Semantics`, verificar contraste, estados vacíos con acciones.

**Archivos afectados:**
- Todos los archivos de UI en `lib/features/*/presentation/`

**Pasos de implementación:**
1. Agregar `Semantics` a botones principales, tarjetas, y listas.
2. Verificar contraste WCAG AA en temas claro y oscuro.
3. Mejorar estados vacíos con ilustraciones y botones de acción claros.

**Criterios de aceptación:**
- [ ] `Semantics` en widgets clave.
- [ ] Contraste verificado.
- [ ] Estados vacíos con acciones sugeridas.

---

### Tarea P2.6 — Reemplazar IndexedStack por navegación individual

**Objetivo:** Solo la pantalla activa montada en memoria.

**Archivos afectados:**
- `lib/features/navigation/presentation/screens/main_screen.dart`

**Pasos de implementación:**
1. Reemplazar `IndexedStack` por navegación con `Offstage` o `Navigator` con páginas individuales.
2. Asegurar que el estado de cada pantalla se preserva al cambiar de pestaña (usar `AutomaticKeepAliveClientMixin` si es necesario).

**Criterios de aceptación:**
- [ ] Solo pantalla activa montada.
- [ ] Transiciones suaves.
- [ ] Sin fugas de memoria.

---

## 5. Fase 4 — UI, UX y mantenibilidad (P2/P3)

Incluye tareas P2.5, P2.6 ya listadas, más:

### Tarea P3.1 — Eliminar `print()` para diagnóstico

**Archivo:** `lib/features/parser/utils/mlbb_parser.dart` (línea 624)

**Acción:** Reemplazar `print('[StatsParser] $message')` por un logger estructurado o eliminar si ya se usa `extractionLog`.

---

### Tarea P3.2 — Eliminar campos duplicados en PlayerPerformance

**Archivo:** `lib/features/parser/domain/entities/player_performance.dart`

**Acción:** Eliminar `oroMaxMin`, `danoTomadoMaxMin`, `danoCausadoMaxMin` (duplican `maxGold`, `maxDamageTaken`, `maxDamageDealt`).

**Riesgo:** Rompe serialización JSON existente. Debe agregarse migración en `fromJson()` para leer los nombres antiguos si están presentes.

---

### Tarea P3.3 — Corregir nombres inconsistentes de archivos

| Archivo actual | Nombre correcto |
|---------------|----------------|
| `game_session_model.dart` | `stats_collection_model.dart` |
| `upload_mode.dart` | `upload_type.dart` |
| `save_game_session.dart` | `save_stats_collection.dart` |

**Acción:** Renombrar archivos y actualizar imports.

---

### Tarea P3.4 — Agregar CI mínimo (GitHub Actions)

**Archivo nuevo:** `.github/workflows/ci.yml`

**Contenido mínimo:**

```yaml
name: CI
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.x'
      - run: flutter pub get
      - run: flutter analyze
      - run: flutter test
```

---

### Tarea P3.5 — Agregar LICENSE

**Archivo nuevo:** `LICENSE`

**Contenido:** MIT License (como declara el README).

---

## 6. Fase 5 — Testing y CI (P3)

### Tarea — Agregar tests para casos críticos

| Área | Archivo de test | Casos clave |
|------|----------------|-------------|
| Persistencia | `test/features/upload/data/datasources/local_storage_datasource_test.dart` | JSON corrupto no borra datos |
| OCR | `test/features/ocr/data/datasources/ocr_datasource_test.dart` | Preprocesado, reintentos, confianza |
| Parser | `test/features/parser/utils/mlbb_parser_test.dart` | Win rate anclado, modo de juego |
| Validación | `test/features/parser/utils/mlbb_validator_test.dart` | Consistencia de campos |

---

## 7. Cronograma por semanas

| Semana | Prioridad | Tareas | Entregable |
|--------|-----------|--------|------------|
| 1 | P0 | P0.1, P0.2, P0.3, P0.4 | App estable, sin pérdida de datos, sin crash iOS, OCR con confianza |
| 2 | P1 | P1.1, P1.2, P1.3 | Preprocesado avanzado, umbral dinámico, reintentos |
| 3 | P1 | P1.4, P1.5, P1.6 | Corrector numérico, parser thread-safe, win rate anclado |
| 4 | P1 | P1.7, P1.8, P1.9 | UploadBloc desacoplado, rutas nombradas, feedback granular |
| 5 | P1/P2 | P1.10, P2.1, P2.2 | i18n, O(n²) fix, detección modo robusta |
| 6 | P2 | P2.3, P2.4, P2.5 | Código muerto, validación cruzada, accesibilidad |
| 7 | P2/P3 | P2.6, P3.1, P3.2 | Navegación individual, sin print, sin campos duplicados |
| 8 | P3 | P3.3, P3.4, P3.5 | Nombres corregidos, CI, LICENSE |

**Total estimado:** 8 semanas (puede reducirse si se trabajan tareas en paralelo).

---

## 8. Matriz de trazabilidad

| Problema | ID | Solución | Archivo principal | Prueba | Criterio de aceptación |
|----------|-----|----------|-------------------|--------|------------------------|
| Borrado JSON corrupto | P0.1 | No borrar, guardar backup | `local_storage_datasource.dart` | `local_storage_datasource_test.dart` | Datos persisten tras corrupción |
| Crash iOS permisos | P0.2 | Agregar claves Info.plist | `ios/Runner/Info.plist` | Verificación manual | No crash en cámara/galería |
| Duplicados double-tap | P0.3 | Debounce + tolerancia duplicados | `upload_controller.dart` | `upload_controller_test.dart` | Un solo registro por click rápido |
| OCR sin confianza | P0.4 | Filtrar bloques < 0.6 | `ocr_result_model.dart` | `ocr_result_model_test.dart` | Baja confianza filtrada |
| Umbral estático | P1.2 | Threshold dinámico | `ocr_datasource.dart` | `ocr_datasource_test.dart` | Umbral ajusta por pixel ratio |
| Parser estado estático | P1.5 | Miembros de instancia | `mlbb_parser.dart` | `mlbb_parser_test.dart` | Parseos concurrentes aislados |
| Win rate sin anclaje | P1.6 | RegExp anclado | `mlbb_parser.dart:17` | `mlbb_parser_test.dart` | Solo captura win rate real |
| UploadBloc ↔ HistoryBloc | P1.7 | Callback en lugar de dependencia | `upload_bloc.dart` | `upload_bloc_test.dart` | Sin import de HistoryBloc |
| Sin rutas nombradas | P1.8 | GoRouter / onGenerateRoute | `main.dart` | Verificación manual | Deep linking funcional |
| OCR sin feedback | P1.9 | Estados intermedios | `ocr_state.dart` | `ocr_bloc_test.dart` | UI muestra etapa actual |
| O(n²) import batch | P2.1 | Set de timestamps en memoria | `history_repository_impl.dart` | Test rendimiento | O(N) en import |
| Código muerto | P2.3 | Eliminar archivos | Varios | `flutter analyze` | 0 errores, sin archivos muertos |
| Accesibilidad | P2.5 | Semantics + contraste | Todos los UI | Verificación manual | WCAG AA |

---

## 9. Riesgos globales y mitigaciones

| Riesgo | Probabilidad | Impacto | Mitigación |
|--------|--------------|---------|------------|
| Regresión en tests existentes | Media | Alto | Ejecutar `flutter test` después de cada tarea; no avanzar si hay fallos |
| Cambio de API de ML Kit | Baja | Medio | Mantener versión fija de `google_mlkit_text_recognition` en `pubspec.yaml` |
| Romper serialización JSON existente | Media | Alto | En `fromJson()`, soportar nombres de campos antiguos y nuevos |
| Tiempo underestimated | Alta | Medio | Seguir el cronograma por semanas; ajustar alcance si es necesario |
| Conflictos de merge | Baja | Bajo | Commit frecuente por tarea; usar ramas feature por fase |

---

## 10. Definición de "hecho" por fase

Una fase se considera completa solo cuando:

1. Todas las tareas de la fase tienen sus criterios de aceptación marcados.
2. `flutter analyze` reporta 0 errores y 0 warnings nuevos (solo infos pre-existentes permitidas).
3. `flutter test` pasa 100% (sin regresiones).
4. Cada cambio tiene un commit con mensaje de Conventional Commits.
5. Los tests nuevos cubren el código modificado (cobertura razonable).

---

**Fin del plan detallado.** Este documento está listo para ser entregado al equipo de implementación. Cada tarea puede tomarse como un ticket independiente de trabajo.
