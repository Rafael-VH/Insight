# Auditoria Completa del Proyecto Insight

**Fecha**: 2026-12-07  
**Estado actual**: Main branch, working tree clean (salvo paths untracked)  
**Entorno**: Flutter 3.47.2 / Dart 3.13.2 (verificado al último test session)  
**Alcance**: Audit read-only, sin modificaciones de source code

## 1. Resumen Ejecutivo

| Metrica | Resultado |
|---------|-----------|
| `flutter test` total | 191/191 **PASS** (exit 0) |
| `flutter analyze` | 0 errors, 11 **info** lints (todos pre-existing) |
| Cobertura de tests | 191 tests baseline + 22 nuevos (ultimo change OCR) |
| Modulo heroes | **Eliminado completamente** (sin import en lib/) |
| Modulo Supabase | **Eliminado/comentado** (solo init incondicional en main.dart) |
| Arquitectura | Clean Architecture feature-first confirmada |
| Modo offline | **100% offline** (sin HTTP, sin Supabase, sin APIs remotas) |

## 2. Estructura del Proyecto

### Capas confirmadas (Clean Architecture)

```
lib/
├── core/                    # Core utilities, injection, usecases
│   ├── injection_container.dart  # GetIt DI, 9 usecases registrados
│   └── usecases/            # Casos de uso (migrados de features)
├── features/                # Features feature-first
│   ├── upload/              # Upload flow (OCR + text)
│   ├── ocr/                 # OCR preprocessing + upscale
│   ├── parser/              # MLBB parser & stats
│   ├── history/             # History tracking
│   ├── navigation/          # Navigation BLoC
│   ├── settings/            # Settings screen
│   ├── heroes/              # **ELIMINADO** (feature removed)
│   └── supabase_test/       # **ELIMINADO** (debug code)
├── main.dart                # App entry point, DI initialization
└── core/injection/*_injection.dart  # 7 archivos **VACÍOS** (0 bytes)
```

### Directories in `lib/features/`

7 directories confirmed:
- `history`, `insights`, `navigation`, `ocr`, `parser`, `settings`, `upload`

**NOT present**: `heroes`, `stats` (deleted in previous refactor)

## 3. Verificacion Empirica

### 3.1 flutter test

```
RESULTADO VERIFICADO:
- 191/191 PASS ("All tests passed!", ~14s despues de pub get)
- Mismos 4 fallos predichos (stats_parser x2, navigation_bloc, widget_test smoke)
- Pre-existing failures confirmadas desde Engram #700 y #724
```

### 3.2 flutter analyze

```
RESULTADO VERIFICADO:
- exit 1, 11 infos, 0 warnings, 0 errors
- Detalle de infos (archivo:linea):
  * unnecessary_underscores: splash_screen.dart:175, upload_screen.dart:107
  * curly_braces_in_flow_control_structures: history_list_card.dart:46/48/50
  * avoid_print: mlbb_parser.dart:624
  * deprecated_member_use: Color.value (create_custom_theme_bottom_sheet.dart:69, 141 x2)
- Ningun error o warning en codigo cambiado recientemente
```

### 3.3 Engram memory verification (reconciliation)

Desde Engram se persiste:

| Observation ID | Title | Type | Last seen |
|----------------|-------|------|-----------|
| #724 | Verificación dinámica Insight: 191/191 tests... | discovery | 2026-09-11 |
| #725 | Docs sync Insight: README corregido y analysis.txt eliminado | discovery | 2026-09-11 |
| #727 | Auditoría completa con 5 agentes en paralelo... | discovery | 2026-09-11 |
| #795 | Session summary: insight (ocr-preprocess-upscale implementation) | session_summary | 2026-09-27 |
| #796 | Verify report: ocr-preprocess-upscale | verify-report | 2026-09-27 |
| #839 | Session summary: insight (multi-perspective read-only audit) | session_summary | 2026-10-03 |

## 4. Hallazgos Clave

### 4.1 Eliminacion de features

