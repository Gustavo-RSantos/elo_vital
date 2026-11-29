import 'dart:convert';
import 'dart:io';

import 'package:elo_vital/src/enums/environment_enum.dart';
import 'package:elo_vital/src/services/api_exception.dart';
import 'package:elo_vital/src/services/auth_exception.dart';
import 'package:http/http.dart' as http;

/// Cliente HTTP único do app para a API Spring Boot (prefixo `/api`).
///
/// Centraliza o que antes se repetia em cada service: URL base, cabeçalhos,
/// token JWT, timeout, leitura do JSON e tradução dos erros. Também guarda o
/// contexto da sessão: o token e o id do idoso, que entra nas rotas
/// `/api/idosos/{idosoId}/...`.
class ApiClient {
  static const Duration _timeout = Duration(seconds: 60);

  String? _accessToken;
  bool _expiredNotified = false;

  /// Id do idoso logado (vem do login). Usado nas rotas `/idosos/{id}/...`.
  int? idosoId;

  /// Chamado uma única vez quando a API recusa o token (401). Quem escuta
  /// (AuthController) encerra a sessão.
  void Function()? onSessionExpired;

  String? get accessToken => _accessToken;

  set accessToken(String? value) {
    _accessToken = value;
    _expiredNotified = false;
  }

  int get requireIdosoId {
    final id = idosoId;
    if (id == null) {
      throw const AuthException('Sessão inválida. Entre novamente.');
    }
    return id;
  }

  Future<Object?> get(String path, {Map<String, String>? query}) {
    return _send('GET', path, query: query);
  }

  Future<Object?> post(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _send('POST', path, body: body, authenticated: authenticated);
  }

  Future<Object?> put(String path, {Object? body}) {
    return _send('PUT', path, body: body);
  }

  Future<Object?> patch(String path, {Object? body}) {
    return _send('PATCH', path, body: body);
  }

  Future<Object?> delete(String path, {Object? body}) {
    return _send('DELETE', path, body: body);
  }

  Future<Object?> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse(
      '${EnvironmentEnum.apiBaseUrl.value}/api$path',
    ).replace(queryParameters: query);
    final token = authenticated ? _accessToken : null;

    final request = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json; charset=utf-8';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await (() async {
        final streamed = await request.send();
        return http.Response.fromStream(streamed);
      })().timeout(_timeout);
    } on http.ClientException catch (error) {
      // Falha de conexão: o resto do app trata como "sem internet".
      throw SocketException(error.message);
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      if (response.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    if (status == 401 && token != null) {
      _notifySessionExpired();
      throw const SessionExpiredException();
    }
    throw ApiException(status, _problemMessage(response));
  }

  void _notifySessionExpired() {
    if (_expiredNotified) return;
    _expiredNotified = true;
    onSessionExpired?.call();
  }

  /// Lê a mensagem do ProblemDetail: o primeiro erro de campo, se houver, ou o
  /// `detail`. Devolve null se o corpo não for um JSON nesse formato.
  String? _problemMessage(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;

    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is! Map<String, dynamic>) return null;

      final fields = json['campos'];
      if (fields is Map && fields.isNotEmpty) {
        return fields.values.first.toString();
      }
      final detail = json['detail'];
      return detail is String && detail.isNotEmpty ? detail : null;
    } on FormatException {
      return null;
    }
  }
}
