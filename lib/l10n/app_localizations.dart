import 'package:flutter/material.dart';

/// Clase de internacionalización que carga los strings desde archivos ARB.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// Mapas de strings por idioma.
  static final Map<String, Map<String, String>> _localizedValues = {
    'es': _esStrings,
    'en': _enStrings,
  };

  String? _get(String key) {
    return _localizedValues[locale.languageCode]?[key] ??
        _localizedValues['en']?[key] ??
        key;
  }

  // ── App ──────────────────────────────────────────────────────────
  String get appTitle => _get('appTitle')!;
  String get appSubtitle => _get('appSubtitle')!;

  // ── Home ─────────────────────────────────────────────────────────
  String get homeTitle => _get('homeTitle')!;
  String get analyzeTitle => _get('analyzeTitle')!;
  String get analyzeSubtitle => _get('analyzeSubtitle')!;
  String get uploadTitle => _get('uploadTitle')!;
  String get uploadSubtitle => _get('uploadSubtitle')!;
  String get uploadTotalDesc => _get('uploadTotalDesc')!;
  String get uploadByModesDesc => _get('uploadByModesDesc')!;
  String get tipsTitle => _get('tipsTitle')!;
  String get tipsSubtitle => _get('tipsSubtitle')!;
  String get tipCompleteTitle => _get('tipCompleteTitle')!;
  String get tipCompleteDesc => _get('tipCompleteDesc')!;
  String get tipLightingTitle => _get('tipLightingTitle')!;
  String get tipLightingDesc => _get('tipLightingDesc')!;
  String get tipPercentageTitle => _get('tipPercentageTitle')!;
  String get tipPercentageDesc => _get('tipPercentageDesc')!;

  // ── Upload screen ────────────────────────────────────────────────
  String get uploadScreenTitle => _get('uploadScreenTitle')!;
  String get uploadGallery => _get('uploadGallery')!;
  String get uploadCamera => _get('uploadCamera')!;
  String get uploadProcessing => _get('uploadProcessing')!;
  String get uploadProcessingMode => _get('uploadProcessingMode')!;
  String get uploadValidComplete => _get('uploadValidComplete')!;
  String get uploadValidIncomplete => _get('uploadValidIncomplete')!;
  String get uploadValidPending => _get('uploadValidPending')!;
  String get uploadValidationSummary => _get('uploadValidationSummary')!;
  String get uploadSaveButton => _get('uploadSaveButton')!;
  String get uploadSaveButtonIncomplete => _get('uploadSaveButtonIncomplete')!;
  String get uploadSaveButtonSaving => _get('uploadSaveButtonSaving')!;
  String get uploadSaveSuccess => _get('uploadSaveSuccess')!;
  String get uploadSaveError => _get('uploadSaveError')!;
  String get uploadNoStats => _get('uploadNoStats')!;
  String get uploadNoStatsMessage => _get('uploadNoStatsMessage')!;
  String get uploadSaving => _get('uploadSaving')!;
  String get uploadStatsSaved => _get('uploadStatsSaved')!;

  // ── Historial ────────────────────────────────────────────────────
  String get historyTitle => _get('historyTitle')!;
  String get historyRecent => _get('historyRecent')!;
  String get historyComplete => _get('historyComplete')!;
  String get historySearchResults => _get('historySearchResults')!;
  String get historyNoResults => _get('historyNoResults')!;
  String get historyNoSessions => _get('historyNoSessions')!;
  String get historyNoResultsSubtitle => _get('historyNoResultsSubtitle')!;
  String get historyNoSessionsSubtitle => _get('historyNoSessionsSubtitle')!;
  String get historyClearSearch => _get('historyClearSearch')!;
  String get historyImport => _get('historyImport')!;
  String get historyRetry => _get('historyRetry')!;
  String get historyLoadError => _get('historyLoadError')!;
  String get historyDelete => _get('historyDelete')!;
  String get historyRename => _get('historyRename')!;
  String get historyExport => _get('historyExport')!;
  String get historyImportFile => _get('historyImportFile')!;
  String get historyClearAll => _get('historyClearAll')!;

  // ── Configuración ────────────────────────────────────────────────
  String get settingsTitle => _get('settingsTitle')!;
  String get settingsSubtitle => _get('settingsSubtitle')!;
  String get settingsTheme => _get('settingsTheme')!;
  String get settingsThemeLight => _get('settingsThemeLight')!;
  String get settingsThemeDark => _get('settingsThemeDark')!;
  String get settingsThemeSystem => _get('settingsThemeSystem')!;
  String get settingsNotifications => _get('settingsNotifications')!;
  String get settingsHaptic => _get('settingsHaptic')!;
  String get settingsAutoSave => _get('settingsAutoSave')!;
  String get settingsDialogStyle => _get('settingsDialogStyle')!;
  String get settingsVersion => _get('settingsVersion')!;
  String get settingsReset => _get('settingsReset')!;
  String get settingsResetTitle => _get('settingsResetTitle')!;
  String get settingsResetMessage => _get('settingsResetMessage')!;
  String get settingsResetConfirm => _get('settingsResetConfirm')!;
  String get settingsResetCancel => _get('settingsResetCancel')!;

  // ── Detalle ──────────────────────────────────────────────────────
  String get detailsTitle => _get('detailsTitle')!;
  String get detailsNoStats => _get('detailsNoStats')!;

  // ── Generales ────────────────────────────────────────────────────
  String get error => _get('error')!;
  String get success => _get('success')!;
  String get warning => _get('warning')!;
  String get info => _get('info')!;
  String get retry => _get('retry')!;
  String get cancel => _get('cancel')!;
  String get ok => _get('ok')!;
  String get save => _get('save')!;
  String get delete => _get('delete')!;
  String get rename => _get('rename')!;
  String get export => _get('export')!;
  String get import => _get('import')!;
  String get search => _get('search')!;
  String get sort => _get('sort')!;
  String get date => _get('date')!;
  String get name => _get('name')!;
  String get ascending => _get('ascending')!;
  String get descending => _get('descending')!;
  String get noData => _get('noData')!;
  String get loading => _get('loading')!;
  String get processing => _get('processing')!;
  String get errorOccurred => _get('errorOccurred')!;
  String get tryAgain => _get('tryAgain')!;

  // ── Modos de juego ───────────────────────────────────────────────
  String get modeTotal => _get('modeTotal')!;
  String get modeRanked => _get('modeRanked')!;
  String get modeClassic => _get('modeClassic')!;
  String get modeBrawl => _get('modeBrawl')!;

  // ── Campos de estadísticas ───────────────────────────────────────
  String get fieldTotalGames => _get('fieldTotalGames')!;
  String get fieldWinRate => _get('fieldWinRate')!;
  String get fieldMVP => _get('fieldMVP')!;
  String get fieldKDA => _get('fieldKDA')!;
  String get fieldTeamFight => _get('fieldTeamFight')!;
  String get fieldGoldPerMin => _get('fieldGoldPerMin')!;
  String get fieldHeroDamagePerMin => _get('fieldHeroDamagePerMin')!;
  String get fieldDeathsPerGame => _get('fieldDeathsPerGame')!;
  String get fieldTowerDamagePerGame => _get('fieldTowerDamagePerGame')!;
  String get fieldLegendary => _get('fieldLegendary')!;
  String get fieldSavage => _get('fieldSavage')!;
  String get fieldManiac => _get('fieldManiac')!;
  String get fieldTripleKill => _get('fieldTripleKill')!;
  String get fieldDoubleKill => _get('fieldDoubleKill')!;
  String get fieldMVPLoss => _get('fieldMVPLoss')!;
  String get fieldMaxKills => _get('fieldMaxKills')!;
  String get fieldMaxAssists => _get('fieldMaxAssists')!;
  String get fieldMaxWinStreak => _get('fieldMaxWinStreak')!;
  String get fieldFirstBlood => _get('fieldFirstBlood')!;
  String get fieldMaxDamageDealt => _get('fieldMaxDamageDealt')!;
  String get fieldMaxDamageTaken => _get('fieldMaxDamageTaken')!;
  String get fieldMaxGold => _get('fieldMaxGold')!;
}

