/// Mensagem recebida pelo Firebase Cloud Messaging, já sem depender do Firebase.
///
/// Formato esperado do backend (ajustar com o time):
/// notification: {"title": "Hora do remédio", "body": "Losartana, 1 comprimido"}
/// data: {"type": "medicine" | "measurement" | "water" | "exercise" |
///        "appointment" | "general", "refId": "12"}
/// O horário dos lembretes é sempre o de Brasília.
class PushMessageModel {
  final String? messageId;
  final String title;
  final String body;
  final Map<String, String> data;
  final DateTime receivedAt;

  const PushMessageModel({
    this.messageId,
    required this.title,
    required this.body,
    this.data = const {},
    required this.receivedAt,
  });

  String? get type => data['type'];

  /// Id do item a que o aviso se refere (ex.: o id da consulta).
  int? get referenceId => int.tryParse(data['refId'] ?? '');
}
