import 'package:elo_vital/firebase_options.dart';
import 'package:elo_vital/src/database/app_database.dart';
import 'package:elo_vital/src/database/app_settings_local_repository.dart';
import 'package:elo_vital/src/database/notification_local_repository.dart';
import 'package:elo_vital/src/enums/environment_enum.dart';
import 'package:elo_vital/src/models/notification_local_entity.dart';
import 'package:elo_vital/src/services/notification_service.dart';
import 'package:elo_vital/src/services/session_storage.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Recebe as mensagens com o app em segundo plano ou fechado e guarda na
/// Central de notificações do usuário que está logado. Precisa ser uma função
/// de nível superior, por isso fica fora de qualquer classe.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

    final database = AppDatabase();
    final userId = await _sessionUserId(database);
    if (userId == null) return;

    final push = NotificationService.toPushMessage(message);
    await NotificationLocalRepository(
      appDatabase: database,
    ).insert(NotificationLocalEntity.fromPush(userId, push));
  } catch (error) {
    debugPrint('Erro ao guardar a notificação em segundo plano: $error');
  }
}

/// Quem está logado. Com a API ligada, a sessão fica no armazenamento seguro;
/// com dados locais, no SQLite.
Future<int?> _sessionUserId(AppDatabase database) async {
  if (EnvironmentEnum.useLocalData.value == 'true') {
    return AppSettingsLocalRepository(appDatabase: database).getSessionUserId();
  }
  final session = await const SessionStorage().read();
  return session?.user.id;
}
