import 'package:elo_vital/src/enums/appointment_status_enum.dart';
import 'package:elo_vital/src/models/appointment_remote_model.dart';
import 'package:elo_vital/src/services/api_client.dart';

/// Consultas pela API. Só é usado com USE_LOCAL_DATA=false.
///
/// Rotas usadas (em /api/idosos/{idosoId}/consultas):
/// GET                    -> todas as consultas, da mais antiga à mais nova
/// POST                   {"especialidade", "medicoNome", "dataHora" (UTC),
///                         "localAtendimento", "preparo", "lembretesMinutos",
///                         "consultaOrigemId"}
/// PATCH /{id}/status     {"status": "REALIZADA" | "CANCELADA" | "FALTEI",
///                         "anotacaoPosConsulta"}  (só consulta AGENDADA)
/// POST  /{id}/remarcar   {"dataHora"} -> devolve a NOVA consulta; a original
///                        vira REMARCADA
///
/// Os ids que entram e saem daqui são os da API. O app guarda o id local de
/// cada consulta no SQLite e liga os dois pela coluna `remote_id`.
class AppointmentService {
  final ApiClient api;

  AppointmentService({required this.api});

  String get _base => '/idosos/${api.requireIdosoId}/consultas';

  Future<List<AppointmentRemoteModel>> fetchAll() async {
    final list = await api.get(_base) as List<dynamic>;

    return list
        .map(
          (json) =>
              AppointmentRemoteModel.fromApi(json as Map<String, dynamic>),
        )
        .toList();
  }

  Future<AppointmentRemoteModel> create({
    required String specialty,
    String? doctorName,
    required DateTime scheduledAt,
    String? location,
    String? preparation,
    required List<int> reminderMinutes,
    int? originRemoteId,
  }) async {
    final json =
        await api.post(
              _base,
              body: {
                'especialidade': specialty,
                'medicoNome': doctorName,
                'dataHora': scheduledAt.toUtc().toIso8601String(),
                'localAtendimento': location,
                'preparo': preparation,
                'lembretesMinutos': reminderMinutes,
                'consultaOrigemId': originRemoteId,
              },
            )
            as Map<String, dynamic>;
    return AppointmentRemoteModel.fromApi(json);
  }

  Future<AppointmentRemoteModel> updateStatus(
    int remoteId,
    AppointmentStatusEnum status, {
    String? postNotes,
  }) async {
    final json =
        await api.patch(
              '$_base/$remoteId/status',
              body: {
                'status': _apiStatus(status),
                'anotacaoPosConsulta': postNotes,
              },
            )
            as Map<String, dynamic>;
    return AppointmentRemoteModel.fromApi(json);
  }

  /// Devolve a nova consulta (a original vira "remarcada" no servidor).
  Future<AppointmentRemoteModel> reschedule(
    int remoteId,
    DateTime newScheduledAt,
  ) async {
    final json =
        await api.post(
              '$_base/$remoteId/remarcar',
              body: {'dataHora': newScheduledAt.toUtc().toIso8601String()},
            )
            as Map<String, dynamic>;
    return AppointmentRemoteModel.fromApi(json);
  }

  /// A API só aceita estes três por /status. "Agendada" e "remarcada" não
  /// passam por aqui (remarcar tem rota própria).
  String _apiStatus(AppointmentStatusEnum status) {
    return switch (status) {
      AppointmentStatusEnum.completed => 'REALIZADA',
      AppointmentStatusEnum.canceled => 'CANCELADA',
      AppointmentStatusEnum.missed => 'FALTEI',
      AppointmentStatusEnum.scheduled ||
      AppointmentStatusEnum.rescheduled => throw ArgumentError(
        'Status ${status.name} não pode ser enviado por /status.',
      ),
    };
  }
}
