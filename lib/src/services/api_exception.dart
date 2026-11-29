/// Resposta de erro da API (qualquer status fora de 2xx).
///
/// O backend devolve erros no formato ProblemDetail (RFC 9457), com o texto em
/// português no campo `detail` e, nos erros de validação, o mapa `campos`.
/// [message] guarda esse texto quando ele existe.
class ApiException implements Exception {
  final int statusCode;
  final String? message;

  const ApiException(this.statusCode, [this.message]);

  /// Erro no servidor (5xx): a pessoa não pode corrigir nada, só tentar depois.
  bool get isServerError => statusCode >= 500;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// O token da sessão não vale mais (a API respondeu 401 a uma chamada que
/// levava token). O app encerra a sessão e leva a pessoa para o login.
class SessionExpiredException implements Exception {
  const SessionExpiredException();

  @override
  String toString() => 'SessionExpiredException';
}
