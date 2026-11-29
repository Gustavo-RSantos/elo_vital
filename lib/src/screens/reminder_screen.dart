import 'package:elo_vital/src/controller/appointment_controller.dart';
import 'package:elo_vital/src/controller/notification_controller.dart';
import 'package:elo_vital/src/models/notification_model.dart';
import 'package:elo_vital/src/screens/appointment_detail_screen.dart';
import 'package:elo_vital/src/theme/app_colors.dart';
import 'package:elo_vital/src/utils/app_date_format.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lembrete em tela cheia: ícone grande, o aviso em letras grandes e botões
/// claros. Abre quando a pessoa toca em uma notificação.
class ReminderScreen extends StatefulWidget {
  const ReminderScreen({super.key, required this.notification});

  final NotificationModel notification;

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotificationController>().markRead(widget.notification);
    });
  }

  bool _hasAppointment(BuildContext context) {
    final appointmentId = widget.notification.referenceId;
    if (!widget.notification.isAppointment || appointmentId == null) {
      return false;
    }
    return context.read<AppointmentController>().byId(appointmentId) != null;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final notification = widget.notification;
    final type = notification.activityType;
    final iconColor = type?.color ?? AppColors.primary;
    final backgroundColor = type?.backgroundColor ?? AppColors.surfaceSoft;
    final hasAppointment = _hasAppointment(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Lembrete')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      Container(
                        width: 160,
                        height: 160,
                        decoration: BoxDecoration(
                          color: backgroundColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          type?.icon ?? Icons.notifications_none,
                          size: 88,
                          color: iconColor,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          notification.title,
                          textAlign: TextAlign.center,
                          style: textTheme.headlineMedium,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        notification.body,
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppDateFormat.dayAndTime(
                          notification.receivedAt,
                          DateTime.now(),
                        ),
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              if (hasAppointment) ...[
                ElevatedButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AppointmentDetailScreen(
                          appointmentId: notification.referenceId!,
                        ),
                      ),
                    );
                  },
                  child: const Text('Ver consulta'),
                ),
              ] else
                ElevatedButton(
                  onPressed: () =>
                      Navigator.popUntil(context, (route) => route.isFirst),
                  child: const Text('Ver minha rotina'),
                ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Entendi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
