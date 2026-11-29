import 'dart:convert';

import 'package:elo_vital/src/models/auth_session_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda a sessão da API (token JWT + usuário) no armazenamento seguro do
/// aparelho (Keystore no Android, Keychain no iOS), para a pessoa continuar
/// logada quando fechar e abrir o app.
class SessionStorage {
  static const String _key = 'auth_session';

  final FlutterSecureStorage _storage;

  const SessionStorage([this._storage = const FlutterSecureStorage()]);

  /// Sessão salva, ou null se não houver (ou se não puder ser lida).
  Future<AuthSessionModel?> read() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return null;
      return AuthSessionModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (error) {
      debugPrint('Não foi possível ler a sessão salva: $error');
      return null;
    }
  }

  Future<void> save(AuthSessionModel session) async {
    try {
      await _storage.write(key: _key, value: jsonEncode(session.toJson()));
    } catch (error) {
      // Sem salvar, a pessoa só precisará entrar de novo na próxima abertura.
      debugPrint('Não foi possível salvar a sessão: $error');
    }
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (error) {
      debugPrint('Não foi possível apagar a sessão salva: $error');
    }
  }
}
