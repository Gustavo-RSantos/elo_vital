/// Validações simples dos formulários, com mensagens claras para o usuário.
class FormValidators {
  FormValidators._();

  static final RegExp _emailRegExp = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? requiredField(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  static String? name(String? value) {
    final emptyError = FormValidators.requiredField(value, 'Digite o seu nome.');
    if (emptyError != null) return emptyError;
    if (value!.trim().length < 3) return 'Digite o seu nome completo.';
    return null;
  }

  static String? email(String? value) {
    final emptyError = FormValidators.requiredField(value, 'Digite o seu e-mail.');
    if (emptyError != null) return emptyError;
    if (!_emailRegExp.hasMatch(value!.trim())) {
      return 'Digite um e-mail válido, como exemplo@email.com.';
    }
    return null;
  }

  static String? newPassword(String? value) {
    final emptyError = FormValidators.requiredField(value, 'Crie uma senha.');
    if (emptyError != null) return emptyError;
    // A API exige de 8 a 72 caracteres (limite do BCrypt).
    if (value!.length < 8) return 'A senha precisa ter pelo menos 8 caracteres.';
    if (value.length > 72) return 'A senha pode ter no máximo 72 caracteres.';
    return null;
  }

  /// Número inteiro dentro de uma faixa (usado nas medições de saúde).
  static String? integerInRange(
    String? value, {
    required String emptyMessage,
    required int min,
    required int max,
    required String rangeMessage,
  }) {
    final emptyError = requiredField(value, emptyMessage);
    if (emptyError != null) return emptyError;

    final number = int.tryParse(value!.trim());
    if (number == null || number < min || number > max) return rangeMessage;
    return null;
  }

  /// Nome de um contato (não exige nome completo, como em [name]).
  static String? contactName(String? value) {
    final emptyError = requiredField(value, 'Digite o nome do contato.');
    if (emptyError != null) return emptyError;
    if (value!.trim().length < 2) return 'Digite o nome do contato.';
    return null;
  }

  /// Telefone com DDD: aceita espaços, parênteses, traço e "+", e exige de 10
  /// a 13 números (DDD + número, com ou sem o código do país).
  static String? phone(String? value) {
    final emptyError = requiredField(value, 'Digite o telefone.');
    if (emptyError != null) return emptyError;

    final digits = value!.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 13) {
      return 'Digite o telefone com DDD, como (11) 91234-5678.';
    }
    return null;
  }
}
