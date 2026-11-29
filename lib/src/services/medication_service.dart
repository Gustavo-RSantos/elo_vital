import 'package:elo_vital/src/services/api_client.dart';

/// Cadastro de remédios (com os horários dos lembretes) pela API. Só é usado
/// com USE_LOCAL_DATA=false.
///
/// Rota usada:
/// POST /api/idosos/{idosoId}/medicamentos
///      {"nome", "dosagem", "horarios": ["08:00", "20:00"]}
///
/// Cada horário vira um lembrete diário: ele aparece na rotina do dia
/// (GET /lembretes) e o servidor manda o aviso no horário.
class MedicationService {
  final ApiClient api;

  MedicationService({required this.api});

  /// [times] no formato "HH:mm" (24 horas).
  Future<void> create({
    required String name,
    String? dosage,
    required List<String> times,
  }) async {
    await api.post(
      '/idosos/${api.requireIdosoId}/medicamentos',
      body: {'nome': name, 'dosagem': dosage, 'horarios': times},
    );
  }
}
