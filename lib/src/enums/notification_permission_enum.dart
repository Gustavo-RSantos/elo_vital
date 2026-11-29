/// Situação da permissão para receber notificações no aparelho.
enum NotificationPermissionEnum {
  /// O Firebase não está configurado neste aparelho (sem notificações).
  unavailable,

  /// A pessoa ainda não escolheu.
  unknown,

  /// Notificações permitidas.
  granted,

  /// Notificações bloqueadas.
  denied,
}
