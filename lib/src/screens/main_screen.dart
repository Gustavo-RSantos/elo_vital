import 'package:elo_vital/src/controller/auth_controller.dart';
import 'package:elo_vital/src/controller/notification_controller.dart';
import 'package:elo_vital/src/models/notification_model.dart';
import 'package:elo_vital/src/screens/appointments_screen.dart';
import 'package:elo_vital/src/screens/home_screen.dart';
import 'package:elo_vital/src/screens/quick_register_screen.dart';
import 'package:elo_vital/src/screens/reminder_screen.dart';
import 'package:elo_vital/src/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Tela principal com a barra inferior: Início, Consultas, Registrar e Ajustes.
/// Também liga as notificações: ao entrar, começa a ouvir o Firebase; quando
/// chega um aviso com o app aberto, mostra um aviso na tela; e quando a pessoa
/// toca em uma notificação, abre o lembrete em tela cheia.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int currentIndex = 0;

  late final NotificationController _notificationController;

  static const List<Widget> _tabs = [
    HomeScreen(),
    AppointmentsScreen(),
    QuickRegisterScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationController = context.read<NotificationController>();
    _notificationController.addListener(_onNotificationChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final userId = context.read<AuthController>().currentUser?.id;
      if (userId != null) _notificationController.initialize(userId);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationController.removeListener(_onNotificationChanged);
    super.dispose();
  }

  /// Ao voltar para o app, tenta de novo cadastrar o aparelho na API se a
  /// última tentativa falhou (por exemplo, por falta de internet).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _notificationController.retryDeviceSync();
    }
  }

  void _onNotificationChanged() {
    if (!mounted) return;

    final opened = _notificationController.consumeOpened();
    if (opened != null) {
      _openReminder(opened);
      return;
    }

    final incoming = _notificationController.consumeIncoming();
    if (incoming != null) _showIncoming(incoming);
  }

  void _openReminder(NotificationModel notification) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReminderScreen(notification: notification),
      ),
    );
  }

  /// Aviso na parte de baixo da tela quando chega uma notificação com o app aberto.
  void _showIncoming(NotificationModel notification) {
    final textTheme = Theme.of(context).textTheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 10),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                notification.title,
                style: textTheme.titleSmall?.copyWith(color: Colors.white),
              ),
              if (notification.body.isNotEmpty)
                Text(
                  notification.body,
                  style: textTheme.bodyMedium?.copyWith(color: Colors.white),
                ),
            ],
          ),
          action: SnackBarAction(
            label: 'Ver',
            textColor: Colors.white,
            onPressed: () => _openReminder(notification),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: currentIndex, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) => setState(() => currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Consultas',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Registrar',
          ),
          // "Configurações" não cabia numa linha só e quebrava a palavra. O
          // rótulo curto "Ajustes" cabe, e o tooltip mantém o nome completo
          // (leitor de tela e toque longo).
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ajustes',
            tooltip: 'Configurações',
          ),
        ],
      ),
    );
  }
}
