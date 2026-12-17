# Análisis Profundo: Reconocimiento de Texto OCR

Este documento analiza específicamente la pipeline de OCR del proyecto Insight: preprocesado de imagen, reconocimiento con Google ML Kit, post-procesamiento, y oportunidades de mejora para aumentar el reconocimiento de texto en imágenes de Mobile Legends.

---

## 1. Pipeline OCR actual

```
Selección de imagen (cámara/galería)
        ↓
Lectura de bytes del archivo
        ↓
preprocessImageForOcr()
  ├── decodeImage() (paquete 'image')
  ├── bakeOrientation() (corrige EXIF)
  ├── shouldUpscaleForOcr() (umbral: lado corto < 800px)
  ├── copyResize() bicúbico 2x
  └── encodePNG() → archivo temporal
        ↓
InputImage.fromFile(tempFile o archivo original)
        ↓
TextRecognizer.processImage() (Google ML Kit)
        ↓
OcrResultModel.fromRecognizedText()
  ├── Extrae bloques, líneas, bounding boxes
  ├── Une texto completo con saltos de línea
  └── Retorna OcrResult
        ↓
StatsParser.parseStatsWithDiagnostics()
  ├── Aplica ~200 patrones regex por campo
  ├── Detecta modo de juego
  └── Retorna PlayerPerformance
        ↓
StatsValidator.validate()
  ├── Verifica completitud
  └── Retorna ValidationResult
```

---

## 2. Componentes OCR actuales

### 2.1 Preprocesado de imagen (`ocr_datasource.dart`)

**Upscale 2x bicúbico:**
- Se activa cuando el lado corto de la imagen es menor a 800px (`kOcrMinSideForUpscale = 800`)
- Usa `copyResize` con `Interpolation.cubic` (requerido explícitamente, no el `nearest` por defecto)
- Hornea la orientación EXIF ANTES de redimensionar (`bakeOrientation`)
- Si falla la decodificación o el preprocesado, degrada graceful al archivo original

**Archivo temporal:**
- El PNG escalado se escribe en `getTemporaryDirectory()` con nombre único por timestamp de microsegundos
- Se elimina en el bloque `finally` después de `processImage()`

**Constantes:**
```dart
const int kOcrMinSideForUpscale = 800;
const int kOcrUpscaleFactor = 2;
```

### 2.2 Motor de reconocimiento

- **Paquete:** `google_mlkit_text_recognition: ^0.15.1`
- **Script:** `TextRecognitionScript.latin`
- **Instancia:** `LazySingleton` en GetIt (una sola instancia para toda la app)
- **Llamada:** `textRecognizer.processImage(inputImage)` — una sola pasada

### 2.3 Modelo de resultado

`OcrResultModel.fromRecognizedText()`:
- Extrae `blocks` → `lines` → texto con bounding boxes
- Une todo el texto con `\n` entre bloques y líneas
- Guarda `imagePath` (ruta original para miniatura UI)
- `processedAt: DateTime.now()`

---

## 3. Debilidades del reconocimiento OCR

### 3.1 Umbral de upscale estático

**Problema:** `kOcrMinSideForUpscale = 800` es fijo para todos los dispositivos.

- En un dispositivo de alta densidad (pixel ratio 3.0+), una imagen de 800px puede verse pequeña en pantalla pero tener suficiente resolución para OCR sin upscale.
- En un dispositivo de baja densidad (pixel ratio 1.0), una imagen de 900px puede ser demasiado pequeña para OCR confiable.

**Mejora:** Calcular el umbral dinámicamente basado en `window.devicePixelRatio` y el tamaño físico de la pantalla.

### 3.2 Ausencia de filtros de mejora de imagen

**Problema:** Solo se aplica upscale bicúbico. No hay:
- Conversión a escala de grises
- Binarización adaptativa (Otsu, Sauvola)
- CLAHE (Contrast Limited Adaptive Histogram Equalization)
- Filtro de nitidez (unsharp mask)
- Reducción de ruido

**Impacto:** Imágenes con reflejos, baja iluminación, o texto de bajo contraste tendrán pobre reconocimiento.

### 3.3 Sin reintentos ni fallback de preprocesado

**Problema:** Una sola pasada de `processImage()`. Si el resultado está vacío o tiene muy pocas detecciones, no hay:
- Reintento con diferente preprocesado (ej. binarizado)
- Reintento con umbral de upscale diferente
- Reintento con rotación de la imagen

**Impacto:** Imágenes difíciles fallan en el primer intento y no hay segunda oportunidad.

### 3.4 Sin umbral de confianza de ML Kit

**Problema:** `RecognizedText` de ML Kit incluye información de confianza por bloque/línea, pero no se utiliza. Todo el texto se acepta igualmente.

**Impacto:** Texto mal reconocido (falsos positivos) entra al parser y genera estadísticas incorrectas sin advertencia.

### 3.5 Sin post-procesamiento específico de OCR

**Problema:** No hay corrección de confusiones características de OCR en campos numéricos:
- `0` ↔ `O` (cero vs letra O)
- `1` ↔ `I` ↔ `l` (uno vs I mayúscula vs L minúscula)
- `5` ↔ `S` (cinco vs letra S)
- `8` ↔ `B` (ocho vs letra B)
- `6` ↔ `G` (seis vs letra G)

**Impacto:** Números como "59.29%" pueden leerse como "S9.29%" y fallar el parseo de win rate.

