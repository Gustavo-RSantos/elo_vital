import 'dart:async';

import 'package:elo_vital/src/database/notification_local_repository.dart';
import 'package:elo_vital/src/enums/environment_enum.dart';
import 'package:elo_vital/src/enums/notification_permission_enum.dart';
import 'package:elo_vital/src/models/device_registration_model.dart';
import 'package:elo_vital/src/models/notification_local_entity.dart';
import 'package:elo_vital/src/models/notification_model.dart';
import 'package:elo_vital/src/models/push_message_model.dart';
import 'package:elo_vital/src/services/device_service.dart';
import 'package:elo_vital/src/services/notification_service.dart';
import 'package:elo_vital/src/utils/error_message_helper.dart';
import 'package:flutter/foundation.dart';

/// Controla as notificações: permissão, código do aparelho, mensagens do
/// Firebase e a Central de notificações salva no celular.
class NotificationController extends ChangeNotifier {
  final NotificationService notificationService;
  final NotificationLocalRepository notificationLocalRepository;
  final DeviceService deviceService;

  NotificationController({
    required this.notificationService,
    required this.notificationLocalRepository,
    required this.deviceService,
  });

  List<NotificationModel> notifications = [];
  NotificationPermissionEnum permission = NotificationPermissionEnum.unknown;

  /// Identificador do aparelho no Firebase (FID, ou token FCM no modo antigo).
  String? token;
  DeviceIdKind? tokenKind;
  bool isLoading = false;
  String? errorMessage;

  /// Chegou com o app aberto: a tela principal mostra um aviso na hora.
  NotificationModel? _incoming;

  /// A pessoa tocou na notificação: a tela principal abre o lembrete.
  NotificationModel? _opened;

  int? _userId;
  bool _isListening = false;
  int _testIndex = 0;

  /// Último identificador já enviado ao backend (evita cadastrar duas vezes).
  String? _lastSyncedId;

