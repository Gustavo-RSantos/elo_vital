import 'package:elo_vital/src/enums/routine_status_enum.dart';
import 'package:elo_vital/src/models/routine_item_model.dart';
import 'package:elo_vital/src/services/api_client.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';

/// Rotina do dia pela API (Spring Boot). Só é usado com
/// --dart-define=USE_LOCAL_DATA=false.
///
/// Rotas usadas (em /api/idosos/{idosoId}):
/// GET   /lembretes?data=2026-11-20
///       -> [{"id": "MED-1", "horario": "07:30", "tipo": "medication" |
///           "water" | "measurement", "descricao", "referenciaId",
///           "registroId", "status": "pending" | "done" | "missed"}]
/// PATCH /lembretes/{codigo}/status  {"status": "done" | "pending" | "missed"}
///
/// A API monta a rotina a partir dos lembretes de remédio, água e medição.
/// Exercícios e consultas não vêm dela.
class RoutineService {
  final ApiClient api;

  RoutineService({required this.api});

  Future<List<RoutineItemModel>> fetchDay(DateTime day) async {
    final list =
        await api.get(
              '/idosos/${api.requireIdosoId}/lembretes',
              query: {'data': AppDateFormat.isoDate(day)},
            )
            as List<dynamic>;

    final items = <RoutineItemModel>[];
    for (final entry in list) {
      final item = RoutineItemModel.tryFromApi(
        entry as Map<String, dynamic>,
        day: day,
      );
      // Tipos que o app ainda não conhece são ignorados.
      if (item != null) items.add(item);
    }
    return items;
  }

  /// Muda a situação de um lembrete de hoje. A API só aceita "done",
  /// "pending" e "missed", então "pular" no app vira "missed".
  ///
  /// Lembretes de medição ("MEDICAO-...") não passam por aqui: ficam feitos
  /// quando a medição é registrada (POST /medicoes).
  Future<void> setStatus(String remoteCode, RoutineStatusEnum status) async {
    await api.patch(
      '/idosos/${api.requireIdosoId}/lembretes/$remoteCode/status',
      body: {'status': _apiStatus(status)},
    );
  }

  String _apiStatus(RoutineStatusEnum status) {
    return switch (status) {
      RoutineStatusEnum.pending => 'pending',
      RoutineStatusEnum.done => 'done',
      RoutineStatusEnum.skipped => 'missed',
    };
  }
}