// ── Delegado para Flutter ─────────────────────────────────────────
class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['es', 'en'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

// ── Strings en español ─────────────────────────────────────────────
final Map<String, String> _esStrings = {
  'appTitle': 'Insight',
  'appSubtitle': 'ML Stats OCR',
  'homeTitle': 'Inicio',
  'analyzeTitle': 'Analiza tu rendimiento',
  'analyzeSubtitle': 'Escanea tus capturas y convierte tus partidas en datos reales.',
  'uploadTitle': 'Cargar estadísticas',
  'uploadSubtitle': 'Elige el tipo de captura que tienes',
  'uploadTotalDesc': 'Resumen general de todas las partidas en una sola imagen',
  'uploadByModesDesc': 'Clasificatoria, Clásica y Coliseo por separado',
  'tipsTitle': 'Consejos de captura',
  'tipsSubtitle': 'Para mejores resultados con el OCR',
  'tipCompleteTitle': 'Encuadre completo',
  'tipCompleteDesc': 'Asegúrate de que todas las estadísticas sean visibles sin recortes.',
  'tipLightingTitle': 'Buena iluminación',
  'tipLightingDesc': 'Evita reflejos, desenfoque o baja luminosidad en la captura.',
  'tipPercentageTitle': 'Porcentaje visible',
  'tipPercentageDesc': 'El porcentaje de victorias debe estar completamente visible.',
  'uploadScreenTitle': 'Estadísticas',
  'uploadGallery': 'Galería',
  'uploadCamera': 'Cámara',
  'uploadProcessing': 'Procesando',
  'uploadProcessingMode': 'Extrayendo estadísticas…',
  'uploadValidComplete': 'Completada',
  'uploadValidIncomplete': 'Incompleta',
  'uploadValidPending': 'Pendiente',
  'uploadValidationSummary': 'Resumen de validación',
  'uploadSaveButton': 'Guardar estadísticas',
  'uploadSaveButtonIncomplete': 'Guardar con datos incompletos',
  'uploadSaveButtonSaving': 'Guardando…',
  'uploadSaveSuccess': 'Estadísticas guardadas correctamente',
  'uploadSaveError': 'Error al guardar estadísticas',
  'uploadNoStats': 'Sin Estadísticas',
  'uploadNoStatsMessage': 'Carga al menos una imagen antes de guardar.',
  'uploadSaving': 'Guardando estadísticas...',
  'uploadStatsSaved': 'Estadísticas guardadas correctamente',
  'historyTitle': 'Historial',
  'historyRecent': 'Más reciente',
  'historyComplete': 'Historial completo',
  'historySearchResults': 'Resultados de búsqueda',
  'historyNoResults': 'Sin resultados para tu búsqueda',
  'historyNoSessions': 'Aún no hay sesiones guardadas',
  'historyNoResultsSubtitle': 'Prueba con otro término o limpia el filtro',
  'historyNoSessionsSubtitle': 'Importa un archivo .json o captura tus primeras estadísticas',
  'historyClearSearch': 'Limpiar búsqueda',
  'historyImport': 'Importar estadísticas',
  'historyRetry': 'Reintentar',
  'historyLoadError': 'No se pudo cargar el historial',
  'historyDelete': 'Eliminar',
  'historyRename': 'Renombrar',
  'historyExport': 'Exportar',
  'historyImportFile': 'Importar',
  'historyClearAll': 'Eliminar todo',
  'settingsTitle': 'Configuración',
  'settingsSubtitle': 'Personaliza tu experiencia',
  'settingsTheme': 'Tema',
  'settingsThemeLight': 'Claro',
  'settingsThemeDark': 'Oscuro',
  'settingsThemeSystem': 'Sistema',
  'settingsNotifications': 'Notificaciones',
  'settingsHaptic': 'Retroalimentación táctil',
  'settingsAutoSave': 'Auto-guardado',
  'settingsDialogStyle': 'Diálogos mejorados',
  'settingsVersion': 'Versión',
  'settingsReset': 'Restablecer configuración',
  'settingsResetTitle': 'Restablecer configuración',
  'settingsResetMessage': '¿Estás seguro de que quieres restablecer toda la configuración?',
  'settingsResetConfirm': 'Restablecer',
  'settingsResetCancel': 'Cancelar',
  'detailsTitle': 'Detalle',
  'detailsNoStats': 'Sin estadísticas disponibles',
  'error': 'Error',
  'success': 'Éxito',
  'warning': 'Advertencia',
  'info': 'Información',
  'retry': 'Reintentar',
  'cancel': 'Cancelar',
  'ok': 'Aceptar',
  'save': 'Guardar',
  'delete': 'Eliminar',
  'rename': 'Renombrar',
  'export': 'Exportar',
  'import': 'Importar',
  'search': 'Buscar',
  'sort': 'Ordenar',
  'date': 'Fecha',
  'name': 'Nombre',
  'ascending': 'Ascendente',
  'descending': 'Descendente',
  'noData': 'No hay datos disponibles',
  'loading': 'Cargando…',
  'processing': 'Procesando…',
  'errorOccurred': 'Ha ocurrido un error',
  'tryAgain': 'Inténtalo de nuevo',
  'modeTotal': 'Total',
  'modeRanked': 'Clasificatoria',
  'modeClassic': 'Clásica',
  'modeBrawl': 'Coliseo',
  'fieldTotalGames': 'Partidas Totales',
  'fieldWinRate': 'Tasa de Victorias',
  'fieldMVP': 'MVP',
  'fieldKDA': 'KDA',
  'fieldTeamFight': 'Participación en Equipo',
  'fieldGoldPerMin': 'Oro/Min',
  'fieldHeroDamagePerMin': 'Daño a Héroe/Min',
  'fieldDeathsPerGame': 'Muertes/Partida',
  'fieldTowerDamagePerGame': 'Daño a Torre/Partida',
  'fieldLegendary': 'Legendario',
  'fieldSavage': 'Savage',
  'fieldManiac': 'Maniac',
  'fieldTripleKill': 'Asesinato Triple',
  'fieldDoubleKill': 'Asesinato Doble',
  'fieldMVPLoss': 'MVP Perdedor',
  'fieldMaxKills': 'Asesinatos Máx.',
  'fieldMaxAssists': 'Asistencias Máx.',
  'fieldMaxWinStreak': 'Racha de Victorias Máx.',
  'fieldFirstBlood': 'Primera Sangre',
  'fieldMaxDamageDealt': 'Daño Causado Máx./min',
  'fieldMaxDamageTaken': 'Daño Tomado Máx./min',
  'fieldMaxGold': 'Oro Máx./min',
};

// ── Strings en inglés ──────────────────────────────────────────────
final Map<String, String> _enStrings = {
  'appTitle': 'Insight',
  'appSubtitle': 'ML Stats OCR',
  'homeTitle': 'Home',
  'analyzeTitle': 'Analyze your performance',
  'analyzeSubtitle': 'Scan your screenshots and convert your matches into real data.',
  'uploadTitle': 'Upload stats',
  'uploadSubtitle': 'Choose the type of capture you have',
  'uploadTotalDesc': 'General summary of all matches in a single image',
  'uploadByModesDesc': 'Ranked, Classic and Brawl separately',
  'tipsTitle': 'Capture tips',
  'tipsSubtitle': 'For best OCR results',
  'tipCompleteTitle': 'Complete framing',
  'tipCompleteDesc': 'Make sure all stats are visible without cropping.',
  'tipLightingTitle': 'Good lighting',
  'tipLightingDesc': 'Avoid reflections, blur or low lighting in the capture.',
  'tipPercentageTitle': 'Visible percentage',
  'tipPercentageDesc': 'The win rate percentage must be completely visible.',
  'uploadScreenTitle': 'Stats',
  'uploadGallery': 'Gallery',
  'uploadCamera': 'Camera',
  'uploadProcessing': 'Processing',
  'uploadProcessingMode': 'Extracting stats…',
  'uploadValidComplete': 'Complete',
  'uploadValidIncomplete': 'Incomplete',
  'uploadValidPending': 'Pending',
  'uploadValidationSummary': 'Validation summary',
  'uploadSaveButton': 'Save stats',
  'uploadSaveButtonIncomplete': 'Save incomplete stats',
  'uploadSaveButtonSaving': 'Saving…',
  'uploadSaveSuccess': 'Stats saved correctly',
  'uploadSaveError': 'Error saving stats',
  'uploadNoStats': 'No Stats',
  'uploadNoStatsMessage': 'Upload at least one image before saving.',
  'uploadSaving': 'Saving stats...',
  'uploadStatsSaved': 'Stats saved correctly',
  'historyTitle': 'History',
  'historyRecent': 'Most recent',
  'historyComplete': 'Full history',
  'historySearchResults': 'Search results',
  'historyNoResults': 'No results for your search',
  'historyNoSessions': 'No sessions saved yet',
  'historyNoResultsSubtitle': 'Try another term or clear the filter',
  'historyNoSessionsSubtitle': 'Import a .json file or capture your first stats',
  'historyClearSearch': 'Clear search',
  'historyImport': 'Import stats',
  'historyRetry': 'Retry',
  'historyLoadError': 'Could not load history',
  'historyDelete': 'Delete',
  'historyRename': 'Rename',
  'historyExport': 'Export',
  'historyImportFile': 'Import',
  'historyClearAll': 'Delete all',
  'settingsTitle': 'Settings',
  'settingsSubtitle': 'Customize your experience',
  'settingsTheme': 'Theme',
  'settingsThemeLight': 'Light',
  'settingsThemeDark': 'Dark',
  'settingsThemeSystem': 'System',
  'settingsNotifications': 'Notifications',
  'settingsHaptic': 'Haptic feedback',
  'settingsAutoSave': 'Auto-save',
  'settingsDialogStyle': 'Enhanced dialogs',
  'settingsVersion': 'Version',
  'settingsReset': 'Reset settings',
  'settingsResetTitle': 'Reset settings',
  'settingsResetMessage': 'Are you sure you want to reset all settings?',
  'settingsResetConfirm': 'Reset',
  'settingsResetCancel': 'Cancel',
  'detailsTitle': 'Details',
  'detailsNoStats': 'No stats available',
  'error': 'Error',
  'success': 'Success',
  'warning': 'Warning',
  'info': 'Info',
  'retry': 'Retry',
  'cancel': 'Cancel',
  'ok': 'OK',
  'save': 'Save',
  'delete': 'Delete',
  'rename': 'Rename',
  'export': 'Export',
  'import': 'Import',
  'search': 'Search',
  'sort': 'Sort',
  'date': 'Date',
  'name': 'Name',
  'ascending': 'Ascending',
  'descending': 'Descending',
  'noData': 'No data available',
  'loading': 'Loading…',
  'processing': 'Processing…',
  'errorOccurred': 'An error occurred',
  'tryAgain': 'Try again',
  'modeTotal': 'Total',
  'modeRanked': 'Ranked',
  'modeClassic': 'Classic',
  'modeBrawl': 'Brawl',
  'fieldTotalGames': 'Total Games',
  'fieldWinRate': 'Win Rate',
  'fieldMVP': 'MVP',
  'fieldKDA': 'KDA',
  'fieldTeamFight': 'Team Fight Participation',
  'fieldGoldPerMin': 'Gold/Min',
  'fieldHeroDamagePerMin': 'Hero Damage/Min',
  'fieldDeathsPerGame': 'Deaths/Game',
  'fieldTowerDamagePerGame': 'Tower Damage/Game',
  'fieldLegendary': 'Legendary',
  'fieldSavage': 'Savage',
  'fieldManiac': 'Maniac',
  'fieldTripleKill': 'Triple Kill',
  'fieldDoubleKill': 'Double Kill',
  'fieldMVPLoss': 'Losing MVP',
  'fieldMaxKills': 'Max Kills',
  'fieldMaxAssists': 'Max Assists',
  'fieldMaxWinStreak': 'Max Win Streak',
  'fieldFirstBlood': 'First Blood',
  'fieldMaxDamageDealt': 'Max Damage Dealt/min',
  'fieldMaxDamageTaken': 'Max Damage Taken/min',
  'fieldMaxGold': 'Max Gold/min',
};