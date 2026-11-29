import 'package:elo_vital/src/models/emergency_contact_model.dart';

/// Linha da tabela `emergency_contacts` do SQLite.
class EmergencyContactLocalEntity {
  final int? id;
  final int userId;
  final String name;
  final String phone;
  final String? relationship;
  final int? remoteId;

  const EmergencyContactLocalEntity({
    this.id,
    required this.userId,
    required this.name,
    required this.phone,
    this.relationship,
    this.remoteId,
  });

  factory EmergencyContactLocalEntity.fromMap(Map<String, Object?> map) {
    return EmergencyContactLocalEntity(
      id: map['id'] as int,
      userId: map['user_id'] as int,
      name: map['name'] as String,
      phone: map['phone'] as String,
      relationship: map['relationship'] as String?,
      remoteId: map['remote_id'] as int?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'name': name,
      'phone': phone,
      'relationship': relationship,
      'remote_id': remoteId,
    };
  }

  EmergencyContactModel toModel() {
    return EmergencyContactModel(
      id: id!,
      remoteId: remoteId,
      name: name,
      phone: phone,
      relationship: relationship,
    );
  }
}
