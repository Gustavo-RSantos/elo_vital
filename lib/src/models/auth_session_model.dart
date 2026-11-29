import 'dart:convert';

import 'package:elo_vital/src/models/user_model.dart';

/// Sessão aberta com a API: o token JWT, o usuário e o id do idoso.
class AuthSessionModel {
  final String token;
  final UserModel user;
  final int idosoId;

  const AuthSessionModel({
    required this.token,
    required this.user,
    required this.idosoId,
  });

  /// O token (JWT) já venceu? Lê o campo `exp` do próprio token, sem chamar a
  /// API. Um token ilegível conta como vencido. Usa 1 minuto de folga.
  bool get isExpired {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;

      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final exp = (jsonDecode(payload) as Map<String, dynamic>)['exp'] as num;
      final nowInSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return nowInSeconds >= exp.toInt() - 60;
    } catch (_) {
      return true;
    }
  }

  Map<String, Object?> toJson() {
    return {'token': token, 'idosoId': idosoId, 'user': user.toJson()};
  }

  factory AuthSessionModel.fromJson(Map<String, dynamic> json) {
    return AuthSessionModel(
      token: json['token'] as String,
      idosoId: json['idosoId'] as int,
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}
