import 'package:elo_vital/src/enums/appointment_status_enum.dart';

/// Uma consulta como a API a devolve (`ConsultaResponse`). Serve só para levar
/// os dados da API até o SQLite: lá ela vira um `AppointmentModel` com o id
/// local, e o [remoteId] fica guardado na coluna `remote_id`.
class AppointmentRemoteModel {
  final int remoteId;

  /// Id, na API, da consulta que originou esta (remarcação ou retorno).
  final int? remoteOriginId;
  final String specialty;
  final String? doctorName;

  /// Já convertida para o horário local do aparelho.
  final DateTime scheduledAt;
  final String? location;
  final String? preparation;
  final AppointmentStatusEnum status;
  final String? postNotes;
  final List<int> reminderMinutes;

  const AppointmentRemoteModel({
    required this.remoteId,
    this.remoteOriginId,
    required this.specialty,
    this.doctorName,
    required this.scheduledAt,
    this.location,
    this.preparation,
    required this.status,
    this.postNotes,
    this.reminderMinutes = const [],
  });

  /// Formato do `ConsultaResponse`: {"id", "especialidade", "medicoNome",
  /// "dataHora": "2026-12-01T12:30:00Z", "localAtendimento", "preparo",
  /// "status": "AGENDADA" | "REALIZADA" | "CANCELADA" | "FALTEI" | "REMARCADA",
  /// "anotacaoPosConsulta", "consultaOrigemId", "lembretesMinutos": [1440, 120]}.
  factory AppointmentRemoteModel.fromApi(Map<String, dynamic> json) {
    return AppointmentRemoteModel(
      remoteId: (json['id'] as num).toInt(),
      remoteOriginId: (json['consultaOrigemId'] as num?)?.toInt(),
      specialty: json['especialidade'] as String,
      doctorName: json['medicoNome'] as String?,
      scheduledAt: DateTime.parse(json['dataHora'] as String).toLocal(),
      location: json['localAtendimento'] as String?,
      preparation: json['preparo'] as String?,
      status: _statusFromApi(json['status'] as String),
      postNotes: json['anotacaoPosConsulta'] as String?,
      reminderMinutes: ((json['lembretesMinutos'] as List<dynamic>?) ?? [])
          .map((minutes) => (minutes as num).toInt())
          .toList(),
    );
  }

  static AppointmentStatusEnum _statusFromApi(String value) {
    return switch (value) {
      'AGENDADA' => AppointmentStatusEnum.scheduled,
      'REALIZADA' => AppointmentStatusEnum.completed,
      'CANCELADA' => AppointmentStatusEnum.canceled,
      'FALTEI' => AppointmentStatusEnum.missed,
      'REMARCADA' => AppointmentStatusEnum.rescheduled,
      _ => throw FormatException('Status de consulta desconhecido: $value'),
    };
  }
}
