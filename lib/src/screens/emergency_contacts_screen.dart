import 'package:elo_vital/src/controller/auth_controller.dart';
import 'package:elo_vital/src/controller/emergency_contact_controller.dart';
import 'package:elo_vital/src/models/emergency_contact_model.dart';
import 'package:elo_vital/src/screens/emergency_contact_form_screen.dart';
import 'package:elo_vital/src/services/device_actions_service.dart';
import 'package:elo_vital/src/theme/app_colors.dart';
import 'package:elo_vital/src/theme/app_theme.dart';
import 'package:elo_vital/src/widgets/empty_state_widget.dart';
import 'package:elo_vital/src/widgets/error_message_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lista de contatos de emergência, com botão grande para ligar.
class EmergencyContactsScreen extends StatelessWidget {
  const EmergencyContactsScreen({super.key});

  Future<void> _reload(BuildContext context) async {
    final userId = context.read<AuthController>().currentUser?.id;
    if (userId == null) return;
    await context.read<EmergencyContactController>().load(userId);
  }

  Future<void> _openForm(
    BuildContext context, {
    EmergencyContactModel? contact,
  }) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EmergencyContactFormScreen(contact: contact),
      ),
    );
    if (saved != true || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(contact == null ? 'Contato salvo.' : 'Contato atualizado.'),
      ),
    );
  }

  Future<void> _call(BuildContext context, EmergencyContactModel contact) async {
    final messenger = ScaffoldMessenger.of(context);
    final started = await context.read<DeviceActionsService>().callNumber(
      contact.phone,
    );
    if (started) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Não foi possível abrir o telefone. O número de ${contact.name} é '
          '${contact.phone}.',
        ),
      ),
    );
  }

  Future<void> _confirmRemove(
    BuildContext context,
    EmergencyContactModel contact,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover contato?'),
        content: Text('${contact.name} não aparecerá mais na sua lista.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final success = await context.read<EmergencyContactController>().remove(
      contact,
    );
    if (!context.mounted) return;

    final controller = context.read<EmergencyContactController>();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Contato removido.'
              : controller.errorMessage ?? 'Não foi possível remover.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contatos de emergência')),
      body: SafeArea(
        child: Consumer<EmergencyContactController>(
          builder: (context, controller, child) {
            if (controller.isLoading && controller.contacts.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }

            if (controller.contacts.isEmpty) {
              return Column(
                children: [
                  if (controller.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: ErrorMessageWidget(
                        message: controller.errorMessage!,
                        onRetry: () => _reload(context),
                      ),
                    ),
                  Expanded(
                    child: EmptyStateWidget(
                      icon: Icons.contact_phone_outlined,
                      title: 'Nenhum contato ainda',
                      message:
                          'Adicione alguém de confiança para ligar com um '
                          'toque quando precisar.',
                      actionLabel: 'Adicionar contato',
                      onAction: () => _openForm(context),
                    ),
                  ),
                ],
              );
            }

            return RefreshIndicator(
              onRefresh: () => _reload(context),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (controller.errorMessage != null) ...[
                    ErrorMessageWidget(message: controller.errorMessage!),
                    const SizedBox(height: 16),
                  ],
                  for (final contact in controller.contacts) ...[
                    _ContactCard(
                      contact: contact,
                      onCall: () => _call(context, contact),
                      onEdit: () => _openForm(context, contact: contact),
                      onRemove: () => _confirmRemove(context, contact),
                    ),
                    const SizedBox(height: 16),
                  ],
                  ElevatedButton.icon(
                    style: AppTheme.accentButtonStyle,
                    onPressed: () => _openForm(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar contato'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.contact,
    required this.onCall,
    required this.onEdit,
    required this.onRemove,
  });

  final EmergencyContactModel contact;
  final VoidCallback onCall;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final relationship = contact.relationship;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.account_circle_outlined,
                  size: 40,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(contact.name, style: textTheme.titleSmall),
                      if (relationship != null && relationship.isNotEmpty)
                        Text(relationship, style: textTheme.bodySmall),
                      Text(contact.phone, style: textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onCall,
              icon: const Icon(Icons.call),
              label: Text('Ligar para ${contact.name.split(' ').first}'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar'),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: onRemove,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remover'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