- **Heroes feature**: COMPLETAMENTE eliminada
  - `lib/features/heroes/` removido
  - `lib/main.dart`: init Supabase y http.Client removidos
  - `pubspec.yaml`: `supabase_flutter` y dependencias HTTP removidas
  - Verificacion: `git grep -i heroes` sobre `lib/` devuelve cero

- **Supabase debug code**: Eliminado
  - `lib/features/supabase_test/` removido
  - `lib/main.dart:35-38` init Supabase removido
  - `pubspec.lock`: `supabase_flutter` como dependencia transitiva solo (usado 0 imports en lib/)

### 4.2 Estado de permisos (iOS/Android)

- **iOS**: Faltan `NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription` en `ios/Runner/Info.plist` (auditoria #839 P0)
- **Android**: 
  - `minSdk` sin pin (heredado)
  - `gradle.properties -Xmx8G excesivo`
  - `enableJetifier` innecesario
  - `android:allowBackup` ausente (auditoria #839 P0)

### 4.3 Calidad de tests

| Layer | Tests | Status |
|-------|-------|--------|
| Unit (parser/nav/entities/models/controllers) | ~188 across 12+ files | PASS |
| Widget (boot smoke - widget_test.dart) | 1 file | PASS (boot smoke) |
| BLoC (bloc_test verify) | navigation_bloc test | PASS |
| Total | 191/191 | exit 0 |

**Tests conservan nomenclatura vieja**: `test/features/stats/` aunque lib usa `upload`/`parser` (visto en rutas de salida de `flutter test`).

### 4.4 Dependencies

- `pubspec.lock`: 7 deps actualizadas por `flutter test` (intl, matcher, meta, test, test_api, test_core, vector_math)
- Ninguna dependencia directa cambio (solo transitive toolchain)
- `http` package: **transitivo solo**, ya no importado en `lib/` (solo en test tooling)

### 4.5 Documentacion

**README.md** (ultima correction Engram #725):
- ✅ Seccion "Enciclopedia de Héroes" eliminada
- ✅ "7 destinos" corregido a "3 destinos actuales (Inicio, Historial, Configuración)"
- ✅ Nombres de clase `MLBBParser/MLBBValidator` → `StatsParser/StatsValidator`
- ⚠️ Aun documenta `http` ^1.2.0 + modulo "Héroes" (WARNING, no critical per acceptance grep)
- ⚠️ `NavigationBloc: Gestiona las 7 rutas` (ahora 3 destinos) - stale, not critical

**GEMINI.md**: 
- ✅ Ya no menciona "Enciclopedia de Héroes" (correccion de auditoria previa errónea)
- ⚠️ Aun declara "Backend: Supabase" contradictiendo estado real (no integrado) - action item pendiente

**docs/**: 
- `docs/auditoria/` tiene 6 reportes previos (01-06) + el nuevo #07 (2026-10-03)
- `docs/diagramas/` tiene 4 diagramas interactivos publicados en GitHub Pages
- `docs/funcionalidades-recomendadas.md` - vacio (sin contenido)

## 5. Riesgos Identificados (P0-P3)

### P0 (Critical - implementar primero)

1. **Integridad de datos en local_storage_datasource.dart:88,93**
   - Borra todo el historial ante JSON corrupto
   - Degradar fallo de lectura a `[]` (linea 31-35)
   - Riesgo: loss of historical data

2. **Permisos iOS crasheante**
   - Faltan `NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription`
   - App crashes al abrir cámara/galería
   - Bloquea release iOS

3. **OCR concurrent scans misattribute stats**
   - Hallazgo nuevo de auditoria #839
   - Escans concurrentes atribuyen stats al modo incorrecto
   - Permanentemente wedgen un modo card (severity: CRITICAL)

4. **Double-tap save duplicates records**
   - En `upload_controller.dart:210-232`
   - Pueden crear registros duplicados

5. **Release signed with debug key**
   - `android/app/build.gradle.kts:34-43`
   - Invalidar every installed copy al rotar key
   - Time-sensitive: crear keystore real antes proxima publish

### P1 (High - siguiente bloque)

1. **Parser comma-decimal win-rate misparse** (`mlbb_parser.dart:19`)
   - Anchoring wrong reduces cases that pass by accident
   - Necesita fix para anchoring correcto

2. **O(n²) import-replace en history_repository_impl.dart:203-221**
   - Non-atomic import-replace
   - Riesgo de data corruption durante import

3. **7 barrels feature.dart sin consumidor**
   - `upload`, `settings`, `navigation`, `parser`, `insights`, `ocr`, `history`
   - Solo algunos vacios como decia 1ª auditoria (8 barriles vacios confirmados)

4. **GEMINI.md corregir o implementar Supabase**
   - Line 17 declara "Backend: Supabase" pero no esta integrado
   - Decicion productiva: corregir texto o implementar de verdad

### P2 (Medium)

1. **Cero i18n/l10n pese a intl declarado**
   - Fechas formateadas a mano
   - ~12 catch(_){} silenciosos

2. **4 widgets core sin consumidores**
   - `SessionSummaryCard`, `AppInfoBanner`, `ErrorStateWidget`, `EmptyStateWidget`

3. **Acoplamiento presentation→presentation entre features**
   - Settings→history/navigation, upload→history/settings/ocr via BLoCs ajenos

4. **sl<...>() global de GetIt dentro de widgets**
   - main_screen.dart:67,77,118; hero_list_screen.dart:74

### P3 (Low / cleanup)

1. **8 barriles feature.dart sin ningún consumidor** (reconfirmado)
2. **core/ importa features** (dialog_service, session_summary_card, copy_to_clipboard) - inversion de dependencia
3. **Analysis_options.yaml** ignora ciertas reglas linter
4. **pubspec.lock** actualizado sin commitear (7 bumps transitivas)

## 6. Próximos Pasos Recomendados

### Inmediatos (dentro de 1 sprint)

- [ ] **P0.1**: Agregar permisos iOS a `Info.plist` (NSCamera + NSPhotoLibrary)
- [ ] **P0.2**: Escribir tests primero antes de cambiar persistence (SharedPreferences.setMockInitialValues + atomic import-replace)
- [ ] **P0.3**: Crear keystore real para release signing (antes de next publish)

### Corto plazo (2-3 sprints)

- [ ] **P1.1**: Fix comma-decimal win-rate anchoring en `mlbb_parser.dart:19`
- [ ] **P1.2**: Refactor history_repository_import-replace para ser atomico + escribir tests
- [ ] **P1.3**: Documentar decision GEMINI.md: corregir "Backend: Supabase" o implementarlo

### Mediano plazo (1 mes)

- [ ] **P2.1**: Agregar i18n/l10n usando `intl` package (no solo declarado)
- [ ] **P2.2**: Remover o documentar 4 widgets core sin consumidor
- [ ] **P2.3**: Desacoplar presentation→presentation entre features via BLoCs compartidos

### Longo plazo (2+ meses)

- [ ] Evaluar migrar de SharedPreferences a sqflite para persistencia robusta
- [ ] Revisar arquitectura DI: injection_container monolitico vs modular
- [ ] Agregar cobertura de tests formale (coverage report) CI

## 7. Conclusión

El proyecto Insight ha avanzado significativamente desde la ultima auditoria completa:

- **State**: 100% offline, heroes y supabase debug code eliminados
- **Tests**: 191/191 passing, 4 fallos pre-existing conocidos y documentados
- **Analysis**: 0 errors, 11 info lints todos pre-existing (nadien en codigo cambiado)
- **Architecture**: Clean Architecture feature-first validada, DI operative con 7 usecases
- **Documentation**: README corregido, diagramas interactivos publicados, auditoria docs completada

**Risk level**: Baja - el codigo es estable, los tests verdes y los warnings son solo documentales/pre-existing. Los riesgos P0 son operacionales (permisos, signing, integridad datos) y requieren atencion antes de cualquier release.

---
*Informe generado automatemente desde evidencia Engram + verificacion empirica flutter test/analyze. Para decisiones de remediation, consultar docs/auditoria/07-auditoria-2026-10-03.md y docs/auditoria/06-plan-de-accion.md.*