import 'package:elo_vital/src/database/app_settings_local_repository.dart';
import 'package:elo_vital/src/database/water_local_repository.dart';
import 'package:elo_vital/src/enums/environment_enum.dart';
import 'package:elo_vital/src/models/water_log_model.dart';
import 'package:elo_vital/src/services/water_service.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';
import 'package:elo_vital/src/utils/error_message_helper.dart';
import 'package:flutter/foundation.dart';

/// Controla a água bebida no dia.
///
/// Com USE_LOCAL_DATA=true (padrão) os registros ficam só no SQLite. Com
/// USE_LOCAL_DATA=false a API é a fonte: cada registro (ou desfazer) vai
/// primeiro à API e, se der certo, ao SQLite, que também serve de cache sem
/// conexão. A meta diária não existe na API: fica neste aparelho e a própria
/// pessoa pode mudá-la (veja [setDailyGoal]).
class WaterController extends ChangeNotifier {
  /// Meta padrão, usada até a pessoa escolher outra.
  static const int defaultGoalMl = 2000;
  static const int minGoalMl = 500;
  static const int maxGoalMl = 5000;
  static const int goalStepMl = 250;

  final WaterLocalRepository waterLocalRepository;
  final WaterService waterService;
  final AppSettingsLocalRepository settingsRepository;

  WaterController({
    required this.waterLocalRepository,
    required this.waterService,
    required this.settingsRepository,
  });

  List<WaterLogModel> logs = [];
  bool isLoading = false;
  String? errorMessage;

  /// Meta diária de água (ml) da pessoa que está com a sessão aberta.
  int dailyGoalMl = defaultGoalMl;

  bool get _useLocalData => EnvironmentEnum.useLocalData.value == 'true';

  /// Os registros passam pela API? Nesse caso, marcar o lembrete de água como
  /// feito já registra a água no servidor.
  bool get usesApi => !_useLocalData;

  int get totalMl => logs.fold<int>(0, (sum, log) => sum + log.amountMl);

  double get progress => (totalMl / dailyGoalMl).clamp(0.0, 1.0).toDouble();

  bool get isGoalReached => totalMl >= dailyGoalMl;

  Future<void> loadToday(int userId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    final today = AppDateFormat.startOfDay(DateTime.now());

    try {
      await _loadGoal(userId);

      if (_useLocalData) {
        logs = await waterLocalRepository.getDay(userId: userId, day: today);
      } else {
        await _loadFromApi(userId, today);
      }
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Muda a meta diária e a guarda no aparelho.
  Future<void> setDailyGoal({required int userId, required int goalMl}) async {
    errorMessage = null;
    final goal = goalMl.clamp(minGoalMl, maxGoalMl).toInt();

    try {
      await settingsRepository.setWaterGoalMl(userId, goal);
      dailyGoalMl = goal;
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    }
    notifyListeners();
  }

  Future<bool> addWater({required int userId, required int amountMl}) async {
    errorMessage = null;

    try {
      final loggedAt = DateTime.now();

      final WaterLogModel log;
      if (_useLocalData) {
        log = await waterLocalRepository.add(
          userId: userId,
          amountMl: amountMl,
          loggedAt: loggedAt,
        );
      } else {
        // A API é avisada primeiro: se falhar, nada é gravado no celular.
        final remote = await waterService.add(
          amountMl: amountMl,
          loggedAt: loggedAt,
        );
        log = await waterLocalRepository.add(
          userId: userId,
          amountMl: remote.amountMl,
          loggedAt: remote.loggedAt,
          remoteId: remote.id,
        );
      }

      logs = [...logs, log];
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
      notifyListeners();
      return false;
    }
  }

  /// Desfaz o último registro (para o caso de um toque por engano).
  Future<void> undoLast() async {
    if (logs.isEmpty) return;
    errorMessage = null;

    final last = logs.last;
    try {
      if (!_useLocalData) {
        final remoteId = await waterLocalRepository.remoteIdOf(last.id);
        if (remoteId != null) await waterService.delete(remoteId);
      }
      await waterLocalRepository.delete(last.id);
      logs = logs.sublist(0, logs.length - 1);
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    }
    notifyListeners();
  }

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  /// Limpa os dados ao sair da conta.
  void clear() {
    logs = [];
    isLoading = false;
    errorMessage = null;
    dailyGoalMl = defaultGoalMl;
    notifyListeners();
  }

  /// Lê a meta da pessoa. Se falhar, segue com a meta padrão (não vale
  /// travar a tela de água por causa disso).
  Future<void> _loadGoal(int userId) async {
    try {
      dailyGoalMl =
          await settingsRepository.getWaterGoalMl(userId) ?? defaultGoalMl;
    } catch (error) {
      debugPrint('Não foi possível ler a meta de água: $error');
      dailyGoalMl = defaultGoalMl;
    }
  }

  /// Busca a água do dia na API e a guarda no SQLite. Sem conexão, mostra o
  /// que ficou salvo. Outros erros (sessão vencida, por exemplo) aparecem como
  /// erro.
  Future<void> _loadFromApi(int userId, DateTime today) async {
    try {
      final remote = await waterService.fetchDay(today);
      await waterLocalRepository.replaceDayFromApi(
        userId: userId,
        day: today,
        remote: remote,
      );
    } catch (error) {
      if (!ErrorMessageHelper.isConnectivityError(error)) rethrow;
      debugPrint('Sem API, usando a água salva no celular: $error');
    }

    logs = await waterLocalRepository.getDay(
      userId: userId,
      day: today,
      remoteOnly: true,
    );
  }
}