  /// Espera antes de cada nova tentativa de cadastrar o aparelho na API.
  static const List<Duration> _syncRetryDelays = [
    Duration(seconds: 15),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  /// Aparelho que ainda não foi cadastrado na API (a última tentativa falhou
  /// por conexão ou servidor) e a nova tentativa agendada para ele.
  DeviceRegistration? _unsyncedRegistration;
  Timer? _syncRetryTimer;
  int _syncRetryCount = 0;
  StreamSubscription<PushMessageModel>? _foregroundSubscription;
  StreamSubscription<PushMessageModel>? _openedSubscription;
  StreamSubscription<DeviceRegistration>? _tokenSubscription;

  bool get _useLocalData => EnvironmentEnum.useLocalData.value == 'true';

  int get unreadCount => notifications.where((item) => !item.isRead).length;

  /// Chamado quando a pessoa entra no app: carrega a Central, confere a
  /// permissão, pega o código do aparelho e começa a ouvir o Firebase.
  Future<void> initialize(int userId) async {
    _userId = userId;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      notifications = await notificationLocalRepository.getAll(userId);

      if (!notificationService.isAvailable) {
        permission = NotificationPermissionEnum.unavailable;
      } else {
        permission = await notificationService.getPermission();
        await _registerDevice();
        _listen();

        // App fechado e aberto pelo toque em uma notificação.
        final initial = await notificationService.getInitialMessage();
        if (initial != null) await _handleOpened(initial);
      }
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Pede a permissão ao sistema (botão "Ativar lembretes").
  Future<void> requestPermission() async {
    if (!notificationService.isAvailable) return;
    errorMessage = null;

    try {
      permission = await notificationService.requestPermission();
      if (permission == NotificationPermissionEnum.granted) {
        await _registerDevice();
      }
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    }
    notifyListeners();
  }

  /// Confere de novo a permissão (a pessoa pode ter mudado nas configurações
  /// do celular e voltado para o app).
  Future<void> refreshPermission() async {
    if (!notificationService.isAvailable) return;

    try {
      final current = await notificationService.getPermission();
      if (current == permission) return;

      permission = current;
      if (permission == NotificationPermissionEnum.granted) {
        await _registerDevice();
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Erro ao conferir a permissão de notificações: $error');
    }
  }

  Future<void> markRead(NotificationModel notification) async {
    if (notification.isRead) return;

    try {
      await notificationLocalRepository.markRead(notification.id);
      notifications = [
        for (final item in notifications)
          if (item.id == notification.id) item.copyWith(isRead: true) else item,
      ];
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    }
    notifyListeners();
  }

  Future<void> markAllRead() async {
    final userId = _userId;
    if (userId == null) return;

    try {
      await notificationLocalRepository.markAllRead(userId);
      notifications = [
        for (final item in notifications) item.copyWith(isRead: true),
      ];
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    }
    notifyListeners();
  }

  /// Cria um aviso de teste como se tivesse chegado do Firebase (para
  /// experimentar a Central e o aviso na tela sem precisar do backend).
  Future<void> addTestNotification() async {
    const samples = [
      ('medicine', 'Hora do remédio', 'Losartana, 1 comprimido, 50 mg'),
      ('appointment', 'Consulta amanhã', 'Amanhã às 15h: Cardiologia'),
      ('water', 'Hora de beber água', 'Que tal um copo de água agora?'),
    ];
    final sample = samples[_testIndex % samples.length];
    _testIndex++;

    await _handleForeground(
      PushMessageModel(
        messageId: 'teste-${DateTime.now().microsecondsSinceEpoch}',
        title: sample.$2,
        body: sample.$3,
        data: {'type': sample.$1},
        receivedAt: DateTime.now(),
      ),
    );
  }

  /// Entrega (uma vez) o aviso que chegou com o app aberto.
  NotificationModel? consumeIncoming() {
    final value = _incoming;
    _incoming = null;
    return value;
  }

  /// Entrega (uma vez) a notificação em que a pessoa tocou.
  NotificationModel? consumeOpened() {
    final value = _opened;
    _opened = null;
    return value;
  }

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  /// Tenta de novo cadastrar o aparelho na API, se a última tentativa falhou.
  /// A tela principal chama isto quando o app volta ao primeiro plano.
  Future<void> retryDeviceSync() async {
    final registration = _unsyncedRegistration;
    if (registration == null) return;

    _syncRetryCount = 0;
    await _syncWithBackend(registration);
  }

  /// Ao sair da conta: desvincula o aparelho (no backend e no Firebase) e
  /// limpa os dados. Precisa rodar ANTES de encerrar a sessão da API, porque o
  /// pedido ao backend usa o token da sessão.
  Future<void> signOut() async {
    final current = token;
    if (!_useLocalData && current != null) {
      try {
        await deviceService.unregister(current);
      } catch (error) {
        debugPrint('Não foi possível desvincular o aparelho na API: $error');
      }
    }
    if (notificationService.isAvailable) {
      await notificationService.unregisterDevice();
    }
    await clear();
  }

  /// Limpa os dados ao sair da conta.
  Future<void> clear() async {
    _resetSyncRetry();
    await _cancelSubscriptions();
    notifications = [];
    token = null;
    tokenKind = null;
    _lastSyncedId = null;
    errorMessage = null;
    isLoading = false;
    permission = NotificationPermissionEnum.unknown;
    _incoming = null;
    _opened = null;
    _userId = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _resetSyncRetry();
    _cancelSubscriptions();
    super.dispose();
  }

  void _listen() {
    if (_isListening) return;
    _isListening = true;

    _foregroundSubscription = notificationService.onForegroundMessage.listen(
      _handleForeground,
    );
    _openedSubscription = notificationService.onOpenedMessage.listen(
      _handleOpened,
    );
    _tokenSubscription = notificationService.onDeviceIdChanged.listen((
      registration,
    ) {
      // O mesmo identificador também chega por aqui logo após o registro.
      if (registration.id == token) return;

      token = registration.id;
      tokenKind = registration.kind;
      notifyListeners();
      _syncWithBackend(registration);
    });
  }

  Future<void> _cancelSubscriptions() async {
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _tokenSubscription?.cancel();
    _foregroundSubscription = null;
    _openedSubscription = null;
    _tokenSubscription = null;
    _isListening = false;
  }

  /// Registra o aparelho no Firebase (`register()`) e guarda o identificador.
  Future<void> _registerDevice() async {
    try {
      final registration = await notificationService.registerDevice();
      if (registration == null) return;

      token = registration.id;
      tokenKind = registration.kind;
      // O identificador é um dado do aparelho: só aparece no log em debug.
      if (kDebugMode) {
        debugPrint('ID DO APARELHO (${registration.kindLabel}): $token');
      }
      await _syncWithBackend(registration);
    } catch (error) {
      debugPrint('Não foi possível registrar o aparelho: $error');
    }
  }

  /// Com a API ligada, informa o identificador do aparelho ao backend.
  Future<void> _syncWithBackend(DeviceRegistration registration) async {
    if (_useLocalData || registration.id == _lastSyncedId) return;

    try {
      await deviceService.register(registration);
      _lastSyncedId = registration.id;
      _resetSyncRetry();
    } catch (error) {
      debugPrint('Não foi possível cadastrar o aparelho na API: $error');
      _scheduleSyncRetry(registration, error);
    }
  }

  /// Agenda uma nova tentativa, com espera cada vez maior. Só vale tentar de
  /// novo quando o problema pode passar sozinho (sem internet ou servidor fora
  /// do ar): sessão vencida ou um erro 4xx não se resolvem repetindo.
  void _scheduleSyncRetry(DeviceRegistration registration, Object error) {
    if (!ErrorMessageHelper.isConnectivityError(error)) return;

    _unsyncedRegistration = registration;
    if (_syncRetryCount >= _syncRetryDelays.length) return;

    final delay = _syncRetryDelays[_syncRetryCount];
    _syncRetryCount++;
    _syncRetryTimer?.cancel();
    _syncRetryTimer = Timer(delay, () => _syncWithBackend(registration));
  }

  void _resetSyncRetry() {
    _syncRetryTimer?.cancel();
    _syncRetryTimer = null;
    _unsyncedRegistration = null;
    _syncRetryCount = 0;
  }

  Future<void> _handleForeground(PushMessageModel push) async {
    final saved = await _save(push);
    if (saved == null) return;

    _incoming = saved;
    notifyListeners();
  }

  Future<void> _handleOpened(PushMessageModel push) async {
    final saved = await _save(push);
    if (saved == null) return;

    await markRead(saved);
    _opened = saved.copyWith(isRead: true);
    notifyListeners();
  }

  /// Guarda a mensagem na Central (sem duplicar) e devolve a notificação.
  Future<NotificationModel?> _save(PushMessageModel push) async {
    final userId = _userId;
    if (userId == null) return null;

    try {
      final saved = await notificationLocalRepository.insert(
        NotificationLocalEntity.fromPush(userId, push),
      );
      if (!notifications.any((item) => item.id == saved.id)) {
        notifications = [saved, ...notifications];
      }
      return saved;
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
      notifyListeners();
      return null;
    }
  }
}
