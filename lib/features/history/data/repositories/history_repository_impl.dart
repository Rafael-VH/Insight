import 'dart:convert';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:insight/core/errors/app_failures.dart';
import 'package:insight/features/history/domain/repositories/history_repository.dart';
import 'package:insight/features/upload/data/datasources/json_export_datasource.dart';
import 'package:insight/features/upload/data/datasources/local_storage_datasource.dart';
import 'package:insight/features/upload/data/model/stats_collection_model.dart';
import 'package:insight/features/upload/domain/entities/game_session.dart';

/// Implementación concreta de [HistoryRepository].
///
/// Delega la persistencia local a [LocalStorageDataSource] y las
/// operaciones de archivo a [JsonExportDataSource], ambos ya
/// existentes en el módulo `stats/data`.
class HistoryRepositoryImpl implements HistoryRepository {
  final LocalStorageDataSource localDataSource;
  final JsonExportDataSource jsonExportDataSource;

  HistoryRepositoryImpl({required this.localDataSource, required this.jsonExportDataSource});

  // ── CRUD ──────────────────────────────────────────────────────

  @override
  Future<Either<Failure, void>> saveStatsCollection(StatsCollection collection) async {
    try {
      await localDataSource.saveStatsCollection(collection);
      return const Right(null);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error inesperado: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, List<StatsCollection>>> getAllStatsCollections() async {
    try {
      final collections = await localDataSource.getAllStatsCollections();
      return Right(collections);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error inesperado: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, StatsCollection?>> getLatestStatsCollection() async {
    try {
      final collection = await localDataSource.getLatestStatsCollection();
      return Right(collection);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error inesperado: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, StatsCollection?>> getStatsCollectionByDate(DateTime createdAt) async {
    try {
      final collection = await localDataSource.getStatsCollectionByDate(createdAt);
      return Right(collection);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error inesperado: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, void>> updateStatsCollectionName(
    DateTime createdAt,
    String newName,
  ) async {
    try {
      await localDataSource.updateStatsCollectionName(createdAt, newName);
      return const Right(null);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error inesperado: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteStatsCollection(DateTime createdAt) async {
    try {
      await localDataSource.deleteStatsCollection(createdAt);
      return const Right(null);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error inesperado: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, void>> clearAllStats() async {
    try {
      await localDataSource.clearAllStats();
      return const Right(null);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error inesperado: ${e.toString()}'));
    }
  }

  // ── Export / Import ──────────────────────────────────────────

  @override
  Future<Either<Failure, String>> exportStatsToJson(List<StatsCollection> collections) async {
    try {
      if (collections.isEmpty) {
        return const Left(FileSystemFailure('No hay colecciones para exportar'));
      }

      final exportMap = <String, dynamic>{
        'version': '1.0',
        'app': 'Insight',
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'totalCollections': collections.length,
        'collections': collections.map((c) => StatsCollectionModel.fromEntity(c).toJson()).toList(),
      };

      final jsonString = const JsonEncoder.withIndent('  ').convert(exportMap);

      final now = DateTime.now();
      final fileName =
          'ml_stats_${now.year}${_pad(now.month)}${_pad(now.day)}'
          '_${_pad(now.hour)}${_pad(now.minute)}${_pad(now.second)}.json';

      final filePath = await jsonExportDataSource.writeJsonFile(fileName, jsonString);

      return Right(filePath);
    } on FileSystemException catch (e) {
      return Left(FileSystemFailure('Error de sistema: ${e.message}'));
    } catch (e) {
      return Left(FileSystemFailure('Error al exportar: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, List<StatsCollection>>> importStatsFromJson(String filePath) async {
    try {
      final jsonString = await jsonExportDataSource.readJsonFile(filePath);

      final dynamic decoded = jsonDecode(jsonString);
      if (decoded is! Map<String, dynamic>) {
        return const Left(ParseFailure('El archivo no tiene el formato esperado'));
      }

      final version = decoded['version'] as String?;
      if (version == null) {
        return const Left(ParseFailure('Falta el campo "version"'));
      }
      final major = int.tryParse(version.split('.').first) ?? 0;
      if (major != 1) {
        return Left(ParseFailure('Versión no compatible: $version'));
      }

      final rawList = decoded['collections'];
      if (rawList == null || rawList is! List) {
        return const Left(ParseFailure('El campo "collections" falta o tiene formato incorrecto'));
      }
      if (rawList.isEmpty) {
        return const Left(ParseFailure('El archivo no contiene colecciones'));
      }

      final collections = <StatsCollection>[];
      for (final item in rawList) {
        try {
          if (item is! Map<String, dynamic>) continue;
          collections.add(StatsCollectionModel.fromJson(item));
        } catch (_) {
          continue;
        }
      }

      if (collections.isEmpty) {
        return const Left(ParseFailure('No se pudo parsear ninguna colección válida'));
      }

      return Right(collections);
    } on FormatException catch (e) {
      return Left(ParseFailure('JSON malformado: ${e.message}'));
    } on FileSystemException catch (e) {
      return Left(FileSystemFailure('Error al leer archivo: ${e.message}'));
    } catch (e) {
      return Left(FileSystemFailure('Error al importar: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, int>> saveCollectionsBatch(
    List<StatsCollection> collections, {
    bool replaceExisting = false,
  }) async {
    try {
      if (replaceExisting) {
        await localDataSource.clearAllStats();
      }

      // Cargar existentes UNA SOLA VEZ antes del bucle para evitar O(n²).
      final existingTimestamps = replaceExisting
          ? <int>{}
          : (await localDataSource.getAllStatsCollections())
                .map((c) => c.createdAt.millisecondsSinceEpoch)
                .toSet();

      // Filtrar solo las colecciones nuevas (no duplicadas por timestamp).
      final newCollections = <StatsCollection>[];
      for (final collection in collections) {
        final ts = collection.createdAt.millisecondsSinceEpoch;
        if (!existingTimestamps.contains(ts)) {
          newCollections.add(collection);
          existingTimestamps.add(ts);
        }
      }

      // Guardar todas las nuevas de una sola vez para evitar lecturas repetidas.
      if (newCollections.isNotEmpty) {
        await localDataSource.saveCollectionsBatch(newCollections);
      }

      return Right(newCollections.length);
    } on FileSystemFailure catch (e) {
      return Left(FileSystemFailure(e.message));
    } catch (e) {
      return Left(FileSystemFailure('Error en guardado batch: ${e.toString()}'));
    }
  }

  // ── Helpers ───────────────────────────────────────────────────

  String _pad(int n) => n.toString().padLeft(2, '0');
}
