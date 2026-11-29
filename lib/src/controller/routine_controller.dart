import 'package:elo_vital/src/controller/appointment_controller.dart';
import 'package:elo_vital/src/database/routine_local_repository.dart';
import 'package:elo_vital/src/enums/activity_type_enum.dart';
import 'package:elo_vital/src/enums/appointment_status_enum.dart';
import 'package:elo_vital/src/enums/environment_enum.dart';
import 'package:elo_vital/src/enums/routine_status_enum.dart';
import 'package:elo_vital/src/models/routine_item_model.dart';
import 'package:elo_vital/src/services/medication_service.dart';
import 'package:elo_vital/src/services/routine_service.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';
import 'package:elo_vital/src/utils/error_message_helper.dart';
import 'package:flutter/foundation.dart';

/// Controla a rotina do dia. Com USE_LOCAL_DATA=true (padrão) usa o SQLite;
/// com USE_LOCAL_DATA=false busca na API e, sem conexão, mostra o cache salvo.
///
/// As consultas de hoje não ficam na rotina salva: elas vêm da agenda de
/// consultas (AppointmentController) e entram na lista na hora.
class RoutineController extends ChangeNotifier {
  final RoutineLocalRepository routineLocalRepository;
  final RoutineService routineService;
  final MedicationService medicationService;
  final AppointmentController appointmentController;

  RoutineController({
    required this.routineLocalRepository,
    required this.routineService,
    required this.medicationService,
    required this.appointmentController,
  }) {
    // Quando uma consulta muda, a rotina do Início se atualiza.
    appointmentController.addListener(notifyListeners);
  }

  List<RoutineItemModel> _storedItems = [];
  bool isLoading = false;
  bool isOfflineMode = false;
  String? errorMessage;
  DateTime? lastSync;

  /// Estado do cadastro de um lembrete de remédio (tela "Novo remédio").
  bool isSavingMedicine = false;
  String? medicineErrorMessage;

  bool get _useLocalData => EnvironmentEnum.useLocalData.value == 'true';

  /// Rotina salva + consultas de hoje, em ordem de horário.
  List<RoutineItemModel> get items {
    final merged = [..._storedItems, ..._todayAppointmentItems()];
    merged.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return merged;
  }

  int get totalCount => items.length;

  int get doneCount => items.where((item) => item.isDone).length;

  /// Consulta de hoje que ainda não foi concluída (para o destaque do Início).
  RoutineItemModel? get todayAppointment {
    for (final item in items) {
      if (item.type == ActivityTypeEnum.appointment && !item.isDone) {
        return item;
      }
    }
    return null;
  }

