import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:insight/features/upload/domain/usecases/save_stats_collection.dart';
import 'package:insight/features/upload/presentation/bloc/upload_event.dart';
import 'package:insight/features/upload/presentation/bloc/upload_state.dart';

/// BLoC del módulo Stats — post-refactor.
///
/// Su única responsabilidad es orquestar el guardado de una [StatsCollection]
/// nueva tras el flujo de OCR y notificar vía callback cuando se guarda
/// correctamente. No depende de [HistoryBloc] directamente para evitar acoplamiento
/// presentation→presentation que viola Clean Architecture.
class UploadBloc extends Bloc<UploadEvent, UploadState> {
  final SaveStatsCollection saveStatsCollection;
  final void Function()? onCollectionSaved;

  UploadBloc({required this.saveStatsCollection, this.onCollectionSaved})
    : super(StatsInitial()) {
    on<SaveStatsCollectionEvent>(_onSaveStatsCollection);
  }

  Future<void> _onSaveStatsCollection(
    SaveStatsCollectionEvent event,
    Emitter<UploadState> emit,
  ) async {
    try {
      if (!event.collection.hasAnyStats) {
        emit(
          const StatsError(
            'No hay estadísticas para guardar',
            errorDetails: 'Debes cargar al menos una estadística antes de guardar.',
          ),
        );
        return;
      }

      emit(const StatsSaving('Guardando estadísticas...'));

      final result = await saveStatsCollection(event.collection);

      await result.fold(
        (failure) async {
          emit(StatsError('Error al guardar estadísticas', errorDetails: failure.message));
        },
        (_) async {
          emit(const StatsSaved('Estadísticas guardadas correctamente'));

          // Notificar vía callback para que quien lo registre recargue la lista.
          onCollectionSaved?.call();
        },
      );
    } catch (e) {
      emit(StatsError('Error inesperado', errorDetails: e.toString()));
    }
  }
}
