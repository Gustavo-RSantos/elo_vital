import 'package:elo_vital/src/database/app_settings_local_repository.dart';
import 'package:elo_vital/src/enums/font_scale_enum.dart';
import 'package:flutter/foundation.dart';

/// Aparência do app: tamanho do texto e alto contraste. A mudança vale na hora
/// e é guardada no aparelho. Se não der para salvar, a tela continua com a
/// escolha até o app fechar (não é um erro que a pessoa precise resolver).
class SettingsController extends ChangeNotifier {
  final AppSettingsLocalRepository settingsRepository;

  SettingsController({required this.settingsRepository});

  FontScaleEnum fontScale = FontScaleEnum.normal;
  bool highContrast = false;

  Future<void> load() async {
    try {
      fontScale = await settingsRepository.getFontScale();
      highContrast = await settingsRepository.isHighContrast();
    } catch (error) {
      debugPrint('Erro ao carregar as configurações de aparência: $error');
    }
    notifyListeners();
  }

  Future<void> setFontScale(FontScaleEnum scale) async {
    if (scale == fontScale) return;
    fontScale = scale;
    notifyListeners();

    try {
      await settingsRepository.setFontScale(scale);
    } catch (error) {
      debugPrint('Erro ao salvar o tamanho do texto: $error');
    }
  }

  Future<void> setHighContrast(bool value) async {
    if (value == highContrast) return;
    highContrast = value;
    notifyListeners();

    try {
      await settingsRepository.setHighContrast(value);
    } catch (error) {
      debugPrint('Erro ao salvar o alto contraste: $error');
    }
  }
}
