import 'dart:async';
import 'dart:io';

import 'package:elo_vital/src/services/api_exception.dart';
import 'package:elo_vital/src/services/auth_exception.dart';
import 'package:flutter/foundation.dart';

/// Transforma erros técnicos em mensagens claras e respeitosas.
class ErrorMessageHelper {
  ErrorMessageHelper._();

  static const String _serverError =
      'Não foi possível falar com o servidor. Tente de novo mais tarde.';

  static String fromException(Object error) {
    if (error is AuthException) return error.message;
    if (error is SessionExpiredException) {
      return 'Sua sessão terminou. Entre de novo para continuar.';
    }
    if (error is ApiException) {
      // Os erros 4xx da API já trazem um texto claro em português.
      final message = error.message;
      if (error.isServerError || message == null) return _serverError;
      return message;
    }
    if (error is TimeoutException) {
      return 'O servidor demorou para responder. Tente novamente.';
    }
    if (error is SocketException) {
      return 'Sem conexão com a internet. Verifique a sua rede e tente de novo.';
    }
    if (error is HttpException) return _serverError;

    debugPrint('Erro inesperado: $error');
    return 'Algo deu errado. Tente novamente.';
  }

  /// O erro é de conexão ou do servidor (e não da própria pessoa ou da
  /// sessão)? Nesses casos o app pode mostrar os dados salvos no celular.
  static bool isConnectivityError(Object error) {
    return error is TimeoutException ||
        error is SocketException ||
        error is HttpException ||
        (error is ApiException && error.isServerError);
  }
}
