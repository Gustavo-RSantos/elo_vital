/// Tipo do identificador que o Firebase deu ao aparelho.
enum DeviceIdKind {
  /// Firebase Installation ID (FID), obtido com `register()` (firebase_messaging
  /// 17 ou mais novo). É o jeito atual.
  installationId,

  /// Token de registro do FCM, obtido com `getToken()`. Jeito antigo (marcado
  /// como obsoleto no firebase_messaging 17), usado só como reserva.
  fcmToken,
}

/// Identificador do aparelho que o backend usa para enviar os pushes.
class DeviceRegistration {
  final String id;
  final DeviceIdKind kind;

  const DeviceRegistration({required this.id, required this.kind});

  /// Valor enviado ao backend no campo `tipoToken`.
  String get kindLabel {
    return switch (kind) {
      DeviceIdKind.installationId => 'FID',
      DeviceIdKind.fcmToken => 'FCM',
    };
  }
}
