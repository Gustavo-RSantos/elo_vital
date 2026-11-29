import 'package:elo_vital/src/controller/appointment_controller.dart';
import 'package:elo_vital/src/controller/auth_controller.dart';
import 'package:elo_vital/src/controller/emergency_contact_controller.dart';
import 'package:elo_vital/src/controller/measurement_controller.dart';
import 'package:elo_vital/src/controller/notification_controller.dart';
import 'package:elo_vital/src/controller/routine_controller.dart';
import 'package:elo_vital/src/controller/settings_controller.dart';
import 'package:elo_vital/src/controller/water_controller.dart';
import 'package:elo_vital/src/enums/font_scale_enum.dart';
import 'package:elo_vital/src/enums/notification_permission_enum.dart';
import 'package:elo_vital/src/models/user_model.dart';
import 'package:elo_vital/src/screens/emergency_contacts_screen.dart';
import 'package:elo_vital/src/screens/login_screen.dart';
import 'package:elo_vital/src/screens/notifications_screen.dart';
import 'package:elo_vital/src/services/device_actions_service.dart';
import 'package:elo_vital/src/theme/app_colors.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';
import 'package:elo_vital/src/widgets/settings_section_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Configurações: conta, contatos de emergência, tamanho do texto, alto
/// contraste, lembretes (notificações) e sair da conta.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final userId = context.read<AuthController>().currentUser?.id;
      if (userId != null) {
        context.read<EmergencyContactController>().load(userId);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// A pessoa pode ter liberado as notificações nas configurações do celular:
  /// ao voltar para o app, a situação é conferida de novo.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<NotificationController>().refreshPermission();
    }
  }

  Future<void> _openNotificationSettings() async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await context
        .read<DeviceActionsService>()
        .openNotificationSettings();
    if (opened) return;

    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Abra as configurações do celular, toque em Aplicativos > Elo Vital '
          '> Notificações e permita os avisos.',
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Sair da conta?'),
          content: const Text(
            'Você precisará entrar de novo para ver a sua rotina.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sair'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final authController = context.read<AuthController>();
    final routineController = context.read<RoutineController>();
    final measurementController = context.read<MeasurementController>();
    final waterController = context.read<WaterController>();
    final appointmentController = context.read<AppointmentController>();
    final contactController = context.read<EmergencyContactController>();
    final notificationController = context.read<NotificationController>();
    // O aparelho é desvinculado antes de encerrar a sessão, porque o aviso ao
    // backend usa o token da sessão.
    await notificationController.signOut();
    await authController.logout();
    routineController.clear();
    measurementController.clear();
    waterController.clear();
    appointmentController.clear();
    contactController.clear();
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = context.watch<AuthController>().currentUser;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Configurações', style: textTheme.headlineMedium),
            const SizedBox(height: 24),
            _AccountCard(user: user),
            const SizedBox(height: 24),
            _buildEmergencySection(context),
            const SizedBox(height: 24),
            _buildAppearanceSection(context),
            const SizedBox(height: 24),
            _buildNotificationsSection(context),
            const SizedBox(height: 32),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Sair da conta'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencySection(BuildContext context) {
    final count = context.watch<EmergencyContactController>().contacts.length;
    final subtitle = switch (count) {
      0 => 'Nenhum contato cadastrado',
      1 => '1 contato cadastrado',
      _ => '$count contatos cadastrados',
    };

    return SettingsSectionWidget(
      title: 'Segurança',
      children: [
        SettingsNavTileWidget(
          icon: Icons.contact_phone_outlined,
          title: 'Contatos de emergência',
          subtitle: subtitle,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const EmergencyContactsScreen(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppearanceSection(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final textTheme = Theme.of(context).textTheme;

    return SettingsSectionWidget(
      title: 'Texto e cores',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Tamanho do texto', style: textTheme.titleSmall),
          ),
        ),
        for (final scale in FontScaleEnum.values)
          _FontScaleOption(
            scale: scale,
            isSelected: scale == settings.fontScale,
            onTap: () => settings.setFontScale(scale),
          ),
        const Divider(height: 1),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          title: Text('Alto contraste', style: textTheme.titleSmall),
          subtitle: Text(
            'Bordas e textos mais fortes, fundo branco.',
            style: textTheme.bodySmall,
          ),
          value: settings.highContrast,
          onChanged: settings.setHighContrast,
        ),
      ],
    );
  }

  Widget _buildNotificationsSection(BuildContext context) {
    final controller = context.watch<NotificationController>();
    final textTheme = Theme.of(context).textTheme;

    final (icon, title, message, color) = switch (controller.permission) {
      NotificationPermissionEnum.granted => (
        Icons.notifications_active_outlined,
        'Lembretes ativados',
        'Você recebe avisos dos remédios, medições e consultas.',
        AppColors.successText,
      ),
      NotificationPermissionEnum.denied => (
        Icons.notifications_off_outlined,
        'Lembretes bloqueados',
        'O celular está bloqueando os avisos do Elo Vital.',
        AppColors.warningText,
      ),
      NotificationPermissionEnum.unavailable => (
        Icons.notifications_off_outlined,
        'Lembretes indisponíveis',
        'Este aparelho ainda não está preparado para receber lembretes.',
        AppColors.warningText,
      ),
      NotificationPermissionEnum.unknown => (
        Icons.notifications_none,
        'Lembretes desativados',
        'Ative para ser avisado na hora dos remédios e das consultas.',
        AppColors.warningText,
      ),
    };

    final unread = controller.unreadCount;

    return SettingsSectionWidget(
      title: 'Lembretes',
      children: [
        ListTile(
          minTileHeight: 72,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Icon(icon, size: 32, color: color),
          title: Text(title, style: textTheme.titleSmall),
          subtitle: Text(message, style: textTheme.bodySmall),
        ),
        if (controller.permission == NotificationPermissionEnum.unknown)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: ElevatedButton(
              onPressed: controller.requestPermission,
              child: const Text('Ativar lembretes'),
            ),
          ),
        if (controller.permission == NotificationPermissionEnum.denied)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: ElevatedButton(
              onPressed: _openNotificationSettings,
              child: const Text('Abrir configurações do celular'),
            ),
          ),
        const Divider(height: 1),
        SettingsNavTileWidget(
          icon: Icons.inbox_outlined,
          title: 'Central de notificações',
          subtitle: unread == 0
              ? 'Nenhum aviso novo'
              : (unread == 1 ? '1 aviso novo' : '$unread avisos novos'),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const NotificationsScreen()),
          ),
        ),
      ],
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.user});

  final UserModel? user;

  /// "12/03/1950 (76 anos)".
  String? _birthText() {
    final birthDate = user?.birthDate;
    if (birthDate == null) return null;

    final now = DateTime.now();
    var age = now.year - birthDate.year;
    final hadBirthday =
        now.month > birthDate.month ||
        (now.month == birthDate.month && now.day >= birthDate.day);
    if (!hadBirthday) age--;

    return '${AppDateFormat.shortDate(birthDate)} ($age anos)';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final birthText = _birthText();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(
              Icons.account_circle_outlined,
              size: 56,
              color: AppColors.primary,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user?.name ?? '', style: textTheme.titleSmall),
                  Text(user?.email ?? '', style: textTheme.bodySmall),
                  if (birthText != null)
                    Text('Nascimento: $birthText', style: textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FontScaleOption extends StatelessWidget {
  const _FontScaleOption({
    required this.scale,
    required this.isSelected,
    required this.onTap,
  });

  final FontScaleEnum scale;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: isSelected,
      child: ListTile(
        minTileHeight: 56,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: Icon(
          isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          size: 28,
          color: AppColors.primary,
        ),
        title: Text(scale.label, style: textTheme.bodyLarge),
        onTap: onTap,
      ),
    );
  }
}
