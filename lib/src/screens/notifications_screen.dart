import 'package:elo_vital/src/controller/notification_controller.dart';
import 'package:elo_vital/src/enums/notification_permission_enum.dart';
import 'package:elo_vital/src/models/device_registration_model.dart';
import 'package:elo_vital/src/models/notification_model.dart';
import 'package:elo_vital/src/screens/reminder_screen.dart';
import 'package:elo_vital/src/theme/app_colors.dart';
import 'package:elo_vital/src/widgets/empty_state_widget.dart';
import 'package:elo_vital/src/widgets/error_message_widget.dart';
import 'package:elo_vital/src/widgets/notification_permission_card_widget.dart';
import 'package:elo_vital/src/widgets/notification_tile_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Central de notificações: os avisos dos remédios e das consultas, com a
/// marcação de lida e o convite para ativar os lembretes.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  void _open(BuildContext context, NotificationModel notification) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReminderScreen(notification: notification),
      ),
    );
  }

  Future<void> _copyToken(BuildContext context, String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Código do aparelho copiado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Notificações')),
      body: SafeArea(
        child: Consumer<NotificationController>(
          builder: (context, controller, child) {
            if (controller.isLoading && controller.notifications.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }

            final needsPermission =
                controller.permission != NotificationPermissionEnum.granted;

            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (controller.errorMessage != null) ...[
                  ErrorMessageWidget(message: controller.errorMessage!),
                  const SizedBox(height: 16),
                ],
                if (needsPermission) ...[
                  NotificationPermissionCardWidget(
                    permission: controller.permission,
                    onActivate: controller.requestPermission,
                  ),
                  const SizedBox(height: 24),
                ],
                if (controller.notifications.isEmpty)
                  const SizedBox(
                    height: 280,
                    child: EmptyStateWidget(
                      icon: Icons.notifications_none,
                      title: 'Nenhuma notificação',
                      message:
                          'Os avisos dos seus remédios e consultas aparecem aqui.',
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text('Seus avisos', style: textTheme.titleLarge),
                      ),
                      if (controller.unreadCount > 0)
                        TextButton(
                          onPressed: controller.markAllRead,
                          child: const Text('Marcar todas como lidas'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final notification in controller.notifications)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: NotificationTileWidget(
                        notification: notification,
                        onTap: () => _open(context, notification),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                _buildTestSection(context, controller),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Área para o time testar as notificações durante o desenvolvimento.
  Widget _buildTestSection(
    BuildContext context,
    NotificationController controller,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final token = controller.token;

    return Card(
      child: ExpansionTile(
        title: Text('Para testes (desenvolvimento)', style: textTheme.titleSmall),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text(
            controller.tokenKind == DeviceIdKind.installationId
                ? 'ID de instalação do aparelho (FID). O console de testes do '
                      'Firebase pede um token FCM e pode não aceitar este ID: '
                      'para testar, envie pelo backend.'
                : 'Código do aparelho (cole no console do Firebase para enviar '
                      'uma mensagem de teste):',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (token == null)
            Text(
              'Código indisponível neste aparelho.',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.error),
            )
          else ...[
            SelectableText(token, style: textTheme.bodySmall),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => _copyToken(context, token),
              child: const Text('Copiar código do aparelho'),
            ),
          ],
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: controller.addTestNotification,
            child: const Text('Criar notificação de teste'),
          ),
        ],
      ),
    );
  }
}
