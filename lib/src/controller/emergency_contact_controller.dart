import 'package:elo_vital/src/database/emergency_contact_local_repository.dart';
import 'package:elo_vital/src/enums/environment_enum.dart';
import 'package:elo_vital/src/models/emergency_contact_model.dart';
import 'package:elo_vital/src/services/emergency_contact_service.dart';
import 'package:elo_vital/src/utils/error_message_helper.dart';
import 'package:flutter/foundation.dart';

/// Controla os contatos de emergência.
///
/// Com USE_LOCAL_DATA=true (padrão) ficam só no SQLite. Com USE_LOCAL_DATA=false
/// cada mudança vai primeiro à API; depois a lista é buscada de novo e guardada
/// no SQLite, que serve de cache: sem internet a pessoa ainda vê (e liga para)
/// os contatos da última sincronização, mas não consegue adicionar, editar nem
/// remover.
class EmergencyContactController extends ChangeNotifier {
  final EmergencyContactLocalRepository localRepository;
  final EmergencyContactService service;

  EmergencyContactController({
    required this.localRepository,
    required this.service,
  });

  List<EmergencyContactModel> contacts = [];
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  int? _userId;

  bool get _useLocalData => EnvironmentEnum.useLocalData.value == 'true';

  Future<void> load(int userId) async {
    _userId = userId;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _refresh(userId);
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> add({
    required String name,
    required String phone,
    String? relationship,
  }) {
    return _save((userId) async {
      if (_useLocalData) {
        await localRepository.add(
          userId: userId,
          name: name,
          phone: phone,
          relationship: relationship,
        );
      } else {
        await service.create(
          name: name,
          phone: phone,
          relationship: relationship,
        );
      }
    });
  }

  Future<bool> update(
    EmergencyContactModel contact, {
    required String name,
    required String phone,
    String? relationship,
  }) {
    return _save((userId) async {
      if (_useLocalData) {
        await localRepository.update(
          contact.id,
          name: name,
          phone: phone,
          relationship: relationship,
        );
      } else {
        await service.update(
          _remoteIdOf(contact),
          name: name,
          phone: phone,
          relationship: relationship,
        );
      }
    });
  }

  Future<bool> remove(EmergencyContactModel contact) {
    return _save((userId) async {
      if (_useLocalData) {
        await localRepository.delete(contact.id);
      } else {
        await service.delete(_remoteIdOf(contact));
      }
    });
  }

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  /// Limpa os dados ao sair da conta.
  void clear() {
    contacts = [];
    isLoading = false;
    isSaving = false;
    errorMessage = null;
    _userId = null;
    notifyListeners();
  }

  int _remoteIdOf(EmergencyContactModel contact) {
    final remoteId = contact.remoteId;
    if (remoteId == null) {
      throw StateError('Contato ${contact.id} não está na API.');
    }
    return remoteId;
  }

  /// Atualiza a lista. Com a API, busca e guarda no SQLite; sem conexão,
  /// mostra o que já estava guardado.
  Future<void> _refresh(int userId) async {
    if (_useLocalData) {
      contacts = await localRepository.getAll(userId);
      return;
    }

    try {
      final remote = await service.fetchAll();
      await localRepository.replaceFromApi(userId: userId, remote: remote);
    } catch (error) {
      if (!ErrorMessageHelper.isConnectivityError(error)) rethrow;
      debugPrint('Sem API, usando os contatos salvos no celular: $error');
    }
    contacts = await localRepository.getRemoteOnly(userId);
  }

  Future<bool> _save(Future<void> Function(int userId) action) async {
    final userId = _userId;
    if (userId == null) return false;

    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      await action(userId);
      await _refresh(userId);
      return true;
    } catch (error) {
      errorMessage = ErrorMessageHelper.fromException(error);
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }
}
