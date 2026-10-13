# OCR móvil on-device — investigación (TEMPORAL, no commitear)

Fecha: 2026-09-26. Contexto: `google_mlkit_text_recognition` falla/omite números (sobre todo dígitos sueltos, altos, o en UI de juegos). La app ya es 100% local; la investigación es para reemplazar o mejorar el motor, manteniendo on-device (navegador o CPU del celular).

## Idiomas (ES / EN / PT + otros)

- ES, EN y PT son **escritura latina** → un solo modelo cubre los tres en cualquier motor:
  - **ML Kit Latin** (el actual): cubre es, pt, en + indonesio, vietnamita, filipino, francés, alemán... todo script latino.
  - **PP-OCRv5**: `latin_PP-OCRv5_mobile_rec` (14MB, ~84.7% latín) cubre ES/EN/PT + 40+ idiomas latinos (indonesio, vietnamita, tagalo, turco, catalán...) + números. Su diccionario incluye acentos completos (á é ã ç ñ õ...).
- **Scripts NO latinos** (thai, chino, coreano, cirílico, árabe, japonés) requieren modelos separados por escritura:
  - ML Kit v2: librerías aparte por script (Thai, Chinese, Japanese, Korean, Devanagari) — se corren en paralelo.
  - PP-OCRv5: modelos `th_` / `ch_` / `korean_` / `cyrillic_` / `arabic_` rec.
- Los **números son agnósticos al idioma**: el problema de dígitos es del motor (ML Kit), no del diccionario.

## Asia — idiomas de los mercados donde más se juega MLBB

Mercados principales (por base de jugadores) y su cobertura por motor:

| Mercado | Idioma | Escritura | ML Kit Latin | PP-OCRv5 latin | PP-OCRv5 dedicado |
|---|---|---|---|---|---|
| Indonesia | Bahasa Indonesia | Latina | ✓ | ✓ | — |
| Filipinas | Filipino/Tagalog | Latina | ✓ | ✓ | — |
| Malasia | Malayo | Latina | ✓ | ✓ | — |
| Vietnam | Vietnamita | Latina (diacríticos) | ✓ | ✓ | — |
| Singapur | Inglés (UI) | Latina | ✓ | ✓ | — |
| Tailandia | Tailandés | Tailandesa | ✗ | ✗ | `th_PP-OCRv5_mobile_rec` ✓ |
| Myanmar | Birmano | Myanmar | ✗ | ✗ | ✗ |
| Camboya | Jemer | Khmer | ✗ | ✗ | ✗ |
| Laos | Lao | Lao | ✗ | ✗ | ✗ |

Conclusiones:

- **Los 5 mayores mercados (ID, PH, MY, VN, SG) son escritura latina** → un solo modelo latino cubre la gran mayoría del player base.
- **Tailandia (top-5) no la cubre ML Kit en absoluto**: v2 solo reconoce Latin, Chinese, Devanagari, Japanese y Korean. PP-OCRv5 sí cubre thai (`th_PP-OCRv5_mobile_rec`, 82.7%). → Si puede aparecer thai, **PP-OCRv5 gana por eliminación**.
- **Myanmar, Camboya y Laos: sin opción on-device** con ninguno de estos motores (ni ML Kit ni PP-OCRv5 tienen birmano/jemer/lao). Alternativas: ignorar esas líneas, o mandar solo esas capturas a un VLM/nube.
- Los **números (0-9) son siempre dígitos arábigos en la UI de MLBB**, independientes del idioma local.

## Diagnóstico de ML Kit (por qué falla)

