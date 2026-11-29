import 'package:elo_vital/src/database/app_database.dart';
import 'package:elo_vital/src/enums/glucose_moment_enum.dart';
import 'package:elo_vital/src/enums/measurement_type_enum.dart';
import 'package:elo_vital/src/models/measurement_local_entity.dart';
import 'package:elo_vital/src/models/measurement_model.dart';

/// Medições (pressão e glicemia) salvas no celular.
class MeasurementLocalRepository {
  static const String _table = 'measurements';

  final AppDatabase appDatabase;

  MeasurementLocalRepository({required this.appDatabase});

  Future<MeasurementModel> addBloodPressure({
    required int userId,
    required int systolic,
    required int diastolic,
    required DateTime measuredAt,
  }) {
    return _insert(
      MeasurementLocalEntity(
        userId: userId,
        type: MeasurementTypeEnum.bloodPressure,
        systolic: systolic,
        diastolic: diastolic,
        measuredAt: measuredAt,
      ),
    );
  }

  Future<MeasurementModel> addGlucose({
    required int userId,
    required int value,
    required GlucoseMomentEnum moment,
    required DateTime measuredAt,
  }) {
    return _insert(
      MeasurementLocalEntity(
        userId: userId,
        type: MeasurementTypeEnum.glucose,
        glucose: value,
        glucoseMoment: moment,
        measuredAt: measuredAt,
      ),
    );
  }

  /// As medições mais recentes. Com [remoteOnly], só as que vieram da API (o
  /// cache usado com USE_LOCAL_DATA=false).
  Future<List<MeasurementModel>> getRecent({
    required int userId,
    int limit = 5,
    bool remoteOnly = false,
  }) async {
    final db = await appDatabase.database;
    final rows = await db.query(
      _table,
      where: remoteOnly
          ? 'user_id = ? AND remote_id IS NOT NULL'
          : 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'measured_at DESC',
      limit: limit,
    );

    return rows
        .map((row) => MeasurementLocalEntity.fromMap(row).toModel())
        .toList();
  }

  /// Guarda no celular as medições recentes vindas da API (cache offline). Em
  /// [remote], o `id` de cada medição é o id da API. Quem já estava salvo mantém
  /// o momento da glicemia (a API não guarda esse dado), e as medições que
  /// deixaram de vir (já não são recentes) saem do cache.
  Future<void> cacheFromApi({
    required int userId,
    required List<MeasurementModel> remote,
  }) async {
    final db = await appDatabase.database;

    await db.transaction((txn) async {
      final existing = await txn.query(
        _table,
        columns: ['id', 'remote_id'],
        where: 'user_id = ? AND remote_id IS NOT NULL',
        whereArgs: [userId],
      );
      final localByRemote = <int, int>{
        for (final row in existing) row['remote_id'] as int: row['id'] as int,
      };

      for (final item in remote) {
        final localId = localByRemote.remove(item.id);
        if (localId == null) {
          await txn.insert(_table, _cacheValues(userId, item));
        } else {
          await txn.update(
            _table,
            _cacheValues(userId, item),
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
      }

      // O que sobrou não veio mais da API.
      for (final localId in localByRemote.values) {
        await txn.delete(_table, where: 'id = ?', whereArgs: [localId]);
      }
    });
  }

  /// Guarda no celular uma medição que acabou de ser enviada à API, já com o
  /// momento da glicemia (que só o app conhece).
  Future<void> cacheOne({
    required int userId,
    required MeasurementModel remote,
  }) async {
    final db = await appDatabase.database;
    final existing = await db.query(
      _table,
      columns: ['id'],
      where: 'user_id = ? AND remote_id = ?',
      whereArgs: [userId, remote.id],
      limit: 1,
    );

    if (existing.isEmpty) {
      await db.insert(_table, _cacheValues(userId, remote));
      return;
    }
    await db.update(
      _table,
      _cacheValues(userId, remote),
      where: 'id = ?',
      whereArgs: [existing.first['id']],
    );
  }

  /// O `glucose_moment` só entra quando a medição o traz: assim uma releitura
  /// da API (que não tem o momento) não apaga o que já estava salvo.
  Map<String, Object?> _cacheValues(int userId, MeasurementModel item) {
    return {
      'user_id': userId,
      'type': item.type.name,
      'systolic': item.systolic,
      'diastolic': item.diastolic,
      'glucose': item.glucose,
      if (item.glucoseMoment != null) 'glucose_moment': item.glucoseMoment!.name,
      'measured_at': item.measuredAt.toIso8601String(),
      'remote_id': item.id,
    };
  }

  Future<MeasurementModel> _insert(MeasurementLocalEntity entity) async {
    final db = await appDatabase.database;
    final id = await db.insert(_table, entity.toMap());

    return MeasurementLocalEntity(
      id: id,
      userId: entity.userId,
      type: entity.type,
      systolic: entity.systolic,
      diastolic: entity.diastolic,
      glucose: entity.glucose,
      glucoseMoment: entity.glucoseMoment,
      measuredAt: entity.measuredAt,
    ).toModel();
  }
}