  Future<void> loadToday(int userId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    final today = AppDateFormat.startOfDay(DateTime.now());

    try {
      if (_useLocalData) {
        _storedItems = await routineLocalRepository.getDay(
          userId: userId,
          day: today,
          seedIfEmpty: true,
        );
        isOfflineMode = false;
      } else {
        await _loadFromApi(userId, today);
      }
      lastSync = DateTime.now();
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Muda a situação de uma tarefa (feita, pulada ou pendente). A tela
  /// atualiza na hora e volta ao estado anterior se algo der errado.
  /// As consultas não passam por aqui (são atualizadas pela agenda).
  Future<void> setStatus(
    RoutineItemModel item,
    RoutineStatusEnum status,
  ) async {
    final index = _storedItems.indexWhere((current) => current.id == item.id);
    if (index == -1) return;

    final previous = _storedItems[index];
    errorMessage = null;
    _storedItems[index] = previous.copyWith(status: status);
    notifyListeners();

    try {
      // Com a API, ela é avisada primeiro: se falhar, o banco local não muda
      // e a tela volta ao estado anterior.
      if (!_useLocalData && previous.syncsStatusWithApi) {
        // TODO(API): guardar numa fila de sincronização quando estiver offline.
        await routineService.setStatus(previous.remoteCode!, status);
      }
      await routineLocalRepository.setStatus(item.id, status);
    } catch (error) {
      _storedItems[index] = previous;
      errorMessage = ErrorMessageHelper.fromException(error);
    }
    notifyListeners();
  }

  /// Cria um lembrete de remédio: nome, dosagem (opcional) e um ou mais
  /// horários ("HH:mm", 24 horas). Devolve true se deu certo.
  ///
  /// Com a API, o remédio é cadastrado no servidor (os horários viram
  /// lembretes diários e o servidor manda o aviso na hora certa) e a rotina de
  /// hoje é recarregada. Com dados locais, as tarefas são criadas só para hoje.
  Future<bool> addMedicine({
    required int userId,
    required String name,
    String? dosage,
    required List<String> times,
  }) async {
    isSavingMedicine = true;
    medicineErrorMessage = null;
    notifyListeners();

    try {
      final cleanName = name.trim();
      final cleanDosage = dosage?.trim() ?? '';

      if (_useLocalData) {
        final today = AppDateFormat.startOfDay(DateTime.now());
        await routineLocalRepository.addMedicine(
          userId: userId,
          day: today,
          name: cleanName,
          dosage: cleanDosage,
          times: times.map(_parseTime).toList(),
        );
        _storedItems = await routineLocalRepository.getDay(
          userId: userId,
          day: today,
        );
      } else {
        await medicationService.create(
          name: cleanName,
          dosage: cleanDosage.isEmpty ? null : cleanDosage,
          times: times,
        );
        // O remédio já foi salvo. Se recarregar a rotina falhar, o aviso de
        // erro aparece no Início e a pessoa pode puxar a tela para atualizar.
        await loadToday(userId);
      }
      return true;
    } catch (error) {
      medicineErrorMessage = ErrorMessageHelper.fromException(error);
      return false;
    } finally {
      isSavingMedicine = false;
      notifyListeners();
    }
  }

  void clearMedicineError() {
    if (medicineErrorMessage == null) return;
    medicineErrorMessage = null;
    notifyListeners();
  }

  /// Atalho para marcar como feita (true) ou voltar para pendente (false).
  Future<void> setDone(RoutineItemModel item, bool isDone) {
    return setStatus(
      item,
      isDone ? RoutineStatusEnum.done : RoutineStatusEnum.pending,
    );
  }

  /// Limpa os dados ao sair da conta.
  void clear() {
    _storedItems = [];
    isSavingMedicine = false;
    medicineErrorMessage = null;
    isLoading = false;
    isOfflineMode = false;
    errorMessage = null;
    lastSync = null;
    notifyListeners();
  }

  @override
  void dispose() {
    appointmentController.removeListener(notifyListeners);
    super.dispose();
  }

  /// "08:30" vira uma data com hora 8 e minuto 30 (o dia não importa).
  DateTime _parseTime(String time) {
    final parts = time.split(':');
    return DateTime(2000, 1, 1, int.parse(parts[0]), int.parse(parts[1]));
  }

  /// Consultas de hoje (agendadas ou realizadas) no formato da rotina. O id é
  /// negativo para nunca bater com o id de uma tarefa salva.
  List<RoutineItemModel> _todayAppointmentItems() {
    return appointmentController
        .forDay(DateTime.now())
        .where(
          (item) =>
              item.status == AppointmentStatusEnum.scheduled ||
              item.status == AppointmentStatusEnum.completed,
        )
        .map(
          (item) => RoutineItemModel(
            id: -item.id,
            type: ActivityTypeEnum.appointment,
            title: item.specialty,
            subtitle: item.summaryLine,
            scheduledAt: item.scheduledAt,
            status: item.status == AppointmentStatusEnum.completed
                ? RoutineStatusEnum.done
                : RoutineStatusEnum.pending,
            appointmentId: item.id,
          ),
        )
        .toList();
  }

  Future<void> _loadFromApi(int userId, DateTime today) async {
    try {
      final items = await routineService.fetchDay(today);
      await routineLocalRepository.replaceDay(
        userId: userId,
        day: today,
        items: items,
      );
      // Relê do SQLite: cada tarefa ganha o id local, e a tela usa a mesma
      // lista tanto online quanto offline.
      _storedItems = await routineLocalRepository.getDay(
        userId: userId,
        day: today,
      );
      isOfflineMode = false;
    } catch (error) {
      // Só falhas de conexão ou do servidor mostram o cache. Sessão vencida e
      // outros erros aparecem como erro.
      if (!ErrorMessageHelper.isConnectivityError(error)) rethrow;
      await _loadFromCache(userId, today, error);
    }
  }

  /// Sem conexão com a API: mostra o que ficou salvo no celular.
  Future<void> _loadFromCache(int userId, DateTime today, Object error) async {
    debugPrint('Sem API, usando o cache local: $error');
    _storedItems = await routineLocalRepository.getDay(
      userId: userId,
      day: today,
    );
    isOfflineMode = true;
  }
}