- Debilidad conocida y documentada de ML Kit: dígitos individuales y números dispersos → los confunde con letras. Reportes: googlesamples/mlkit#325 (single digit), SO 71353813, SO 56144496, SO 78120668 (números en relieve/tarjetas).
- Regla oficial de Google: cada carácter debe tener **al menos 16×16 px** (ideal 24×24). Si el screenshot baja esa resolución, ML Kit degrada.
- El motor es inestable a cambios de pocos píxeles (shift) en casos límite (googlesamples/mlkit#561).

**Consecuencia**: antes de cambiar de motor, el fix más barato es preprocesar — upscale para que cada dígito tenga ≥24px de alto, escala de grises/contraste, y recortar la zona. Puede resolver el caso sin tocar el engine.

## Alternativas (ordenadas por seriedad para este caso)

### 1. PP-OCRv5 (PaddleOCR) + ONNX Runtime — la recomendación real

Es el OCR on-device más exacto disponible, y ahora llega a Flutter por varios caminos:

| Paquete | Plataforma | Modelos | Estado |
|---|---|---|---|
| `paddle_ocr_flutter` (pub.dev, 0.0.3, abr/2026) | Android arm64 (minSdk 24) | PP-OCRv5 mobile ONNX **bundled en el plugin**: det 4.6MB + rec 16MB + cls 571KB | iOS aún no |
| `flutter_paddle_ocr` (pub.dev, 0.0.2, abr/2026) | Android/iOS (PaddleLite v2.10) + Web (paddleocr-js) | Móvil: PP-OCRv2/v3 slim (v5 aún no en .nb); Web: PP-OCRv5 | Roadmap v0.3 → ONNX Runtime |
| `ente/mobile_ocr` (github.com/ente/mobile_ocr) | Android (ONNX PP-OCRv5: DB det + SVTR_LCNet + CTC) + iOS (Apple Vision) | ~20MB descargados on-demand de models.ente.io, cache con SHA-256 | Producción en ente Photos |
| `pdf_ocr_ondevice` (pub.dev, 4.0.0, jun/2026) | Android/iOS/macOS/Windows/Linux (FFI onnxruntime) | PP-OCRv5 mobile ~21MB, descarga única con SHA-256 | Orientado a PDFs, pero el engine es reutilizable |

Detalle relevante: PP-OCRv5 incluye **clasificación de ángulo (cls)** para crops rotados — útil si el screenshot trae texto inclinado.

**Verificado en fuente (2026-09-27)**:
- `paddle_ocr_flutter` (pub.dev): claims confirmados; **modelos bundled** (~21MB dentro del plugin; `init({modelDir, labelPath})` permite override). Señal de adopción casi nula: **0 likes, 68 descargas, uploader no verificado**.
- `ente/mobile_ocr` (**no está en pub.dev — 404, es git-only**; verificado en GitHub): `prepareModels()` descarga ~20MB de `models.ente.io` con SHA-256, cache bajo `context.filesDir/assets/mobile_ocr/`, offline después del primer uso; `detectText(imagePath)` → `TextBlock {text, confidence, points, boundingBox}`; el README documenta el flujo con `image_picker` de gallery (ídem Insight).
- **CAVEAT LATÍN (aplica a ambos)**: diccionario Chino+Inglés (18,383 chars) — los **dígitos van bien**, pero la cobertura de **acentos latinos (á é í ó ú ñ ç ã)** no está garantizada. Probar con screenshots reales de stats antes de comprometer el motor. Si falla: `paddle_ocr_flutter` permite apuntar `modelDir/labelPath` a `latin_PP-OCRv5_mobile_rec`.

### 2. text_sight (github.com/LahaLuhem/text_sight) — verificado 1.0.0

- Plugin Flutter: **iOS = Apple Vision** (cero GoogleMLKit), **Android = ML Kit v2 Latin** (el MISMO motor que ya usa Insight — NO mejora la exactitud de números en Android).
- One-shot sin cámara: `TextSight.recognizePath(path)` / `recognizeImage(bytes)` — sin permiso, corre en cualquier lado. Android API 24+, iOS 15+.
- Android: modelo de Play Services descargado en primer uso (stub ~260KB en APK), warm-up con `TextSightModel.ensureReady()`; manifest ya viene configurado.
- Resultados: `RecognizedLine` con texto + box normalizado [0,1] + confidence.
- Madurez: v1.0.0 ~2026-09 (muy nuevo, 3 stars, uploader no verificado) — para iOS futuro es candidato; para el problema actual de números en Android no aporta.

### 3. Navegador (si la app web es una opción)

- **tesseract.js** (WASM): funciona 100% en el navegador, pero la exactitud es la misma que Tesseract (no mejora el modelo; Scribe.js = fork con modelos mejores + PDF).
- **Transformers.js** (Hugging Face): corre modelos (p.ej. TrOCR) directamente en el navegador, sin servidor. CPU. Más pesado.

## Recomendación

1. **Preprocesar el screenshot ANTES de cualquier motor (obligatorio — ahora con evidencia)**: las capturas reales miden 1023x632 px con caracteres de 10-30px (avg 15px, 60/88 palabras <16px) — por debajo del mínimo de ML Kit (16px, ideal 24px). Upscale 2x (→ dígitos ~28-32px) + gris/contraste.
2. **Re-testear ML Kit con el screenshot preprocesado.** Si con buena resolución sigue fallando → migrar a PP-OCRv5 + ONNX — `paddle_ocr_flutter` (Android, ya armado) o `ente/mobile_ocr` (Android+iOS, del equipo de ente Photos, en producción). iOS puro → `text_sight` (Apple Vision).
3. Web como plan C: tesseract.js.

## Decisión de plataforma (2026-09-26)

- Target: **Android primero**; iOS y Web en el futuro (por eso la abstracción de motor vale la pena).
- **Package elegido: `ente/mobile_ocr`** (git de ente-io): Android PP-OCRv5 ONNX hoy, iOS = Apple Vision gratis cuando llegue (sin modelos que mantener), descarga de modelos ~20MB con SHA-256 manejada por el package. En producción en ente Photos.
- Alternativa si no se quiere git-dep ni descarga: `paddle_ocr_flutter` (pub.dev, Android-only, modelos ~21MB bundled; override de `modelDir/labelPath` soportado).

## Smoke test con capturas reales (2026-09-27)

Fuente: `docs/muestra/` — 2 JPG de cuenta personal (temporadaActual.jpg, todasLasTemporadas.jpg), 1023x632 px @ 72 DPI.
Método: OCR nativo de Windows (`Windows.Media.Ocr`, es-ES) como motor de referencia + medición de alto de caracteres (bounding boxes por palabra).

Resultados:

- **Alto de caracteres: avg 15px, min 10px, max 30px; 60/88 palabras < 16px en ambas capturas.** → TODAS están bajo el mínimo de ML Kit (16px/carácter, ideal 24px). Los dígitos de la columna de stats miden 14-16px, justo en el umbral de fallo.
- **El texto es legible a esta resolución**: Windows OCR leyó casi todo bien, incluidos acentos — "Daño Infligido Máx.", "Daño Recibido Máx. / Min", "Participación en Equipo 49,2%", "Héroe", KDA 3.52, 4106, 3797. O sea: el motor de referencia rinde y ML Kit queda demostrablemente peor a este tamaño.
- **La resolución afecta a TODOS los motores**: Windows OCR también confundió "1" → "I" ("Daño a Torre 1 Partida" → "Torre I Partida"), "63,33%" → "63.330/0", "47,2%" → "472%".

Conclusión → orden corregido:
1. **Preprocesar es obligatorio y previo a decidir el motor** (upscale 2x → 2046x1264, dígitos ~28-32px; gris/contraste). Puede revivir a ML Kit sin cambiar nada.
2. Re-testear ML Kit preprocesado; solo si sigue fallando → PP-OCRv5.
3. Pendiente: confirmar si las capturas salen así del flujo real de la app (emulador/landscape) o son export de escritorio — en un device real (1080x2400 portrait) la resolución es mayor y puede no necesitar upscale.

**CONFIRMADO (2026-09-27)**: el usuario aclaró que la imagen 1023x632 es la que genera el propio juego (opción "compartir captura", para Telegram) — **es el input real de producción**, no un artefacto del emulador. El smoke test es representativo.

### Test de preprocesado (2026-09-27, mismo motor de referencia — Windows OCR es-ES)

Variantes probadas sobre las 2 capturas: (`upscale2x` = bicúbico 2x) y (`upscale2x_gray` = 2x + gris + contraste 1%).

| Variante | charH avg | <16px | Resultado |
|---|---|---|---|
| Original | 15px | 60/88 | dígitos dudosos en el borde |
| **upscale2x** | **30px (min 20, max 59)** | **0** | **número perfectos: 30, 5, 6209, 802, 16324, 4106, 4.70, 3797, 1932, 212, 35, 1486, 10994, 1246, 20348, KDA 3.52/2.72** |
| upscale2x_gray | 30px (min 12) | 4 | **peor**: ruido nuevo ("N C ANC", "Tem radas", "L Clasificatoria") |

Conclusiones del test:
- **Upscale 2x bicúbico SOLO es el preprocesado ganador** — sin grayscale ni contraste (añaden ruido; ahorra código).
- Los acentos siguen leyéndose bien a 2x ("Daño", "Máx.", "Héroe", "Participación") → el riesgo de dict latino es bajo también para ML Kit Latin.
- Lo que queda post-2x es ambigüedad de puntuación/glyph, no dígitos faltantes: "Daño a Torre 1 Partida" → a veces "1" a veces "/" (glyph fino); "49,2%" → "49.2%". → problema de parsing/normalización, no de motor.
- Windows OCR ≠ ML Kit: el test valida la RESOLUCIÓN (zona segura ≥24px y texto legible), pero el comportamiento final de ML Kit con estas imágenes se confirma solo en device (app real).

## Links

- https://pub.dev/packages/paddle_ocr_flutter
- https://pub.dev/packages/flutter_paddle_ocr
- https://github.com/ente/mobile_ocr
- https://pub.dev/packages/pdf_ocr_ondevice
- https://github.com/LahaLuhem/text_sight
- https://github.com/iFleey/PPOCRv5-Android (demo Android PP-OCRv5 + LiteRT)
- https://github.com/naptha/tesseract.js
- https://huggingface.co/docs/transformers.js
- https://developers.google.com/ml-kit/vision/text-recognition/v2/android (guía calidad de imagen)