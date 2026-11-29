import 'package:elo_vital/src/enums/activity_type_enum.dart';
import 'package:elo_vital/src/enums/routine_status_enum.dart';

/// Uma tarefa da rotina do dia: remédio, medição, água, exercício ou consulta.
class RoutineItemModel {
  final int id;
  final ActivityTypeEnum type;
  final String title;
  final String subtitle;
  final DateTime scheduledAt;
  final RoutineStatusEnum status;

  /// Só nas consultas: id da consulta que originou esta tarefa (a tarefa é
  /// montada na hora a partir da agenda de consultas).
  final int? appointmentId;

  /// Só nas tarefas que vieram da API: código do lembrete ("MED-12",
  /// "AGUA-3" ou "MEDICAO-5"). O [id] continua sendo o da linha no SQLite.
  final String? remoteCode;

  const RoutineItemModel({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.scheduledAt,
    required this.status,
    this.appointmentId,
    this.remoteCode,
  });

  bool get isDone => status == RoutineStatusEnum.done;

  bool get isSkipped => status == RoutineStatusEnum.skipped;

  /// A situação desta tarefa é enviada para a API? Não é, nas tarefas locais
  /// nem nas medições (a medição fica feita quando o valor é registrado).
  bool get syncsStatusWithApi {
    final code = remoteCode;
    return code != null && !code.startsWith('MEDICAO-');
  }

  RoutineItemModel copyWith({RoutineStatusEnum? status}) {
    return RoutineItemModel(
      id: id,
      type: type,
      title: title,
      subtitle: subtitle,
      scheduledAt: scheduledAt,
      status: status ?? this.status,
      appointmentId: appointmentId,
      remoteCode: remoteCode,
    );
  }

  static final RegExp _detailRegExp = RegExp(r'^(.*?)\s*\((.*)\)$');

  /// Formato do `LembreteItemResponse` da API: {"id": "MED-1", "horario":
  /// "07:30", "tipo": "medication" | "water" | "measurement", "descricao":
  /// "Losartana (50 mg)", "status": "pending" | "done" | "missed"}.
  ///
  /// A `descricao` vira título e subtítulo: o que vem entre parênteses
  /// ("50 mg", "250 ml") fica no subtítulo. O [id] é provisório (0) e só passa
  /// a valer depois de salvo no SQLite. Devolve null para tipos desconhecidos.
  static RoutineItemModel? tryFromApi(
    Map<String, dynamic> json, {
    required DateTime day,
  }) {
    final type = switch (json['tipo'] as String) {
      'medication' => ActivityTypeEnum.medicine,
      'water' => ActivityTypeEnum.water,
      'measurement' => ActivityTypeEnum.measurement,
      _ => null,
    };
    if (type == null) return null;

    final time = (json['horario'] as String).split(':');
    final description = json['descricao'] as String;
    final match = _detailRegExp.firstMatch(description);

    return RoutineItemModel(
      id: 0,
      type: type,
      title: match?.group(1) ?? description,
      subtitle: match?.group(2) ?? '',
      scheduledAt: DateTime(
        day.year,
        day.month,
        day.day,
        int.parse(time[0]),
        int.parse(time[1]),
      ),
      status: switch (json['status'] as String) {
        'done' => RoutineStatusEnum.done,
        'missed' => RoutineStatusEnum.skipped,
        _ => RoutineStatusEnum.pending,
      },
      remoteCode: json['id'] as String,
    );
  }
}
