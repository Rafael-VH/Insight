# 📊 Insight

<div align="center">

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Google ML Kit](https://img.shields.io/badge/Google%20ML%20Kit-4285F4?style=for-the-badge&logo=google&logoColor=white)](https://developers.google.com/ml-kit)
[![Clean Architecture](https://img.shields.io/badge/Clean%20Architecture-BLoC-blueviolet?style=for-the-badge)](https://bloclibrary.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

</div>

<div align="center">

**Turn your Mobile Legends screenshots into real data instantly.**

Insight is a 100 % offline mobile app that uses OCR (Optical Character Recognition) to scan Mobile Legends statistics screens, automatically extract all numeric data, and build a detailed performance history — without typing anything by hand.

[How it works](#-how-it-works) · [Statistics tracked](#-statistics-tracked) · [Features](#-main-features) · [Technology](#-technology) · [Architecture](#-architecture) · [Installation](#-installation-and-usage) · [Contributing](#-contributing) · [License](#-license)

[🇪🇸 Ver versión en español](README.md)

</div>

---

## 🎯 What does Insight do?

Insight turns your Mobile Legends screenshots into structured statistics you can consult, compare, and keep forever. No more manual notes or calculations: the app reads the image, extracts the numbers, and saves them to your personal history.

### 4-step workflow

```text
┌─────────────┐     ┌──────────────────┐     ┌────────────────────┐     ┌──────────────┐
│   STEP 1    │     │     STEP 2       │     │      STEP 3        │     │   STEP 4     │
│             │     │                  │     │                    │     │              │
│  📸 CAPTURE │────▶│   OCR EXTRACTION │────▶│  VALIDATION        │────▶│   HISTORY    │
│             │     │                  │     │                    │     │              │
│  Take a     │     │  Google ML Kit   │     │  StatsValidator    │     │  Saved with  │
│  screenshot │     │  reads the text  │     │  validates each    │     │  charts for  │
│  of your    │     │  and converts    │     │  field as critical │     │  consult any │
│  MLBB       │     │  it into an      │     │  or optional and   │     │  moment      │
│  screen     │     │  PlayerPerformance│     │  calculates the %  │     │              │
│             │     │  PlayerPerformance│     │                    │     │              │
└─────────────┘     └──────────────────┘     └────────────────────┘     └──────────────┘
```

### 📱 Two capture modes

Insight adapts to how you have your screenshots:

| Mode | Images | When to use |
| :--- | :--- | :--- |
| **Total** | 1 image | When you have a single screenshot with the general summary of all your matches |
| **Per game mode** | 3 images | When you want to load separately **Ranked, Classic, and Brawl** to compare your performance in each mode |

---

## 📊 Statistics tracked

Insight extracts **28 fields per game mode**, organized in three categories:

### 🎯 Main statistics

| Field | Description |
| :--- | :--- |
| **Total Matches** | Total number of matches played |
| **Win Rate** | Percentage of wins (e.g. `59.29%`) |
| **MVP** | Times named Most Valuable Player |

### ⚡ Performance per match

| Field | Description |
| :--- | :--- |
| **KDA** | Kills / Deaths / Assists ratio |
| **Team Participation** | % of participation in team fights |
| **Gold / Min** | Average gold generated per minute |
| **Hero Damage / Min** | Average damage dealt to heroes per minute |
| **Deaths / Match** | Average deaths per match |
| **Tower Damage / Match** | Average damage dealt to structures per match |

### 🏆 Achievements and historical records

| Field | Field | Field |
| :--- | :--- | :--- |
| **Legendary** | **Savage** | **Maniac** |
| **Triple Kill** | **Double Kill** | **Losing MVP** |
| **Max Kills** | **Max Assists** | **Max Win Streak** |
| **First Blood** | **Max Damage Caused / min** | **Max Damage Taken / min** |
| **Max Gold / min** | — | — |

---

## ✨ Main features

### 🔍 Smart OCR engine with validation

The text extracted by Google ML Kit goes through `StatsParser`, a regular expression engine with multiple alternative patterns per field to tolerate variations OCR may introduce. Then, `StatsValidator` classifies each field as **critical** or **optional** and calculates a completion percentage with specific recommendations.

### 🎮 Four independent game modes

Each session can contain statistics for up to four modes, detected automatically from recognized text:

- **All Seasons**
- **All Seasons Ranked**
- **All Seasons Classic**
- **All Seasons Brawl**

### 📈 Interactive charts per mode

Visualize your performance with four visualizations per game mode:

| Chart | Shows |
| :--- | :--- |
| **Win Rate Gauge** | Your win percentage (green/yellow/red) |
| **Performance Bars** | KDA, team participation, gold per minute |
| **Achievement Radar** | Legendary, Savage, Maniac and more |
| **Economy Pie** | Gold, hero damage, tower damage |

### 📚 History with search and pagination

Search in real time, sort by date or name, and navigate paginated through all your saved sessions.

### 💾 Export and import

Export your sessions to a `.json` file and use it on any device. You can also import backups so you never lose your history.

### 🎨 Appearance and navigation

- **Side drawer** grouped by sections (General, App)
- **3 main destinations**: Home, History, Settings
- **6 color themes**: Emerald, Violet, Ocean Blue, Crimson, Amber, Rose
- **Light and dark mode support**

---

## 🛠 Technology

| Library | Version | Role in the app |
| :--- | :--- | :--- |
| **Flutter / Dart** | `>=3.10.3` | Main cross-platform framework |
| **Google ML Kit** | `^0.15.1` | OCR engine to recognize text in images |
| **flutter_bloc** | `^9.1.1` | Reactive state management |
| **GetIt** | `^9.2.1` | Dependency injection |
| **shared_preferences** | `^2.5.4` | Local persistent storage |
| **fl_chart** | `^1.2.0` | Charts and visualizations |
| **image_picker** | `^1.2.1` | Camera and gallery access |
| **file_picker** | `^10.3.10` | JSON file selection |
| **share_plus** | `^12.0.1` | Share exported files |
| **equatable** | `^2.0.8` | Structural object comparison |

---

## 🏗 Architecture

The project follows **Clean Architecture** divided into functional modules (`features`), with clear separation between data, domain, and presentation layers.

### Folder structure

```text
lib/
├── core/
│   ├── errors/               # App failure classes
│   ├── injection/            # Dependency injection (GetIt)
│   ├── presentation/         # Splash screen
│   ├── services/             # Shared services (dialogs)
│   └── usecases/             # Cross-cutting use cases
│
└── features/
    ├── navigation/           # Side navigation and main flow
    ├── ocr/                  # Text recognition with ML Kit
    ├── parser/               # Extraction and validation engine
    ├── upload/               # Upload and post-OCR processing flow
    ├── history/              # Session CRUD and persistence
    ├── settings/             # Preferences, themes, and data management
    └── insights/             # Analysis and session charts
```

### Main Blocs

| Bloc | Responsibility |
| :--- | :--- |
| **NavigationBloc** | Manages the 3 side menu tabs and badges |
| **HistoryBloc** | Full CRUD and history persistence |
| **UploadBloc** | Post-OCR saving orchestration |
| **OcrBloc** | Image processing lifecycle |
| **SettingsBloc / ThemeBloc** | Global configuration and appearance |

### Architecture diagram

```mermaid
graph TD
    A[User] --> B[UploadScreen / Camera/Gallery]
    B --> C[OcrBloc / Google ML Kit]
    C --> D[StatsParser / StatsValidator]
    D --> E[UploadBloc]
    E --> F[SharedPreferences / History]
    E --> G[HistoryBloc]
    G --> H[HistoryScreen / Detail]
    H --> I[SettingsBloc / Theme]

    subgraph Presentation Layer
    B
    H
    I
    end

    subgraph Domain Layer
    C
    D
    E
    G
    end

    subgraph Data Layer
    F
    end
```

---

## 🚀 Installation and usage

### Requirements

- Flutter SDK `>=3.10.3`
- Android `minSdk 21`
- iOS `10.0+`

### Steps to run

```bash
# 1. Clone the repository
git clone https://github.com/rafae/Insight.git

# 2. Enter the directory
cd Insight

# 3. Install dependencies
flutter pub get

# 4. Run the app
flutter run
```

---

## 🤝 Contributing

Contributions are welcome. If you find a bug or have an idea to improve Insight:

1. **Fork** the repository
2. Create a branch with your feature: `git checkout -b feature/name`
3. Commit your changes: `git commit -m 'feat: description'`
4. Push to the branch: `git push origin feature/name`
5. Open a Pull Request

---

## 📄 License

This project is under the **MIT** license. See the [`LICENSE`](LICENSE) file for more details.

---

## 📌 Versioning

Insight uses the `MAJOR.MINOR.PATCH` format (example `1.0.0`):

| Number | Name | When to increment | Example |
| :--- | :--- | :--- | :--- |
| **1** | MAJOR | Stable and functional main version. Only for important stable versions. | `1.0.0` |
| **1** | MINOR | Important changes: bug fixes, new features, or changes affecting one or more modules. | `1.1.0` |
| **1** | PATCH | Minor changes with little impact: small fixes, variable name changes, refactors without functional impact. | `1.1.1` |

The `build number` (after the `+` in `pubspec.yaml`) is incremented on each build to distinguish internal builds.

---

<div align="center">

**Made with ❤️ for the Mobile Legends community**

[⭐ Star it](https://github.com/rafae/Insight/stargazers) | [🍴 Fork it](https://github.com/rafae/Insight/fork)

[🇪🇸 Spanish version](README.md)

</div>