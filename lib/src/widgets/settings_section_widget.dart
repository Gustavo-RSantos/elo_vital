import 'package:elo_vital/src/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Bloco da tela de Configurações: título da seção e um cartão com as opções.
class SettingsSectionWidget extends StatelessWidget {
  const SettingsSectionWidget({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: textTheme.titleMedium),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

/// Linha tocável de Configurações: ícone, título, explicação e seta.
class SettingsNavTileWidget extends StatelessWidget {
  const SettingsNavTileWidget({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      minTileHeight: 72,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Icon(icon, size: 32, color: AppColors.primary),
      title: Text(title, style: textTheme.titleSmall),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: textTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right, size: 32),
      onTap: onTap,
    );
  }
}
