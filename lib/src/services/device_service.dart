import 'package:elo_vital/src/models/device_registration_model.dart';
import 'package:elo_vital/src/services/api_client.dart';
import 'package:flutter/foundation.dart';

/// Cadastro do aparelho na API, para o backend saber para onde enviar os
/// pushes. Só é usado com USE_LOCAL_DATA=false.
///
/// ATENÇÃO: estas rotas ainda NÃO existem no backend (há a entidade
/// Dispositivo, mas nenhum controller). Contrato que o app espera:
///
/// POST   /api/dispositivos  {"token": "...", "tipoToken": "FID" | "FCM",
///                            "plataforma": "ANDROID" | "IOS"}
/// DELETE /api/dispositivos  {"token": "..."}
///
/// Como `token_push` é único na tabela, o POST deve funcionar como "upsert":
/// se o código já existe (por exemplo, de outro usuário que usou o mesmo
/// aparelho), passa a pertencer ao usuário logado.
class DeviceService {
  final ApiClient api;

  DeviceService({required this.api});

  Future<void> register(DeviceRegistration registration) async {
    await api.post(
      '/dispositivos',
      body: {
        'token': registration.id,
        'tipoToken': registration.kindLabel,
        'plataforma': _platform,
      },
    );
  }

  Future<void> unregister(String token) async {
    await api.delete('/dispositivos', body: {'token': token});
  }

  String get _platform {
    return defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID';
  }
}
