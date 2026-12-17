# Análisis de Interfaz de Usuario y Navegación

Este documento analiza todas las pantallas, la navegación entre ellas, la experiencia de usuario, y las oportunidades de mejora en la interfaz del proyecto Insight.

---

## 1. Inventario de pantallas

| Pantalla | Archivo | Ruta lógica | Propósito |
|----------|---------|-------------|-----------|
| Splash | `core/presentation/splash/splash_screen.dart` | `/` | Carga inicial de dependencias y tema |
| Inicio | `features/upload/presentation/screens/home/upload_home_screen.dart` | `/inicio` | Tarjetas de carga por modo de juego, consejos de captura |
| Upload | `features/upload/presentation/screens/upload/upload_screen.dart` | `/upload` | Captura OCR por modo, parseo, validación, guarda |
| Historial | `features/history/presentation/screens/history_screen.dart` | `/historial` | Lista paginada, búsqueda, filtro, export/import |
| Configuración | `features/settings/presentation/screens/settings_screen.dart` | `/configuracion` | Tema, notificaciones, haptica, export/import/borrar todo |
| Detalle sesión | `features/insights/presentation/screens/details/session_detail_screen.dart` | `/detalle` | Ver estadísticas de una sesión guardada |

---

## 2. Arquitectura de navegación actual

### Tipo de navegación

- **Pestañas principales (3):** `IndexedStack` en `MainScreen` con Inicio, Historial, Configuración
- **Navegación push:** `UploadScreen` y `SessionDetailScreen` se abren con `Navigator.push()`
- **Drawer lateral:** `NavigationDrawer` con agrupación por secciones (General, App)
- **Gestión de estado:** `NavigationBloc` con historial de índices (máximo 10 entradas)

### Flujo de navegación típico

```
Splash → MainScreen (Inicio)
  ├── Inicio → (tocar tarjeta) → UploadScreen
  │       └── (guardar) → HistoryScreen (recarga automática)
  ├── Historial → (tocar sesión) → SessionDetailScreen
  │       └── (opciones) → Renombrar / Eliminar / Exportar / Importar
  └── Configuración → (cambios) → Se persisten inmediatamente
```

### Problemas de navegación

| Problema | Descripción | Severidad |
|----------|-------------|-----------|
| No hay rutas nombradas | Navegación solo por índice y `push` directo. Imposible deep linking o navegación programática desde notificaciones. | Alta |
| `IndexedStack` mantiene 3 pantallas en memoria | Todas las pestañas están instanciadas simultáneamente. Consumo de RAM innecesario si las pantallas son pesadas. | Media |
| UploadScreen abre con `push` | Al volver desde upload, el usuario pasa por MainScreen antes de llegar al historial. Flujo poco directo. | Media |
| No hay breadcrumbs | El usuario no sabe en qué contexto está dentro de pantallas anidadas. | Media |
| Historial de navegación limitado a 10 | `_history.removeAt(0)` cuando supera 10. Suficiente para 3 pestañas, pero limitado para navegación profunda. | Baja |
| `BlocProvider.value` para HistoryBloc en main.dart | `main.dart` conoce detalles internos de features (acoplamiento). | Media |

---

## 3. Análisis pantalla por pantalla

### 3.1 Splash Screen

**Archivo:** `lib/core/presentation/splash/splash_screen.dart`

- Muestra indicador de carga mientras se inicializan dependencias
- Colores: verde (`0xFF059669`)
- **Problema:** Si `di.init()` falla, la app muestra error pero no hay pantalla de error dedicada ni opción de reintento.

### 3.2 Inicio (UploadHomeScreen)

**Archivo:** `lib/features/upload/presentation/screens/home/upload_home_screen.dart` (638 líneas)

- Hero header con gradiente y círculos decorativos
- Dos tarjetas de carga: "Total" (1 imagen) y "Por modos" (3 imágenes: Ranked, Clásica, Coliseo)
- Sección de consejos de captura (3 tips con iconos)
- **Fortalezas:** Diseño visual cuidado, tipografía clara, jerarquía visual buena
- **Debilidades:**
  - Estadísticas decorativas hardcodeadas ("28 Campos OCR", "4 Modos", "100% Automático") — no reflejan datos reales
  - No hay indicador de cuántas sesiones guardadas existen
  - No hay acceso rápido a sesiones recientes desde el inicio

