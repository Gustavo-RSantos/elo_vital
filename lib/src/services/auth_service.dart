import 'package:elo_vital/src/models/auth_session_model.dart';
import 'package:elo_vital/src/models/user_model.dart';
import 'package:elo_vital/src/services/api_client.dart';
import 'package:elo_vital/src/services/api_exception.dart';
import 'package:elo_vital/src/services/auth_exception.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';

/// Login e cadastro pela API (Spring Boot). Só é usado quando o app roda com
/// --dart-define=USE_LOCAL_DATA=false.
///
/// Rotas usadas:
/// POST /api/auth/login  {"email", "senha"}
///      -> {"token", "tipoToken", "usuario": {...}, "idosoId"}
/// POST /api/usuarios    {"nome", "email", "senha", "tipoPerfil"}  (pública)
/// POST /api/idosos      {"usuarioId", "dataNascimento"}           (com token)
/// GET  /api/idosos/{id} (para ler a data de nascimento)
///
/// O cadastro na API é feito em etapas: cria o usuário, entra com ele e cria o
/// perfil de idoso (que guarda a data de nascimento).
class AuthService {
  static const String _emailInUse = 'Já existe uma conta com este e-mail.';

  final ApiClient api;

  AuthService({required this.api});

  set onSessionExpired(void Function()? callback) {
    api.onSessionExpired = callback;
  }

  /// Volta a usar uma sessão salva (token e idoso) nas próximas chamadas.
  void restoreSession(AuthSessionModel session) {
    api.accessToken = session.token;
    api.idosoId = session.idosoId;
  }

  void clearSession() {
    api.accessToken = null;
    api.idosoId = null;
  }

  Future<AuthSessionModel> login({
    required String email,
    required String password,
  }) async {
    final auth = await _authenticate(email, password);
    _ensureElderProfile(auth);

    final idosoId = auth.idosoId;
    if (idosoId == null) {
      throw const AuthException(
        'O seu cadastro não foi concluído. Toque em "Criar conta" e use o '
        'mesmo e-mail e a mesma senha para concluir.',
      );
    }
    return _openSession(auth, idosoId);
  }

  Future<AuthSessionModel> register({
    required String name,
    required String email,
    required String password,
    required DateTime birthDate,
  }) async {
    var emailAlreadyUsed = false;
    try {
      await api.post(
        '/usuarios',
        authenticated: false,
        body: {
          'nome': name.trim(),
          'email': email.trim().toLowerCase(),
          'senha': password,
          'tipoPerfil': 'IDOSO',
        },
      );
    } on ApiException catch (error) {
      if (error.statusCode != 409) rethrow;
      emailAlreadyUsed = true;
    }

    // Se o e-mail já existe, pode ser um cadastro que parou no meio (usuário
    // criado, mas sem o perfil de idoso). Se a senha confere e falta só o
    // perfil, a gente conclui. Em qualquer outro caso, a conta já existe.
    final _LoginResult auth;
    try {
      auth = await _authenticate(email, password);
    } on AuthException {
      if (emailAlreadyUsed) throw const AuthException(_emailInUse);
      rethrow;
    }
    if (emailAlreadyUsed &&
        (auth.idosoId != null || auth.profile != 'IDOSO')) {
      throw const AuthException(_emailInUse);
    }

    final idosoId = auth.idosoId ?? await _createElderProfile(auth, birthDate);
    return _openSession(auth, idosoId, birthDate: birthDate);
  }

  Future<_LoginResult> _authenticate(String email, String password) async {
    try {
      final json =
          await api.post(
                '/auth/login',
                authenticated: false,
                body: {'email': email.trim().toLowerCase(), 'senha': password},
              )
              as Map<String, dynamic>;

      return _LoginResult(
        token: json['token'] as String,
        user: json['usuario'] as Map<String, dynamic>,
        idosoId: (json['idosoId'] as num?)?.toInt(),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        throw const AuthException('E-mail ou senha incorretos.');
      }
      rethrow;
    }
  }

  /// O app é da pessoa idosa. Cuidadores e familiares usam o painel web.
  void _ensureElderProfile(_LoginResult auth) {
    if (auth.profile == 'IDOSO') return;
    throw const AuthException(
      'Este aplicativo é para a pessoa idosa. Cuidadores e familiares '
      'acompanham pelo painel web.',
    );
  }

  Future<int> _createElderProfile(_LoginResult auth, DateTime birthDate) async {
    api.accessToken = auth.token;
    try {
      final json =
          await api.post(
                '/idosos',
                body: {
                  'usuarioId': auth.user['id'],
                  'dataNascimento': AppDateFormat.isoDate(birthDate),
                },
              )
              as Map<String, dynamic>;
      return (json['id'] as num).toInt();
    } catch (_) {
      api.accessToken = null;
      rethrow;
    }
  }

  /// Deixa o token e o idoso prontos para os próximos services e monta a sessão.
  Future<AuthSessionModel> _openSession(
    _LoginResult auth,
    int idosoId, {
    DateTime? birthDate,
  }) async {
    api.accessToken = auth.token;
    api.idosoId = idosoId;

    final resolvedBirthDate = birthDate ?? await _fetchBirthDate(idosoId);
    return AuthSessionModel(
      token: auth.token,
      idosoId: idosoId,
      user: UserModel.fromApi(auth.user, birthDate: resolvedBirthDate),
    );
  }

  /// A data de nascimento só enfeita o perfil: se não vier, o login segue.
  Future<DateTime?> _fetchBirthDate(int idosoId) async {
    try {
      final json = await api.get('/idosos/$idosoId') as Map<String, dynamic>;
      return DateTime.parse(json['dataNascimento'] as String);
    } catch (_) {
      return null;
    }
  }
}

class _LoginResult {
  final String token;
  final Map<String, dynamic> user;
  final int? idosoId;

  const _LoginResult({
    required this.token,
    required this.user,
    required this.idosoId,
  });

  String? get profile => user['tipoPerfil'] as String?;
}
