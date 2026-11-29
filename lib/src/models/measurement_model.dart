import 'package:elo_vital/src/enums/glucose_moment_enum.dart';
import 'package:elo_vital/src/enums/measurement_type_enum.dart';
import 'package:elo_vital/src/enums/reading_status_enum.dart';
import 'package:elo_vital/src/utils/health_classifier.dart';

/// Uma medição de saúde: pressão arterial ou glicemia.
class MeasurementModel {
  final int id;
  final MeasurementTypeEnum type;
  final int? systolic;
  final int? diastolic;
  final int? glucose;

  /// Nulo nas medições que vieram da API (ela ainda não guarda o momento).
  final GlucoseMomentEnum? glucoseMoment;
  final DateTime measuredAt;

  const MeasurementModel({
    required this.id,
    required this.type,
    this.systolic,
    this.diastolic,
    this.glucose,
    this.glucoseMoment,
    required this.measuredAt,
  });

  /// Normal ou Atenção, calculado a partir dos valores.
  ReadingStatusEnum get status {
    if (type == MeasurementTypeEnum.bloodPressure) {
      return HealthClassifier.bloodPressure(
        systolic: systolic!,
        diastolic: diastolic!,
      );
    }
    return HealthClassifier.glucose(value: glucose!, moment: glucoseMoment);
  }

  /// Ex.: "120 / 80 mmHg" ou "95 mg/dL".
  String get valueLabel {
    if (type == MeasurementTypeEnum.bloodPressure) {
      return '$systolic / $diastolic mmHg';
    }
    return '$glucose mg/dL';
  }

  MeasurementModel copyWith({GlucoseMomentEnum? glucoseMoment}) {
    return MeasurementModel(
      id: id,
      type: type,
      systolic: systolic,
      diastolic: diastolic,
      glucose: glucose,
      glucoseMoment: glucoseMoment ?? this.glucoseMoment,
      measuredAt: measuredAt,
    );
  }

  /// Formato do `MedicaoResponse` da API: {"id", "idosoId", "tipo": "PRESSAO" |
  /// "GLICEMIA", "dataHora": "2026-11-20T12:00:00Z", "data", "sistolica",
  /// "diastolica", "glicemia"}. A hora vem em UTC e é convertida para a local.
  factory MeasurementModel.fromJson(Map<String, dynamic> json) {
    final type = switch (json['tipo'] as String) {
      'PRESSAO' => MeasurementTypeEnum.bloodPressure,
      'GLICEMIA' => MeasurementTypeEnum.glucose,
      final other => throw FormatException('Tipo de medição desconhecido: $other'),
    };

    return MeasurementModel(
      id: (json['id'] as num).toInt(),
      type: type,
      systolic: (json['sistolica'] as num?)?.toInt(),
      diastolic: (json['diastolica'] as num?)?.toInt(),
      glucose: (json['glicemia'] as num?)?.toInt(),
      measuredAt: DateTime.parse(json['dataHora'] as String).toLocal(),
    );
  }
}
