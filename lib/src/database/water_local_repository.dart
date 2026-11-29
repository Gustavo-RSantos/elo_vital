import 'package:elo_vital/src/database/app_database.dart';
import 'package:elo_vital/src/models/water_log_local_entity.dart';
import 'package:elo_vital/src/models/water_log_model.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';

/// Registros de água salvos no celular.
class WaterLocalRepository {
  static const String _table = 'water_logs';

  final AppDatabase appDatabase;

  WaterLocalRepository({required this.appDatabase});

  /// [remoteId] é o id do registro na API (só quando ele veio de lá).
  Future<WaterLogModel> add({
    required int userId,
    required int amountMl,
    required DateTime loggedAt,
    int? remoteId,
  }) async {
    final db = await appDatabase.database;
    final entity = WaterLogLocalEntity(
      userId: userId,
      amountMl: amountMl,
      loggedAt: loggedAt,
    );
    final id = await db.insert(_table, {
      ...entity.toMap(),
      'remote_id': remoteId,
    });

    return WaterLogModel(id: id, amountMl: amountMl, loggedAt: loggedAt);
  }

  /// Registros do dia, do mais antigo para o mais novo. Com [remoteOnly],
  /// só os que vieram da API.
  Future<List<WaterLogModel>> getDay({
    required int userId,
    required DateTime day,
    bool remoteOnly = false,
  }) async {
    final db = await appDatabase.database;
    final start = AppDateFormat.startOfDay(day);
    final end = start.add(const Duration(days: 1));

    final rows = await db.query(
      _table,
      where: remoteOnly
          ? 'user_id = ? AND logged_at >= ? AND logged_at < ? '
                'AND remote_id IS NOT NULL'
          : 'user_id = ? AND logged_at >= ? AND logged_at < ?',
      whereArgs: [userId, start.toIso8601String(), end.toIso8601String()],
      orderBy: 'logged_at ASC',
    );

    return rows
        .map((row) => WaterLogLocalEntity.fromMap(row).toModel())
        .toList();
  }

  /// Id do registro na API, ou null se ele só existe no celular.
  Future<int?> remoteIdOf(int id) async {
    final db = await appDatabase.database;
    final rows = await db.query(
      _table,
      columns: ['remote_id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['remote_id'] as int?;
  }

  /// Troca os registros do dia que vieram da API pelos recebidos agora (cache
  /// offline). Em [remote], o `id` de cada registro é o id da API.
  Future<void> replaceDayFromApi({
    required int userId,
    required DateTime day,
    required List<WaterLogModel> remote,
  }) async {
    final db = await appDatabase.database;
    final start = AppDateFormat.startOfDay(day);
    final end = start.add(const Duration(days: 1));

    await db.transaction((txn) async {
      await txn.delete(
        _table,
        where:
            'user_id = ? AND logged_at >= ? AND logged_at < ? '
            'AND remote_id IS NOT NULL',
        whereArgs: [userId, start.toIso8601String(), end.toIso8601String()],
      );
      for (final log in remote) {
        await txn.insert(_table, {
          ...WaterLogLocalEntity(
            userId: userId,
            amountMl: log.amountMl,
            loggedAt: log.loggedAt,
          ).toMap(),
          'remote_id': log.id,
        });
      }
    });
  }

  Future<void> delete(int id) async {
    final db = await appDatabase.database;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }
}