### 3.6 Procesamiento de imagen completa sin ROI

**Problema:** Se envía la imagen completa al OCR. Las capturas de Mobile Legends incluyen UI, bordes, y elementos no relacionados con estadísticas.

**Impacto:** El OCR gasta tiempo procesando regiones irrelevantes y puede detectar texto falso en elementos decorativos.

### 3.7 Manejo de errores de portapapeles con clase incorrecta

**Problema:** `copyTextToClipboard()` envuelve errores en `TextRecognitionFailure`:
```dart
throw TextRecognitionFailure('Failed to copy text to clipboard: ${e.toString()}');
```
`TextRecognitionFailure` es semánticamente incorrecto para errores de portapapeles.

---

## 4. Oportunidades de mejora para OCR

### 4.1 Preprocesado mejorado (alta prioridad)

| Filtro | Propósito | Paquete sugerido |
|--------|-----------|------------------|
| Escala de grises | Eliminar información de color irrelevante | `image` (ya dependencia) |
| Binarización adaptativa | Texto negro sobre fondo blanco nítido | `image` o algoritmo custom |
| CLAHE | Mejorar contraste local en áreas oscuras | `image` o algoritmo custom |
| Unsharp mask | Aumentar nitidez de bordes de texto | `image` o algoritmo custom |
| Reducción de ruido | Eliminar puntos salpicados (salt-and-pepper) | `image` |

**Flujo propuesto:**
```
Imagen original → Grises → Reducción de ruido → CLAHE → Binarización → Upscale 2x → ML Kit
```

### 4.2 Umbral dinámico de upscale

Calcular basado en densidad de pantalla:
```dart
final double pixelRatio = PlatformDispatcher.instance.view.devicePixelRatio;
final int dynamicThreshold = (800 / pixelRatio).round();
```

### 4.3 Reintentos con fallback

**Estrategia de reintentos:**
1. Intento 1: Imagen original sin preprocesado
2. Intento 2: Upscale 2x bicúbico (actual)
3. Intento 3: Upscale + binarización
4. Intento 4: Upscale + CLAHE + binarización

Si después de 4 intentos el texto está vacío, mostrar error específico al usuario.

### 4.4 Umbral de confianza

Filtrar bloques de ML Kit con confianza baja (ej. < 0.6) antes de construir el texto completo. Esto evita que texto basura entre al parser.

### 4.5 Post-procesamiento numérico

Crear un `OcrTextCorrector` que aplique correcciones específicas antes del parseo:
```dart
String correctOcrText(String text) {
  // Corregir confusiones comunes en campos numéricos
  text = text.replaceAll('O', '0'); // en contexto numérico
  text = text.replaceAll('I', '1');
  text = text.replaceAll('l', '1');
  text = text.replaceAll('S', '5');
  text = text.replaceAll('B', '8');
  text = text.replaceAll('G', '6');
  return text;
}
```
*Nota: Debe aplicarse con cuidado para no corromper texto alfabético legítimo.*

### 4.6 Región de interés (ROI)

Permitir al usuario seleccionar o detectar automáticamente la región de la captura que contiene las estadísticas, excluyendo bordes y UI decorativa.

### 4.7 Feedback de progreso granular

Estados intermedios en el BLoC de OCR:
```
OcrInitial → OcrPickingImage → OcrPreprocessing → OcrRecognizing → OcrParsing → OcrSuccess/OcrError
```

---

## 5. Métricas sugeridas para monitorear OCR

| Métrica | Descripción | Objetivo |
|---------|-------------|----------|
| Tasa de éxito de reconocimiento | % de imágenes con texto no vacío | > 95% |
| Campos extraídos correctamente | % de capturas con winRate, totalGames, kda válidos | > 90% |
| Tiempo promedio de OCR | ms desde selección hasta resultado | < 3000ms |
| Reintentos necesarios | % de imágenes que requieren >1 intento | < 10% |
| Tasa de falsos positivos | % de campos con valores claramente incorrectos | < 5% |

---

## 6. Recomendaciones de implementación (ordenadas por prioridad)

### Inmediato (1-2 días)

1. **Agregar umbral de confianza:** Filtrar bloques con confianza < 0.6 de ML Kit antes de construir `OcrResult`.
2. **Corregir clase de failure en portapapeles:** Crear `ClipboardFailure` o usar `Failure` genérico en lugar de `TextRecognitionFailure`.
3. **Agregar reintento simple:** Si `recognizedText.isEmpty`, reintentar una vez con el archivo original (sin upscale) o viceversa.

### Corto plazo (1 semana)

4. **Filtros de preprocesado:** Agregar conversión a grises y binarización básica antes del upscale.
5. **Umbral dinámico:** Calcular umbral basado en `devicePixelRatio`.
6. **Post-procesamiento numérico:** Agregar `OcrTextCorrector` para confusiones OCR comunes en campos numéricos.

### Mediano plazo (2-3 semanas)

7. **Pipeline de reintentos múltiples:** 4 intentos con diferentes preprocesados.
8. **ROI automático:** Detección de región de estadísticas en la captura.
9. **Feedback granular:** Estados intermedios en OcrBloc.
10. **Métricas de OCR:** Logging de tasa de éxito y tiempo por intento.

---

*Fin del análisis OCR. Continúe con `04-ui-navegacion-interfaz.md` para el análisis de interfaz y navegación.*
