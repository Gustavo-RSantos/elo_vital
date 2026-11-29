import 'package:elo_vital/src/enums/notification_permission_enum.dart';
import 'package:elo_vital/src/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Aviso no topo da Central quando os lembretes não estão ativos, explicando
/// o motivo e o que fazer.
class NotificationPermissionCardWidget extends StatelessWidget {
  const NotificationPermissionCardWidget({
    super.key,
    required this.permission,
    required this.onActivate,
  });

  final NotificationPermissionEnum permission;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final (title, message) = switch (permission) {
      NotificationPermissionEnum.denied => (
        'Os lembretes estão bloqueados',
        'Abra as configurações do celular e permita as notificações do '
            'Elo Vital para receber os avisos dos seus remédios e consultas.',
      ),
      NotificationPermissionEnum.unavailable => (
        'Lembretes indisponíveis neste aparelho',
        'Este aparelho ainda não está preparado para receber lembretes.',
      ),
      _ => (
        'Ative os lembretes',
        'Receba avisos na hora dos seus remédios e das suas consultas.',
      ),
    };
    final canActivate = permission == NotificationPermissionEnum.unknown;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.orange, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.notifications_off_outlined,
                color: AppColors.warningText,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.warningText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.warningText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (canActivate) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onActivate,
              child: const Text('Ativar lembretes'),
            ),
          ],
        ],
      ),
    );
  }
}