### 3.3 Upload (UploadScreen)

**Archivo:** `lib/features/upload/presentation/screens/upload/upload_screen.dart` (277 líneas + widgets)

- Tarjetas por modo de juego con zona de imagen, estado de procesamiento, y botones galería/cámara
- Badge de validación (completada/incompleta/pendiente)
- FAB de guardar con estados: guardar, guardar con datos incompletos, guardando...
- Diálogo de resumen de validación
- **Fortalezas:**
  - Feedback visual claro por modo (color, badge, estado)
  - Zona de imagen con overlay de éxito (check verde)
  - Botones de reemplazar imagen cuando ya hay una cargada
  - FAB deshabilitado durante guardado (previene doble clic visualmente, aunque no lógicamente — ver problema P0 en código)
- **Debilidades:**
  - No hay barra de progreso de OCR (solo "Procesando...")
  - No hay preview de la imagen con zoom
  - No hay indicador de qué campos faltan específicamente
  - El diálogo de validación es separado, no integrado en la tarjeta

### 3.4 Historial (HistoryScreen)

**Archivo:** `lib/features/history/presentation/screens/history_screen.dart` (668 líneas)

- Hero section con métricas globales (total sesiones, win rate promedio, KDA promedio)
- Barra de búsqueda con filtrado en tiempo real
- Barra de filtros (ordenar por fecha/nombre, ascendente/descendente)
- Tarjeta "Más reciente" destacada
- Lista paginada (10 por página) con scroll infinito
- Estados vacío y error bien diseñados
- **Fortalezas:**
  - Búsqueda y filtrado funcionales
  - Paginación eficiente
  - Tarjeta destacada para la sesión más reciente
  - Menú de opciones por sesión (renombrar, eliminar)
- **Debilidades:**
  - No hay ordenamiento por modo de juego o rango de fechas
  - No hay agrupación visual por mes/año
  - No hay selección múltiple para operaciones en lote
  - No hay vista de gráficos/tendencias (solo lista)

### 3.5 Configuración (SettingsScreen)

**Archivo:** `lib/features/settings/presentation/screens/settings_screen.dart` (156 líneas + widgets)

- Lista de opciones de configuración (tema, notificaciones, haptica, auto-guardado, estilo de snackbar)
- Selector de tema personalizado
- Diálogos de exportar, importar, eliminar todo
- **Fortalezas:**
  - Todas las opciones tienen estado persistente
  - Diálogos de confirmación para acciones destructivas
  - Soporte para tema claro/oscuro
- **Debilidades:**
  - `_SettingsHeroCard` no utilizado (código muerto)
  - No hay sección de información de la app (versión, build, términos)
  - No hay opción de restablecer a valores predeterminados fácilmente accesible (oculto en un diálogo)

### 3.6 Detalle de sesión (SessionDetailScreen)

**Archivo:** `lib/features/insights/presentation/screens/details/session_detail_screen.dart`

- Tabs por modo de juego (si hay más de uno)
- Banda de identidad de sesión con fecha
- Estadísticas detalladas por modo
- **Fortalezas:**
  - Navegación por tabs entre modos
  - Formato de fecha legible
- **Debilidades:**
  - `_activeStat` puede lanzar `RangeError` si `_stats` cambia mientras el tab está activo
  - No hay gráfico visual de tendencias (solo números)
  - No hay opción de compartir sesión individual
  - No hay comparación con sesiones anteriores

---

## 4. Análisis de componentes UI compartidos

### Widgets reutilizables identificados

| Widget | Archivo | Usado en | Estado |
|--------|---------|----------|--------|
| UploadModeCard | `upload/widgets/upload_mode_card.dart` | UploadScreen | Activo |
| UploadParsedResults | `upload/widgets/upload_parsed_results.dart` | UploadScreen | Activo |
| UploadValidationSummaryDialog | `upload/widgets/upload_validation_summary_dialog.dart` | UploadScreen | Activo |
| HistoryListCard | `history/widgets/history_list_card.dart` | HistoryScreen | Activo |
| HistoryLatestCard | `history/widgets/history_latest_card.dart` | HistoryScreen | Activo |
| HistoryHeroSection | `history/widgets/history_hero_section.dart` | HistoryScreen | Activo |
| HistorySearchBar | `history/widgets/history_search_bar.dart` | HistoryScreen | Activo |
| HistoryFilterBar | `history/widgets/history_filter_bar.dart` | HistoryScreen | Activo |
| SettingsContent | `settings/widgets/settings_content.dart` | SettingsScreen | Activo |
| ThemeSelectorWidget | `settings/widgets/theme_selector_widget.dart` | SettingsContent | Activo |
| MainNavigationDrawer | `navigation/widgets/main_navigation_drawer.dart` | MainScreen | Activo |
| DialogService | `core/services/dialog_service.dart` | Global | Activo |

