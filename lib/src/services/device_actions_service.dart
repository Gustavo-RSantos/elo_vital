import 'package:app_settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ações que saem do app: ligar para um número e abrir as configurações do
/// celular. Fica isolado aqui para os pacotes (url_launcher e app_settings)
/// aparecerem num lugar só.
class DeviceActionsService {
  const DeviceActionsService();

  /// Abre o discador com o número já preenchido (a pessoa só toca em ligar).
  /// Devolve false se o aparelho não puder fazer ligações.
  Future<bool> callNumber(String phone) async {
    final number = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (number.isEmpty) return false;

    try {
      return await launchUrl(Uri(scheme: 'tel', path: number));
    } catch (error) {
      debugPrint('Não foi possível abrir o discador: $error');
      return false;
    }
  }

  /// Abre a tela de notificações do Elo Vital nas configurações do celular.
  Future<bool> openNotificationSettings() async {
    try {
      await AppSettings.openAppSettings(type: AppSettingsType.notification);
      return true;
    } catch (error) {
      debugPrint('Não foi possível abrir as configurações: $error');
      return false;
    }
  }
}
