import 'package:elo_vital/src/database/app_database.dart';
import 'package:elo_vital/src/models/emergency_contact_local_entity.dart';
import 'package:elo_vital/src/models/emergency_contact_model.dart';

/// Contatos de emergência salvos no celular. Com a API ligada, esta tabela é o
/// cache: o contato continua disponível para ligar mesmo sem internet.
class EmergencyContactLocalRepository {
  static const String _table = 'emergency_contacts';

  final AppDatabase appDatabase;

  EmergencyContactLocalRepository({required this.appDatabase});

  Future<List<EmergencyContactModel>> getAll(int userId) async {
    final db = await appDatabase.database;
    final rows = await db.query(
      _table,
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map((row) => EmergencyContactLocalEntity.fromMap(row).toModel())
        .toList();
  }

  Future<void> add({
    required int userId,
    required String name,
    required String phone,
    String? relationship,
  }) async {
    final db = await appDatabase.database;
    await db.insert(
      _table,
      EmergencyContactLocalEntity(
        userId: userId,
        name: name,
        phone: phone,
        relationship: relationship,
      ).toMap(),
    );
  }

  Future<void> update(
    int id, {
    required String name,
    required String phone,
    String? relationship,
  }) async {
    final db = await appDatabase.database;
    await db.update(
      _table,
      {'name': name, 'phone': phone, 'relationship': relationship},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    final db = await appDatabase.database;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  /// Troca os contatos vindos da API pelos da última resposta. Contatos só
  /// locais (sem `remote_id`) não são tocados.
  Future<void> replaceFromApi({
    required int userId,
    required List<Map<String, dynamic>> remote,
  }) async {
    final db = await appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete(
        _table,
        where: 'user_id = ? AND remote_id IS NOT NULL',
        whereArgs: [userId],
      );
      for (final json in remote) {
        final contact = EmergencyContactModel.parseApi(json);
        await txn.insert(
          _table,
          EmergencyContactLocalEntity(
            userId: userId,
            name: contact.name,
            phone: contact.phone,
            relationship: contact.relationship,
            remoteId: contact.remoteId,
          ).toMap(),
        );
      }
    });
  }

  /// Só os contatos que vieram da API (o que o modo API mostra).
  Future<List<EmergencyContactModel>> getRemoteOnly(int userId) async {
    final db = await appDatabase.database;
    final rows = await db.query(
      _table,
      where: 'user_id = ? AND remote_id IS NOT NULL',
      whereArgs: [userId],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map((row) => EmergencyContactLocalEntity.fromMap(row).toModel())
        .toList();
  }
}
