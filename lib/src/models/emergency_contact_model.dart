/// Contato de emergência da pessoa (alguém para ligar numa urgência).
class EmergencyContactModel {
  /// Id no SQLite do celular (é o que as telas usam).
  final int id;

  /// Id na API. Nulo para contatos só locais (modo de teste sem API).
  final int? remoteId;

  final String name;
  final String phone;

  /// "Filha", "Vizinho"... Opcional.
  final String? relationship;

  const EmergencyContactModel({
    required this.id,
    this.remoteId,
    required this.name,
    required this.phone,
    this.relationship,
  });

  /// Contato como a API devolve (`/api/idosos/{id}/contatos-emergencia`):
  /// {"id", "nome", "telefone", "parentesco"}. O `id` local é definido quando o
  /// contato é guardado no SQLite.
  static ({int remoteId, String name, String phone, String? relationship})
  parseApi(Map<String, dynamic> json) {
    return (
      remoteId: (json['id'] as num).toInt(),
      name: json['nome'] as String,
      phone: json['telefone'] as String,
      relationship: json['parentesco'] as String?,
    );
  }
}
