import 'dart:async';

import 'package:elo_vital/src/enums/notification_permission_enum.dart';
import 'package:elo_vital/src/models/device_registration_model.dart';
import 'package:elo_vital/src/models/push_message_model.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Notificações push pelo Firebase Cloud Messaging (FCM).
///
/// Cobre os três cenários: app aberto (foreground), app em segundo plano e app
/// fechado (toque na notificação). Os horários dos lembretes (remédios e
/// consultas) são decididos pelo backend, que envia o push na hora certa
/// (horário de Brasília). O celular só recebe e mostra.
///
/// Registro do aparelho (firebase_messaging 17):
/// - Jeito atual: `register()` devolve o Firebase Installation ID (FID) pelo
///   stream `onRegistered`. Substitui `getToken()` e `onTokenRefresh`.
/// - `unregister()` substitui `deleteToken()`.
/// - Se o registro por FID não estiver disponível (por exemplo, o Android ainda
///   não foi configurado para FID), o app usa o `getToken()` antigo como
///   reserva, para as notificações não pararem.
class NotificationService {
  static const Duration _registrationTimeout = Duration(seconds: 20);

  /// Falso quando o Firebase não foi configurado (flutterfire configure).
  bool get isAvailable => Firebase.apps.isNotEmpty;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  DeviceRegistration? _lastRegistration;

  /// Chegou uma mensagem com o app aberto.
  Stream<PushMessageModel> get onForegroundMessage {
    return FirebaseMessaging.onMessage.map(toPushMessage);
  }

  /// A pessoa tocou na notificação com o app em segundo plano.
  Stream<PushMessageModel> get onOpenedMessage {
    return FirebaseMessaging.onMessageOpenedApp.map(toPushMessage);
  }

  /// O Firebase trocou o identificador do aparelho. Junta o jeito novo
  /// (`onRegistered`) e o antigo (`onTokenRefresh`): só um deles emite,
  /// conforme o modo de registro em uso.
  Stream<DeviceRegistration> get onDeviceIdChanged {
    late final StreamController<DeviceRegistration> controller;
    StreamSubscription<String>? installationIdSubscription;
    StreamSubscription<String>? legacyTokenSubscription;

    controller = StreamController<DeviceRegistration>(
      onListen: () {
        installationIdSubscription = _messaging.onRegistered.listen((id) {
          final registration = DeviceRegistration(
            id: id,
            kind: DeviceIdKind.installationId,
          );
          _lastRegistration = registration;
          controller.add(registration);
        });
        // ignore: deprecated_member_use
        legacyTokenSubscription = _messaging.onTokenRefresh.listen((token) {
          final registration = DeviceRegistration(
            id: token,
            kind: DeviceIdKind.fcmToken,
          );
          _lastRegistration = registration;
          controller.add(registration);
        });
      },
      onCancel: () async {
        await installationIdSubscription?.cancel();
        await legacyTokenSubscription?.cancel();
      },
    );

    return controller.stream;
  }

  Future<NotificationPermissionEnum> getPermission() async {
    final settings = await _messaging.getNotificationSettings();
    return _mapStatus(settings.authorizationStatus);
  }

  /// Pede a permissão (obrigatório no iOS e no Android 13 ou mais novo).
  /// Atenção: `register()` não pede a permissão por conta própria.
  Future<NotificationPermissionEnum> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    return _mapStatus(settings.authorizationStatus);
  }

  /// Registra o aparelho no Firebase e devolve o identificador que o backend
  /// usa para enviar os pushes. Devolve null se nenhum dos dois jeitos
  /// funcionar (por exemplo, emulador sem os serviços do Google).
  Future<DeviceRegistration?> registerDevice() async {
    try {
      final id = await _registerWithInstallationId();
      final registration = DeviceRegistration(
        id: id,
        kind: DeviceIdKind.installationId,
      );
      _lastRegistration = registration;
      return registration;
    } catch (error) {
      debugPrint('Registro por Installation ID indisponível: $error');
    }

    final fallback = await _registerWithLegacyToken();
    if (fallback != null) _lastRegistration = fallback;
    return fallback;
  }

  /// Remove o registro do aparelho no Firebase (ao sair da conta), para ele
  /// não continuar recebendo os avisos de quem saiu.
  Future<void> unregisterDevice() async {
    _lastRegistration = null;

    try {
      await _messaging.unregister();
    } catch (error) {
      debugPrint('unregister() indisponível, tentando o jeito antigo: $error');
      try {
        // ignore: deprecated_member_use
        await _messaging.deleteToken();
      } catch (legacyError) {
        debugPrint('Não foi possível remover o registro: $legacyError');
      }
    }
  }

  /// Mensagem que abriu o app quando ele estava fechado, se houver.
  Future<PushMessageModel?> getInitialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : toPushMessage(message);
  }

  static PushMessageModel toPushMessage(RemoteMessage message) {
    final notification = message.notification;

    return PushMessageModel(
      messageId: message.messageId,
      title: notification?.title ?? message.data['title']?.toString() ?? 'Elo Vital',
      body: notification?.body ?? message.data['body']?.toString() ?? '',
      data: message.data.map((key, value) => MapEntry(key, value.toString())),
      receivedAt: DateTime.now(),
    );
  }

  /// `register()` entrega o identificador pelo stream `onRegistered`, então o
  /// stream é ouvido antes de chamar `register()`.
  Future<String> _registerWithInstallationId() async {
    await _waitForApnsToken();

    final completer = Completer<String>();
    final subscription = _messaging.onRegistered.listen(
      (id) {
        if (!completer.isCompleted) completer.complete(id);
      },
      onError: (Object error) {
        if (!completer.isCompleted) completer.completeError(error);
      },
    );

    try {
      await _messaging.register();
      return await completer.future.timeout(_registrationTimeout);
    } on TimeoutException {
      // Já registrado antes: o Firebase pode não emitir de novo.
      final previous = _lastRegistration;
      if (previous != null && previous.kind == DeviceIdKind.installationId) {
        return previous.id;
      }
      rethrow;
    } finally {
      await subscription.cancel();
    }
  }

  /// Reserva: o jeito antigo, marcado como obsoleto no firebase_messaging 17.
  /// Quando o Android estiver em modo FID, `getToken()` falha, e aí não há
  /// reserva (devolve null).
  Future<DeviceRegistration?> _registerWithLegacyToken() async {
    try {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (token == null) return null;

      return DeviceRegistration(id: token, kind: DeviceIdKind.fcmToken);
    } catch (error) {
      // Acontece, por exemplo, em emuladores sem os serviços do Google.
      debugPrint('Não foi possível obter o código do aparelho: $error');
      return null;
    }
  }

  /// No iOS, o `register()` só funciona depois que o token APNs existe.
  Future<void> _waitForApnsToken() async {
    final isApple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (!isApple) return;

    for (var attempt = 0; attempt < 10; attempt++) {
      if (await _messaging.getAPNSToken() != null) return;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  NotificationPermissionEnum _mapStatus(AuthorizationStatus status) {
    return switch (status) {
      AuthorizationStatus.authorized ||
      AuthorizationStatus.provisional => NotificationPermissionEnum.granted,
      AuthorizationStatus.denied ||
      AuthorizationStatus.deniedPermanently => NotificationPermissionEnum.denied,
      AuthorizationStatus.notDetermined => NotificationPermissionEnum.unknown,
    };
  }
}
