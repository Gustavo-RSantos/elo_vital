import 'package:elo_vital/src/database/app_database.dart';
import 'package:elo_vital/src/models/notification_local_entity.dart';
import 'package:elo_vital/src/models/notification_model.dart';

/// Central de notificações salva no celular.
class NotificationLocalRepository {
  static const String _table = 'notifications';

  final AppDatabase appDatabase;

  NotificationLocalRepository({required this.appDatabase});

  /// Notificações do usuário, da mais recente para a mais antiga.
  Future<List<NotificationModel>> getAll(int userId) async {
    final db = await appDatabase.database;
    final rows = await db.query(
      _table,
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'received_at DESC',
    );

    return rows
        .map((row) => NotificationLocalEntity.fromMap(row).toModel())
        .toList();
  }

  /// Salva a notificação. Se já existir uma com o mesmo `messageId` (o mesmo
  /// aviso pode chegar por mais de um caminho), devolve a que já estava salva.
  Future<NotificationModel> insert(NotificationLocalEntity entity) async {
    final db = await appDatabase.database;

    final messageId = entity.messageId;
    if (messageId != null) {
      final existing = await db.query(
        _table,
        where: 'user_id = ? AND message_id = ?',
        whereArgs: [entity.userId, messageId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        return NotificationLocalEntity.fromMap(existing.first).toModel();
      }
    }

    final id = await db.insert(_table, entity.toMap());

    return NotificationLocalEntity(
      id: id,
      userId: entity.userId,
      messageId: entity.messageId,
      type: entity.type,
      title: entity.title,
      body: entity.body,
      receivedAt: entity.receivedAt,
      isRead: entity.isRead,
      referenceId: entity.referenceId,
    ).toModel();
  }

  Future<void> markRead(int id) async {
    final db = await appDatabase.database;
    await db.update(_table, {'is_read': 1}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markAllRead(int userId) async {
    final db = await appDatabase.database;
    await db.update(
      _table,
      {'is_read': 1},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
}
