import 'package:elo_vital/src/enums/glucose_moment_enum.dart';
import 'package:elo_vital/src/models/measurement_model.dart';
import 'package:elo_vital/src/services/api_client.dart';

/// Medições de saúde pela API. Só é usado com USE_LOCAL_DATA=false.
///
/// Rotas usadas (em /api/idosos/{idosoId}):
/// POST /medicoes  {"tipo": "PRESSAO", "dataHora", "sistolicaMmhg",
///                  "diastolicaMmhg"}
/// POST /medicoes  {"tipo": "GLICEMIA", "dataHora", "valorMgdl"}
/// GET  /medicoes?periodo=30d&consolidado=false
///
/// Atenção: a API ainda não guarda o momento da glicemia (jejum, antes ou
/// depois da refeição). O momento só vale na tela logo após o registro.
class MeasurementService {
  final ApiClient api;

  MeasurementService({required this.api});

  Future<MeasurementModel> addBloodPressure({
    required int systolic,
    required int diastolic,
    required DateTime measuredAt,
  }) {
    return _post({
      'tipo': 'PRESSAO',
      'dataHora': measuredAt.toUtc().toIso8601String(),
      'sistolicaMmhg': systolic,
      'diastolicaMmhg': diastolic,
    });
  }

  Future<MeasurementModel> addGlucose({
    required int value,
    required GlucoseMomentEnum moment,
    required DateTime measuredAt,
  }) {
    return _post({
      'tipo': 'GLICEMIA',
      'dataHora': measuredAt.toUtc().toIso8601String(),
      'valorMgdl': value,
    });
  }

  /// As medições mais recentes, da mais nova para a mais antiga. A API devolve
  /// do mais antigo para o mais novo, então a lista é invertida aqui.
  Future<List<MeasurementModel>> fetchRecent({int limit = 5}) async {
    final list =
        await api.get(
              '/idosos/${api.requireIdosoId}/medicoes',
              query: {'periodo': '30d', 'consolidado': 'false'},
            )
            as List<dynamic>;

    final measurements = list
        .map((json) => MeasurementModel.fromJson(json as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));
    return measurements.take(limit).toList();
  }

  Future<MeasurementModel> _post(Map<String, Object?> body) async {
    final json =
        await api.post('/idosos/${api.requireIdosoId}/medicoes', body: body)
            as Map<String, dynamic>;
    return MeasurementModel.fromJson(json);
  }
}
