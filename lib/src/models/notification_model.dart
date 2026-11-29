import 'package:elo_vital/src/enums/activity_type_enum.dart';

/// Uma notificação guardada na Central de notificações.
class NotificationModel {
  final int id;
  final String title;
  final String body;
  final DateTime receivedAt;
  final bool isRead;

  /// Tipo da atividade a que o aviso se refere (nulo = aviso geral).
  final ActivityTypeEnum? activityType;

  /// Id do item do aviso (ex.: o id da consulta).
  final int? referenceId;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    required this.isRead,
    this.activityType,
    this.referenceId,
  });

  bool get isAppointment =>
      activityType == ActivityTypeEnum.appointment && referenceId != null;

  NotificationModel copyWith({bool? isRead}) {
    return NotificationModel(
      id: id,
      title: title,
      body: body,
      receivedAt: receivedAt,
      isRead: isRead ?? this.isRead,
      activityType: activityType,
      referenceId: referenceId,
    );
  }
}
