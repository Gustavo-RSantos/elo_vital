import 'package:elo_vital/src/enums/activity_type_enum.dart';
import 'package:elo_vital/src/models/notification_model.dart';
import 'package:elo_vital/src/models/push_message_model.dart';

/// Linha da tabela `notifications` do SQLite.
class NotificationLocalEntity {
  static const String generalType = 'general';

  final int? id;
  final int userId;
  final String? messageId;
  final String type;
  final String title;
  final String body;
  final DateTime receivedAt;
  final bool isRead;
  final int? referenceId;

  const NotificationLocalEntity({
    this.id,
    required this.userId,
    this.messageId,
    required this.type,
    required this.title,
    required this.body,
    required this.receivedAt,
    required this.isRead,
    this.referenceId,
  });

  factory NotificationLocalEntity.fromMap(Map<String, Object?> map) {
    return NotificationLocalEntity(
      id: map['id'] as int,
      userId: map['user_id'] as int,
      messageId: map['message_id'] as String?,
      type: map['type'] as String,
      title: map['title'] as String,
      body: map['body'] as String,
      receivedAt: DateTime.parse(map['received_at'] as String),
      isRead: (map['is_read'] as int) == 1,
      referenceId: map['reference_id'] as int?,
    );
  }

  /// Cria a notificação a partir de uma mensagem do Firebase (ainda não lida).
  factory NotificationLocalEntity.fromPush(int userId, PushMessageModel push) {
    final isKnownType = ActivityTypeEnum.values.any(
      (type) => type.name == push.type,
    );

    return NotificationLocalEntity(
      userId: userId,
      messageId: push.messageId,
      type: isKnownType ? push.type! : generalType,
      title: push.title,
      body: push.body,
      receivedAt: push.receivedAt,
      isRead: false,
      referenceId: push.referenceId,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'message_id': messageId,
      'type': type,
      'title': title,
      'body': body,
      'received_at': receivedAt.toIso8601String(),
      'is_read': isRead ? 1 : 0,
      'reference_id': referenceId,
    };
  }

  NotificationModel toModel() {
    ActivityTypeEnum? activityType;
    for (final candidate in ActivityTypeEnum.values) {
      if (candidate.name == type) activityType = candidate;
    }

    return NotificationModel(
      id: id!,
      title: title,
      body: body,
      receivedAt: receivedAt,
      isRead: isRead,
      activityType: activityType,
      referenceId: referenceId,
    );
  }
}
