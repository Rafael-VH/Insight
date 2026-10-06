// ================================================================
// Archivo raíz de pruebas — importa todos los suites del proyecto.
//
// Para ejecutar todas las pruebas:
//   flutter test
//
// Para ejecutar un módulo específico:
//   flutter test test/core/utils/stats_parser_test.dart
// ================================================================

// Core
import 'core/utils/stats_parser_test.dart' as stats_parser;
import 'core/utils/stats_validator_test.dart' as stats_validator;

// Parser — Diagnóstico de extracción
import 'features/parser/utils/extraction_report_test.dart' as extraction_report;
import 'features/upload/presentation/widgets/validation_result_dialog_test.dart'
    as validation_dialog;

// Stats — Entities & Models
import 'features/stats/domain/entities/entities_test.dart' as stats_entities;
import 'features/stats/data/models/stats_collection_model_test.dart'
    as stats_collection_model;

// Stats — BLoC & Controller
import 'features/stats/presentation/controllers/stats_upload_controller_test.dart'
    as upload_controller;

// Settings — Entities
import 'features/settings/domain/entities/settings_entities_test.dart'
    as settings_entities;

// Navigation — BLoC
import 'features/navigation/bloc/navigation_bloc_test.dart' as nav_bloc;

// OCR — Preprocesado de imagen
import 'features/ocr/data/datasources/ocr_image_preprocess_test.dart'
    as ocr_image_preprocess;

// OCR — Datasource (handoff a ML Kit)
import 'features/ocr/data/datasources/ocr_datasource_test.dart'
    as ocr_datasource;

void main() {
  // Core utilities
  stats_parser.main();
  stats_validator.main();

  // Parser module
  extraction_report.main();
  validation_dialog.main();

  // Stats module
  stats_entities.main();
  stats_collection_model.main();
  upload_controller.main();

  // Settings module
  settings_entities.main();

  // Navigation module
  nav_bloc.main();

  // OCR module
  ocr_image_preprocess.main();
  ocr_datasource.main();
}
