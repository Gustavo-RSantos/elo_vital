import 'package:elo_vital/src/services/api_client.dart';

/// Contatos de emergência pela API. Só é usado com USE_LOCAL_DATA=false.
///
/// Rotas (em /api/idosos/{idosoId}/contatos-emergencia):
/// GET            lista
/// POST           {"nome", "telefone", "parentesco"}
/// PUT    /{id}   {"nome", "telefone", "parentesco"}
/// DELETE /{id}
///
/// As respostas voltam como mapas (o repositório local os converte), porque
/// depois de cada mudança o controller busca a lista inteira de novo.
class EmergencyContactService {
  final ApiClient api;

  EmergencyContactService({required this.api});

  String get _base => '/idosos/${api.requireIdosoId}/contatos-emergencia';

  Future<List<Map<String, dynamic>>> fetchAll() async {
    final list = await api.get(_base) as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  Future<void> create({
    required String name,
    required String phone,
    String? relationship,
  }) async {
    await api.post(_base, body: _body(name, phone, relationship));
  }

  Future<void> update(
    int remoteId, {
    required String name,
    required String phone,
    String? relationship,
  }) async {
    await api.put('$_base/$remoteId', body: _body(name, phone, relationship));
  }

  Future<void> delete(int remoteId) async {
    await api.delete('$_base/$remoteId');
  }

  Map<String, Object?> _body(String name, String phone, String? relationship) {
    return {
      'nome': name,
      'telefone': phone,
      'parentesco': ?relationship,
    };
  }
}
