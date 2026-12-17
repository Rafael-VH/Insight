# 📊 Insight

<div align="center">

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Google ML Kit](https://img.shields.io/badge/Google%20ML%20Kit-4285F4?style=for-the-badge&logo=google&logoColor=white)](https://developers.google.com/ml-kit)
[![Clean Architecture](https://img.shields.io/badge/Clean%20Architecture-BLoC-blueviolet?style=for-the-badge)](https://bloclibrary.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

</div>

<div align="center">

**Convierte tus capturas de pantalla de Mobile Legends en datos reales al instante.**

Insight es una aplicación móvil 100 % offline que utiliza OCR (Reconocimiento Óptico de Caracteres) para escanear las pantallas de estadísticas de Mobile Legends, extraer automáticamente todos los datos numéricos y construir un historial de rendimiento detallado — sin necesidad de escribir nada a mano.

[🇺🇸 Versión en inglés](README_EN.md)

</div>

---

## 🎯 ¿Qué hace Insight?

Insight transforma tus capturas de pantalla de Mobile Legends en estadísticas estructuradas que puedes consultar, comparar y guardar para siempre. No más notas a mano ni cálculos manuales: la app lee la imagen, extrae los números y los guarda en tu historial personal.

### Flujo de trabajo en 4 pasos

```text
┌─────────────┐     ┌──────────────────┐     ┌────────────────────┐     ┌──────────────┐
│   PASO 1    │     │     PASO 2       │     │      PASO 3        │     │   PASO 4     │
│             │     │                  │     │                    │     │              │
│  📸 CAPTURA │────▶│  EXTRACCIÓN OCR  │────▶│  VALIDACIÓN        │────▶│  HISTORIAL   │
│             │     │                  │     │                    │     │              │
│  Toma una   │     │  Google ML Kit   │     │  StatsValidator    │     │  Guardado    │
│  captura    │     │  lee el texto    │     │  valida cada       │     │  con gráficos│
│  de tu      │     │  y lo convierte  │     │  campo como        │     │  para        │
│  pantalla   │     │  en un objeto    │     │  crítico u         │     │  consultar   │
│  de MLBB    │     │  PlayerPerformance│     │  opcional y        │     │  en cualquier│
│             │     │  PlayerPerformance│     │  calcula el %      │     │  momento     │
└─────────────┘     └──────────────────┘     └────────────────────┘     └──────────────┘
```

### 📱 Dos modos de captura

Insight se adapta a cómo tengas tus capturas:

| Modo | Imágenes | Cuándo usarlo |
| :--- | :--- | :--- |
| **Total** | 1 imagen | Cuando tienes una sola captura con el resumen general de todas tus partidas |
| **Por modos de juego** | 3 imágenes | Cuando quieres cargar por separado **Clasificatoria, Clásica y Coliseo** para comparar tu rendimiento en cada modalidad |

---

## 📊 Estadísticas que rastrea

Insight extrae **28 campos por cada modo de juego**, organizados en tres categorías:

### 🎯 Estadísticas principales

| Campo | Descripción |
| :--- | :--- |
| **Partidas Totales** | Número total de partidas jugadas |
| **Tasa de Victorias** | Porcentaje de victorias (ej. `59.29%`) |
| **MVP** | Veces nombrado Jugador Más Valioso |

### ⚡ Rendimiento por partida

| Campo | Descripción |
| :--- | :--- |
| **KDA** | Ratio Kills / Deaths / Assists |
| **Participación en Equipo** | % de participación en peleas de equipo |
| **Oro / Min** | Oro promedio generado por minuto |
| **Daño a Héroe / Min** | Daño promedio infligido a héroes por minuto |
| **Muertes / Partida** | Promedio de muertes por partida |
| **Daño a Torre / Partida** | Daño promedio a estructuras por partida |

### 🏆 Logros y récords históricos

| Campo | Campo | Campo |
| :--- | :--- | :--- |
| **Legendario** | **Savage** | **Maniac** |
| **Asesinato Triple** | **Asesinato Doble** | **MVP Perdedor** |
| **Asesinatos Máx.** | **Asistencias Máx.** | **Racha de Victorias Máx.** |
| **Primera Sangre** | **Daño Causado Máx./min** | **Daño Tomado Máx./min** |
| **Oro Máx./min** | — | — |

---

## ✨ Características principales

### 🔍 Motor OCR inteligente con validación

El texto extraído por Google ML Kit pasa por `StatsParser`, un motor de expresiones regulares con múltiples patrones alternativos por campo para tolerar las variaciones que el OCR puede introducir. Luego, `StatsValidator` clasifica cada campo como **crítico** u **opcional** y calcula un porcentaje de completitud con recomendaciones específicas.

### 🎮 Cuatro modos de juego independientes

Cada sesión puede contener estadísticas de hasta cuatro modos, detectados automáticamente por el texto reconocido:

- **Todas las Temporadas**
- **Todas las Temporadas Clasificatoria**
- **Todas las Temporadas Clásica**
- **Todas las Temporadas Coliseo**

### 📈 Gráficos interactivos por modo

Visualiza tu rendimiento con cuatro visualizaciones por modo de juego:

| Gráfico | Qué muestra |
| :--- | :--- |
| **Gauge de Win Rate** | Tu porcentaje de victorias (verde/amarillo/rojo) |
| **Barras de Rendimiento** | KDA, participación en equipo, oro por minuto |
| **Radar de Logros** | Legendario, Savage, Maniac y más |
| **Torta de Economía** | Oro, daño a héroes y daño a torres |

### 📚 Historial con búsqueda y paginación

Busca en tiempo real, ordena por fecha o nombre, y navega paginadamente por todas tus sesiones guardadas.

### 💾 Exportación e importación

Exporta tus sesiones a archivo `.json` y úsalas en cualquier dispositivo. También puedes importar copias de seguridad para no perder nunca tu historial.

### 🎨 Apariencia y navegación

- **Drawer lateral** con agrupación por secciones (General, App)
- **3 destinos principales**: Inicio, Historial y Configuración
- **6 temas de color**: Esmeralda, Violeta, Azul Océano, Carmesí, Ámbar y Rosa
- **Soporte para modo claro y oscuro**

---

## 🛠 Tecnología

| Librería | Versión | Rol en la app |
| :--- | :--- | :--- |
| **Flutter / Dart** | `>=3.10.3` | Framework multiplataforma principal |
| **Google ML Kit** | `^0.15.1` | Motor OCR para reconocer texto en imágenes |
| **flutter_bloc** | `^9.1.1` | Gestión de estado reactiva |
| **GetIt** | `^9.2.1` | Inyección de dependencias |
| **shared_preferences** | `^2.5.4` | Almacenamiento local persistente |
| **fl_chart** | `^1.2.0` | Gráficos y visualizaciones |
| **image_picker** | `^1.2.1` | Acceso a cámara y galería |
| **file_picker** | `^10.3.10` | Selección de archivos JSON |
| **share_plus** | `^12.0.1` | Compartir archivos exportados |
| **equatable** | `^2.0.8` | Comparación estructural de objetos |

---

## 🏗 Arquitectura

El proyecto sigue **Clean Architecture** dividida en módulos funcionales (`features`), con separación clara entre capas de datos, dominio y presentación.

### Estructura de carpetas

```text
lib/
├── core/
│   ├── errors/               # Clases de fallos de la app
│   ├── injection/            # Inyección de dependencias (GetIt)
│   ├── presentation/         # Pantalla de splash
│   ├── services/             # Servicios compartidos (diálogos)
│   └── usecases/             # Casos de uso transversales
│
└── features/
    ├── navigation/           # Navegación lateral y flujo principal
    ├── ocr/                  # Reconocimiento de texto con ML Kit
    ├── parser/               # Motor de extracción y validación de stats
    ├── upload/               # Flujo de carga y procesamiento post-OCR
    ├── history/              # CRUD de sesiones y persistencia
    ├── settings/             # Preferencias, temas y gestión de datos
    └── insights/             # Análisis y gráficos de sesiones
```

### BLoCs principales

| BLoC | Responsabilidad |
| :--- | :--- |
| **NavigationBloc** | Gestiona las 3 pestañas del menú lateral y badges |
| **HistoryBloc** | CRUD completo y persistencia del historial |
| **UploadBloc** | Orquestación del flujo de guardado post-OCR |
| **OcrBloc** | Ciclo de vida del procesamiento de imágenes |
| **SettingsBloc / ThemeBloc** | Configuración global y apariencia |

### Diagrama de arquitectura

```mermaid
graph TD
    A[Usuario] --> B[UploadScreen / Cámara/Galería]
    B --> C[OcrBloc / Google ML Kit]
    C --> D[StatsParser / StatsValidator]
    D --> E[UploadBloc]
    E --> F[SharedPreferences / Historial]
    E --> G[HistoryBloc]
    G --> H[HistoryScreen / Detalle]
    H --> I[SettingsBloc / Tema]
    
    subgraph Capa de Presentación
    B
    H
    I
    end
    
    subgraph Capa de Dominio
    C
    D
    E
    G
    end
    
    subgraph Capa de Datos
    F
    end
```

---

## 🚀 Instalación y uso

### Requisitos

- Flutter SDK `>=3.10.3`
- Android `minSdk 21`
- iOS `10.0+`

### Pasos para ejecutar

```bash
# 1. Clona el repositorio
git clone https://github.com/rafae/Insight.git

# 2. Ingresa al directorio
cd Insight

# 3. Instala dependencias
flutter pub get

# 4. Ejecuta la app
flutter run
```

---

## 🤝 Contribuir

Las contribuciones son bienvenidas. Si encuentras un bug o tienes una idea para mejorar Insight:

1. Haz un **fork** del repositorio
2. Crea una rama con tu feature: `git checkout -b feature/nombre`
3. Haz commit de tus cambios: `git commit -m 'feat: descripción'`
4. Haz push a la rama: `git push origin feature/nombre`
5. Abre un Pull Request

---

## 📄 Licencia

Este proyecto está bajo la licencia **MIT**. Consulta el archivo [`LICENSE`](LICENSE) para más detalles.

---

## 📌 Versionado

Insight utiliza el formato `MAJOR.MINOR.PATCH` (ejemplo `1.0.0`):

| Número | Nombre | Cuándo se incrementa | Ejemplo |
| :--- | :--- | :--- | :--- |
| **1** | MAJOR | Versión estable y funcional principal. Solo para versiones estables importantes. | `1.0.0` |
| **1** | MINOR | Cambios importantes: arreglos de bugs, nuevas funciones, o cambios que afectan uno o varios módulos. | `1.1.0` |
| **1** | PATCH | Cambios menores sin gran impacto: fix pequeños, cambios de nombres de variables, refactors sin impacto funcional. | `1.1.1` |

El `build number` (después del `+` en `pubspec.yaml`) se incrementa en cada compilación para distinguir builds internos.

---

<div align="center">

**Hecho con ❤️ para la comunidad de Mobile Legends**

[⭐ Dame una estrella](https://github.com/rafae/Insight/stargazers) | [🍴 Haz un fork](https://github.com/rafae/Insight/fork)

[🇺🇸 English version](README_EN.md)

</div>