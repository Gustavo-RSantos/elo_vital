import 'package:elo_vital/src/models/water_log_model.dart';
import 'package:elo_vital/src/services/api_client.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';

/// Registros de água pela API. Só é usado com USE_LOCAL_DATA=false.
///
/// Rotas usadas (em /api/idosos/{idosoId}/agua):
/// GET ?data=2026-12-01 -> registros do dia, do mais antigo ao mais novo.
///                         Inclui os criados ao marcar o lembrete de água como
///                         feito (têm "lembreteAguaId").
/// POST   {"quantidadeMl": 50 a 2000, "dataHora" (UTC)} -> registro criado
/// DELETE /{id}                                          -> 204
///
/// O [WaterLogModel.id] devolvido aqui é o id da API (não o do SQLite).
class WaterService {
  final ApiClient api;

  WaterService({required this.api});

  String get _base => '/idosos/${api.requireIdosoId}/agua';

  Future<List<WaterLogModel>> fetchDay(DateTime day) async {
    final list =
        await api.get(_base, query: {'data': AppDateFormat.isoDate(day)})
            as List<dynamic>;

    return list
        .map((json) => _fromApi(json as Map<String, dynamic>))
        .toList();
  }

  Future<WaterLogModel> add({
    required int amountMl,
    required DateTime loggedAt,
  }) async {
    final json =
        await api.post(
              _base,
              body: {
                'quantidadeMl': amountMl,
                'dataHora': loggedAt.toUtc().toIso8601String(),
              },
            )
            as Map<String, dynamic>;
    return _fromApi(json);
  }

  Future<void> delete(int remoteId) async {
    await api.delete('$_base/$remoteId');
  }

  /// Formato do `AguaRegistroResponse`: {"id", "idosoId", "dataHora",
  /// "quantidadeMl", "lembreteAguaId"}. A hora vem em UTC.
  WaterLogModel _fromApi(Map<String, dynamic> json) {
    return WaterLogModel(
      id: (json['id'] as num).toInt(),
      amountMl: (json['quantidadeMl'] as num).toInt(),
      loggedAt: DateTime.parse(json['dataHora'] as String).toLocal(),
    );
  }
}
