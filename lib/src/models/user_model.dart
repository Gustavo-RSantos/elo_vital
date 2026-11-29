/// Usuário (idoso) usado pelo app.
class UserModel {
  final int id;
  final String name;
  final String email;

  /// Pode ser nulo com a API: o login devolve só o usuário, e a data de
  /// nascimento vem do perfil do idoso (buscada em segundo plano).
  final DateTime? birthDate;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.birthDate,
  });

  /// Primeiro nome, usado na saudação ("Bom dia, Maria!").
  String get firstName {
    final parts = name.trim().split(' ');
    return parts.isEmpty ? '' : parts.first;
  }

  /// Formato do `UsuarioResponse` da API: {"id", "nome", "email", "tipoPerfil",
  /// "telefone", "tamanhoFonte", ...}. A data de nascimento não faz parte dele.
  factory UserModel.fromApi(Map<String, dynamic> json, {DateTime? birthDate}) {
    return UserModel(
      id: (json['id'] as num).toInt(),
      name: json['nome'] as String,
      email: json['email'] as String,
      birthDate: birthDate,
    );
  }

  /// Formato guardado no armazenamento seguro (sessão restaurada).
  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'birthDate': birthDate?.toIso8601String(),
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final birthDate = json['birthDate'] as String?;

    return UserModel(
      id: json['id'] as int,
      name: json['name'] as String,
      email: json['email'] as String,
      birthDate: birthDate == null ? null : DateTime.parse(birthDate),
    );
  }
}