### Widgets sin consumidor (código muerto)

Según auditoría previa:
- `SessionSummaryCard`
- `AppInfoBanner`
- `ErrorStateWidget`
- `EmptyStateWidget`

---

## 5. Experiencia de usuario (UX)

### Flujo de captura OCR

1. Usuario abre la app → ve Inicio
2. Toca tarjeta de modo (Total o Por modos)
3. Se abre UploadScreen con tarjetas por modo
4. Toca "Galería" o "Cámara" en una tarjeta
5. Selecciona/toma foto
6. Se muestra "Procesando..." (sin progreso granular)
7. Se muestra resultado con badge verde/rojo
8. Repite para otros modos (si es "Por modos")
9. Toca FAB "Guardar estadísticas"
10. Se guarda y vuelve al historial

### Puntos de fricción

| Paso | Fricción | Mejora |
|------|----------|--------|
| Paso 5 | No hay preview de la imagen antes de OCR | Agregar preview con opción de recortar |
| Paso 6 | Solo "Procesando..." sin indicador de progreso | Barra de progreso por etapas (seleccionando → preprocesando → reconociendo → parseando) |
| Paso 7 | Badge genérico sin decir qué campos faltan | Resaltar campos específicos faltantes en la tarjeta |
| Paso 9 | No hay confirmación antes de guardar | Diálogo de confirmación opcional |
| General | Todo en español hardcodeado | Agregar i18n para otros idiomas |

### Accesibilidad

- No hay etiquetas `Semantics` en widgets clave
- No se verifica contraste de color en todos los temas
- No hay soporte para tamaños de fuente dinámicos del sistema (algunos usan `fontSize` fijo)
- No hay navegación por teclado/teclas de acceso rápido

---

## 6. Recomendaciones de UI y navegación

### Navegación (alta prioridad)

1. **Implementar rutas nombradas:** Usar `GoRouter` o `onGenerateRoute` para permitir deep linking y navegación programática.
2. **Reemplazar IndexedStack:** Usar `Navigator` con páginas individuales o `Offstage` para solo montar la pantalla activa.
3. **Agregar breadcrumbs:** Mostrar la ruta actual en pantallas anidadas (ej. "Historial > Detalle de sesión").
4. **Navegación desde notificaciones:** Permitir abrir directamente una sesión desde una notificación push.

### UI (alta prioridad)

5. **Feedback granular de OCR:** Estados intermedios en OcrBloc con porcentaje de progreso.
6. **Validación visual por campo:** Resaltar en rojo los campos faltantes y mostrar sugerencias específicas.
7. **Preview de imagen con zoom:** Permitir ver la imagen capturada antes y después del OCR.
8. **Estados vacíos mejorados:** Ilustraciones, acciones sugeridas, texto más descriptivo.

### UI (prioridad media)

9. **Internacionalización (i18n):** Usar el paquete `intl` ya declarado para soportar inglés y español.
10. **Gráficos en historial:** Agregar visualización de tendencias (win rate a lo largo del tiempo).
11. **Selección múltiple:** Operaciones en lote (eliminar, exportar varias sesiones).
12. **Accesibilidad:** Agregar `Semantics` y verificar contraste WCAG AA.

### UX (prioridad media)

13. **Confirmación antes de guardar:** Diálogo opcional para prevenir guarda accidentales.
14. **Auto-completado de nombre:** Sugerir nombre de sesión basado en fecha y modos.
15. **Pull-to-refresh:** En historial y inicio para recargar datos.

---

*Fin del análisis de UI y navegación. Continúe con `05-recomendaciones-optimizacion.md` para las recomendaciones técnicas detalladas.*
