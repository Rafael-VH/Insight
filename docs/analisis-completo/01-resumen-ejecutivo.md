# Informe de Revisión Completa — Proyecto Insight

**Fecha:** 2026-12-16  
**Proyecto:** Insight (Flutter + Google ML Kit OCR)  
**Alcance:** Código fuente, reconocimiento OCR, interfaz de usuario, navegación entre pantallas  
**Idioma del informe:** Español  

---

## Tabla de contenidos

1. [Resumen ejecutivo](#1-resumen-ejecutivo)  
2. [Análisis de código fuente](#2-analisis-codigo-fuente)  
3. [Reconocimiento de texto OCR](#3-ocr-reconocimiento-texto)  
4. [Interfaz de usuario y navegación](#4-ui-navegacion-interfaz)  
5. [Recomendaciones de optimización](#5-recomendaciones-optimizacion)  
6. [Plan de acción priorizado](#6-plan-de-accion-priorizado)  

---

## 1. Resumen ejecutivo

Insight es una aplicación Flutter 100% offline que utiliza Google ML Kit para extraer estadísticas de Mobile Legends desde capturas de pantalla y construir un historial de rendimiento con gráficos por modo de juego.

### Estado general

| Métrica | Valor |
|---------|-------|
| Arquitectura | Clean Architecture feature-first |
| Gestión de estado | BLoC + GetIt (DI) |
| Persistencia | shared_preferences (JSON serializado) |
| OCR | google_mlkit_text_recognition ^0.15.1 + preprocesado bicúbico 2x |
| Tests | 191/191 pasando |
| Análisis estático | 0 errores, 11 infos (pre-existentes) |
| Idioma UI | Español (hardcodeado, sin i18n) |

### Hallazgos críticos (requieren atención inmediata)

1. **Integridad de datos:** `local_storage_datasource.dart` borra todo el historial si el JSON está corrupto (líneas 88, 93).
2. **Permisos iOS faltantes:** `NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription` no están en `Info.plist` → crash al abrir cámara/galería.
3. **Doble guarda duplicada:** `upload_controller.dart:210-232` puede crear registros duplicados al tocar dos veces el FAB de guardar.
4. **Acoplamiento presentation→presentation:** `UploadBloc` depende directamente de `HistoryBloc`, violando los límites de Clean Architecture.
5. **OCR sin retry ni umbral de confianza:** No hay reintentos ni validación de calidad del reconocimiento.

### Áreas de mejora identificadas

- Optimización del preprocesado de imagen para OCR (umbral dinámico, filtros de contraste/binarización).
- Parser MLBB más robusto (anclaje de patrones, manejo de coma decimal, OCR de múltiples líneas).
- Navegación: falta historial de navegación profundo, breadcrumbs, y navegación nombrada (named routes).
- UI: falta feedback de progreso de OCR, validación en tiempo real, y estados vacíos más informativos.
- Código: 7 barriles `feature.dart` vacíos, 8 archivos de inyección vacíos, `core` depende de `features`.

---

## 2. Análisis de código fuente

Vea el archivo `02-analisis-codigo-fuente.md` para el detalle completo por capa y feature.

### Arquitectura detectada

```
lib/
├── core/                    # Utilidades, inyección, use cases compartidos
├── features/
│   ├── upload/              # Flujo de carga (OCR + parseo + guardado)
│   ├── ocr/                 # Reconocimiento de texto + preprocesado
│   ├── parser/              # Parser MLBB + validador
│   ├── history/             # Historial de sesiones
│   ├── navigation/          # BLoC de navegación
│   ├── settings/            # Configuración y tema
│   └── insights/            # Pantalla de detalle de sesión
└── main.dart                # Punto de entrada, DI, tema
```

### Problemas estructurales identificados

| Problema | Ubicación | Severidad |
|----------|-----------|-----------|
| `core` importa de `features` (inversión de dependencia) | `core/services/dialog_service.dart`, `core/usecases/copy_to_clipboard.dart` | Alta |
| `UploadBloc` depende de `HistoryBloc` (presentation→presentation) | `upload_bloc.dart:15` | Alta |
| 7 archivos `feature.dart` vacíos sin consumidor | `features/*/feature.dart` | Media |
| 7 archivos `*_injection.dart` vacíos (0 bytes) | `core/injection/` | Media |
| `StatsParser` usa estado estático mutable (`_extractionLog`, `_rawMatches`) | `mlbb_parser.dart:266-267` | Alta (no thread-safe) |
| `local_storage_datasource` no atómico + O(n²) import | `history_repository_impl.dart:203-221` | Crítica |

---

## 3. Reconocimiento de texto OCR

Vea el archivo `03-ocr-reconocimiento-texto.md` para el detalle completo.

### Implementación actual

- **Motor:** Google ML Kit Text Recognition (script latino)
- **Preprocesado:** Upscale 2x bicúbico cuando el lado corto < 800px, con corrección de orientación EXIF
- **Flujo:** Selección de imagen → preprocesado opcional → `textRecognizer.processImage()` → parseo MLBB → validación

### Fortalezas

- Preprocesado con upscale bicúbico (mejora texto pequeño)
- Corrección de orientación EXIF antes de redimensionar
- Manejo graceful de fallos (degrada a imagen original si falla el preprocesado)
- Limpieza de archivos temporales en `finally`

### Debilidades y oportunidades de mejora

| Área | Problema actual | Mejora recomendada |
|------|----------------|---------------------|
| Umbral de upscale | Fijo en 800px de lado corto | Umbral dinámico según densidad de pixels del dispositivo |
| Filtros de imagen | Solo upscale, sin binarización/contraste | Agregar binarización adaptativa, CLAHE, o filtro de nitidez antes del OCR |
| Retry | Ninguno | Reintentar con diferentes preprocesados si el resultado está vacío o bajo confianza |
| Umbral de confianza | No se evalúa | Filtrar bloques/lineas con baja confianza de ML Kit |
| Post-procesamiento | Ninguno | Corrección de caracteres OCR comunes (0↔O, 1↔I, 5↔S) en campos numéricos |
| Selección de ROI | Procesa imagen completa | Permitir recorte de región de interés antes del OCR |
| Múltiples pasadas | Una sola pasada | Pasadas múltiples con diferentes umbrales y fusión de resultados |

---

## 4. Interfaz de usuario y navegación

Vea el archivo `04-ui-navegacion-interfaz.md` para el detalle completo.

### Pantallas identificadas

| Pantalla | Ruta | Propósito |
|----------|------|-----------|
| Splash | `/` | Carga inicial de dependencias y tema |
| Inicio (UploadHomeScreen) | `/inicio` | Tarjetas de carga por modo de juego |
| Upload (UploadScreen) | `/upload` | Captura OCR por modo, parseo, validación, guarda |
| Historial (HistoryScreen) | `/historial` | Lista paginada, búsqueda, filtro, export/import |
| Configuración (SettingsScreen) | `/configuracion` | Tema, notificaciones, haptica, export/import/borrar todo |
| Detalle de sesión (SessionDetailScreen) | `/detalle` | Ver estadísticas de una sesión guardada |

### Navegación actual

- **Tipo:** `IndexedStack` con 3 pestañas (Inicio, Historial, Configuración) + `Navigator.push` para UploadScreen y SessionDetailScreen
- **Gestión de estado de navegación:** `NavigationBloc` con historial de índices (máximo 10)
- **Drawer:** `NavigationDrawer` con agrupación por secciones

### Problemas de navegación

| Problema | Impacto |
|----------|---------|
| No hay rutas nombradas (named routes) | Difícil navegación profunda y deep linking |
| `IndexedStack` mantiene todas las pantallas en memoria | Mayor consumo de RAM |
| No hay breadcrumbs ni indicador de ubicación | El usuario puede perder el contexto |
| UploadScreen se abre con `push`, no reemplaza la pila | Volver atrás desde upload requiere dos "back" |
| No hay navegación programática desde drawer con animación | Experiencia inconsistente |

### Problemas de UI

| Área | Problema |
|------|----------|
| Estados vacíos | Básicos, sin ilustraciones ni acciones guiadas claras |
| Feedback de OCR | Solo "Procesando..." sin progreso granular ni estimación de tiempo |
| Validación visual | Badge de completado/incompleto, pero sin resaltar campos específicos faltantes |
| Accesibilidad | Sin etiquetas semánticas (`Semantics`), sin contraste verificado en todos los temas |
| Responsive | Diseñado principalmente para móvil portrait; no se considera landscape o tablets |
| Idioma | Todo en español hardcodeado, sin soporte i18n/l10n |

---

## 5. Recomendaciones de optimización

Vea el archivo `05-recomendaciones-optimizacion.md` para el detalle completo.

### Código fuente

1. **Eliminar inversión de dependencia:** Mover `dialog_service.dart` y `copy_to_clipboard.dart` de `core` a la feature correspondiente o crear un `core/services` que no importe de `features`.
2. **Desacoplar UploadBloc de HistoryBloc:** Usar un evento o callback en lugar de dependencia directa.
3. **Eliminar estado estático mutable en StatsParser:** Convertir `_extractionLog` y `_rawMatches` en instanciados por parseo, no estáticos.
4. **Hacer atómico el guardado de historial:** Escribir a archivo temporal y renombrar, o usar transacciones.
5. **Eliminar archivos vacíos:** Los 7 barriles `feature.dart` y 7 archivos `*_injection.dart` vacíos.

### OCR

1. **Umbral dinámico:** Calcular el umbral de upscale basado en `window.devicePixelRatio`.
2. **Filtros pre-OCR:** Agregar conversión a grises, binarización adaptativa (Otsu), y filtro de nitidez (unsharp mask).
3. **Retry con fallback:** Si el texto reconocido está vacío, reintentar con diferentes preprocesados.
4. **Post-procesamiento numérico:** Corregir confusiones OCR comunes (0/O, 1/I/l, 5/S, 8/B) en campos numéricos del MLBB.
5. **Umbral de confianza:** Filtrar bloques con confianza baja de ML Kit antes del parseo.

### UI y navegación

1. **Rutas nombradas:** Implementar `GoRouter` o rutas con `onGenerateRoute` para navegación nombrada y deep linking.
2. **Feedback granular de OCR:** Barra de progreso, etapas (seleccionando → preprocesando → reconociendo → parseando → validando).
3. **Validación en tiempo real:** Resaltar campos faltantes con colores y sugerencias específicas.
4. **i18n:** Agregar soporte de internacionalización con el paquete `intl` ya declarado.
5. **Estados vacíos mejorados:** Ilustraciones, acciones sugeridas, y texto más descriptivo.

---

## 6. Plan de acción priorizado

Vea el archivo `06-plan-de-accion-priorizado.md` para el detalle completo con criterios de aceptación.

| Prioridad | Área | Acción | Esfuerzo estimado |
|-----------|------|--------|-------------------|
| P0 | Persistencia | Corregir borrado silencioso de historial en JSON corrupto | 1-2 días |
| P0 | iOS | Agregar permisos `NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription` | Medio día |
| P0 | OCR | Agregar umbral de confianza y post-procesamiento numérico | 2-3 días |
| P1 | Navegación | Implementar rutas nombradas (GoRouter) | 2-3 días |
| P1 | UI | Feedback granular de OCR (progreso por etapas) | 2-3 días |
| P1 | Código | Eliminar estado estático en StatsParser | 1 día |
| P2 | UI | Internacionalización (i18n) | 3-5 días |
| P2 | Código | Desacoplar UploadBloc de HistoryBloc | 1-2 días |
| P3 | Código | Eliminar archivos vacíos y barriles sin consumidor | Medio día |

---

## Archivos de este informe

```
docs/analisis-completo/
├── 01-resumen-ejecutivo.md      # Este archivo
├── 02-analisis-codigo-fuente.md  # Detalle por capa y feature
├── 03-ocr-reconocimiento-texto.md # Análisis profundo de OCR
├── 04-ui-navegacion-interfaz.md   # UI, UX y navegación
├── 05-recomendaciones-optimizacion.md # Mejoras técnicas concretas
└── 06-plan-de-accion-priorizado.md   # Plan con criterios de aceptación
```

---

*Este informe se genera a partir de la lectura directa de todo el código fuente en `lib/`, las dependencias en `pubspec.yaml`, y las auditorías previas existentes en `docs/auditoria/` y `docs/audict/`.*
