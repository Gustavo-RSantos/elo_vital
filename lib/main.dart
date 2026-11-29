import 'package:elo_vital/firebase_options.dart';
import 'package:elo_vital/src/controller/appointment_controller.dart';
import 'package:elo_vital/src/controller/auth_controller.dart';
import 'package:elo_vital/src/controller/emergency_contact_controller.dart';
import 'package:elo_vital/src/controller/measurement_controller.dart';
import 'package:elo_vital/src/controller/notification_controller.dart';
import 'package:elo_vital/src/controller/routine_controller.dart';
import 'package:elo_vital/src/controller/settings_controller.dart';
import 'package:elo_vital/src/controller/water_controller.dart';
import 'package:elo_vital/src/database/app_database.dart';
import 'package:elo_vital/src/database/app_settings_local_repository.dart';
import 'package:elo_vital/src/database/appointment_local_repository.dart';
import 'package:elo_vital/src/database/auth_local_repository.dart';
import 'package:elo_vital/src/database/emergency_contact_local_repository.dart';
import 'package:elo_vital/src/database/measurement_local_repository.dart';
import 'package:elo_vital/src/database/notification_local_repository.dart';
import 'package:elo_vital/src/database/routine_local_repository.dart';
import 'package:elo_vital/src/database/water_local_repository.dart';
import 'package:elo_vital/src/screens/login_screen.dart';
import 'package:elo_vital/src/screens/splash_screen.dart';
import 'package:elo_vital/src/services/api_client.dart';
import 'package:elo_vital/src/services/appointment_service.dart';
import 'package:elo_vital/src/services/auth_service.dart';
import 'package:elo_vital/src/services/device_actions_service.dart';
import 'package:elo_vital/src/services/device_service.dart';
import 'package:elo_vital/src/services/emergency_contact_service.dart';
import 'package:elo_vital/src/services/measurement_service.dart';
import 'package:elo_vital/src/services/medication_service.dart';
import 'package:elo_vital/src/services/notification_service.dart';
import 'package:elo_vital/src/services/push_background_handler.dart';
import 'package:elo_vital/src/services/routine_service.dart';
import 'package:elo_vital/src/services/session_storage.dart';
import 'package:elo_vital/src/services/water_service.dart';
import 'package:elo_vital/src/theme/app_theme.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

/// Permite navegar sem ter um BuildContext na mão (usado quando a sessão da
/// API vence no meio do uso).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Carrega os nomes de dias e meses em português para o DateFormat.
  await initializeDateFormatting('pt_BR');
  await _initializeFirebase();
  runApp(const MyApp());
}

/// Liga o Firebase (notificações). Se o Firebase ainda não foi configurado
/// (flutterfire configure), o app continua funcionando, só sem notificações.
Future<void> _initializeFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (error) {
    debugPrint('Firebase não configurado: $error');
  }
}

/// A sessão da API venceu: limpa os dados em memória e volta para o login.
/// O AuthController já apagou o token e o usuário.
void _returnToLogin() {
  final navigator = navigatorKey.currentState;
  final context = navigatorKey.currentContext;
  if (navigator == null || context == null) return;

  context.read<RoutineController>().clear();
  context.read<MeasurementController>().clear();
  context.read<WaterController>().clear();
  context.read<AppointmentController>().clear();
  context.read<EmergencyContactController>().clear();
  // Sem sessão não dá para avisar o backend: só limpa e para de ouvir o Firebase.
  context.read<NotificationController>().clear();

  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (context) => const LoginScreen()),
    (route) => false,
  );
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Sua sessão terminou. Entre de novo para continuar.'),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>(create: (_) => AppDatabase()),
        Provider<AppSettingsLocalRepository>(
          create: (context) => AppSettingsLocalRepository(
            appDatabase: context.read<AppDatabase>(),
          ),
        ),
        Provider<AuthLocalRepository>(
          create: (context) =>
              AuthLocalRepository(appDatabase: context.read<AppDatabase>()),
        ),
        Provider<RoutineLocalRepository>(
          create: (context) =>
              RoutineLocalRepository(appDatabase: context.read<AppDatabase>()),
        ),
        Provider<MeasurementLocalRepository>(
          create: (context) => MeasurementLocalRepository(
            appDatabase: context.read<AppDatabase>(),
          ),
        ),
        Provider<WaterLocalRepository>(
          create: (context) =>
              WaterLocalRepository(appDatabase: context.read<AppDatabase>()),
        ),
        Provider<AppointmentLocalRepository>(
          create: (context) => AppointmentLocalRepository(
            appDatabase: context.read<AppDatabase>(),
          ),
        ),
        Provider<EmergencyContactLocalRepository>(
          create: (context) => EmergencyContactLocalRepository(
            appDatabase: context.read<AppDatabase>(),
          ),
        ),
        Provider<NotificationLocalRepository>(
          create: (context) => NotificationLocalRepository(
            appDatabase: context.read<AppDatabase>(),
          ),
        ),
        Provider<SessionStorage>(create: (_) => const SessionStorage()),
        Provider<ApiClient>(create: (_) => ApiClient()),
        Provider<AuthService>(
          create: (context) => AuthService(api: context.read<ApiClient>()),
        ),
        Provider<NotificationService>(create: (_) => NotificationService()),
        Provider<RoutineService>(
          create: (context) => RoutineService(api: context.read<ApiClient>()),
        ),
        Provider<DeviceActionsService>(
          create: (_) => const DeviceActionsService(),
        ),
        Provider<EmergencyContactService>(
          create: (context) =>
              EmergencyContactService(api: context.read<ApiClient>()),
        ),
        Provider<DeviceService>(
          create: (context) => DeviceService(api: context.read<ApiClient>()),
        ),
        Provider<MeasurementService>(
          create: (context) =>
              MeasurementService(api: context.read<ApiClient>()),
        ),
        Provider<AppointmentService>(
          create: (context) =>
              AppointmentService(api: context.read<ApiClient>()),
        ),
        Provider<WaterService>(
          create: (context) => WaterService(api: context.read<ApiClient>()),
        ),
        Provider<MedicationService>(
          create: (context) =>
              MedicationService(api: context.read<ApiClient>()),
        ),
        ChangeNotifierProvider<SettingsController>(
          create: (context) => SettingsController(
            settingsRepository: context.read<AppSettingsLocalRepository>(),
          )..load(),
        ),
        ChangeNotifierProvider<EmergencyContactController>(
          create: (context) => EmergencyContactController(
            localRepository: context.read<EmergencyContactLocalRepository>(),
            service: context.read<EmergencyContactService>(),
          ),
        ),
        ChangeNotifierProvider<AuthController>(
          create: (context) => AuthController(
            authLocalRepository: context.read<AuthLocalRepository>(),
            authService: context.read<AuthService>(),
            settingsRepository: context.read<AppSettingsLocalRepository>(),
            sessionStorage: context.read<SessionStorage>(),
          )..onSessionEnded = _returnToLogin,
        ),
        ChangeNotifierProvider<AppointmentController>(
          create: (context) => AppointmentController(
            appointmentLocalRepository: context
                .read<AppointmentLocalRepository>(),
            routineLocalRepository: context.read<RoutineLocalRepository>(),
            appointmentService: context.read<AppointmentService>(),
          ),
        ),
        ChangeNotifierProvider<RoutineController>(
          create: (context) => RoutineController(
            routineLocalRepository: context.read<RoutineLocalRepository>(),
            routineService: context.read<RoutineService>(),
            medicationService: context.read<MedicationService>(),
            appointmentController: context.read<AppointmentController>(),
          ),
        ),
        ChangeNotifierProvider<MeasurementController>(
          create: (context) => MeasurementController(
            measurementLocalRepository: context
                .read<MeasurementLocalRepository>(),
            measurementService: context.read<MeasurementService>(),
          ),
        ),
        ChangeNotifierProvider<NotificationController>(
          create: (context) => NotificationController(
            notificationService: context.read<NotificationService>(),
            notificationLocalRepository: context
                .read<NotificationLocalRepository>(),
            deviceService: context.read<DeviceService>(),
          ),
        ),
        ChangeNotifierProvider<WaterController>(
          create: (context) => WaterController(
            waterLocalRepository: context.read<WaterLocalRepository>(),
            waterService: context.read<WaterService>(),
            settingsRepository: context.read<AppSettingsLocalRepository>(),
          ),
        ),
      ],
      child: Consumer<SettingsController>(
        builder: (context, settings, child) {
          return MaterialApp(
            title: 'Elo Vital',
            navigatorKey: navigatorKey,
            debugShowCheckedModeBanner: false,
            theme: settings.highContrast
                ? AppTheme.highContrast
                : AppTheme.light,
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              final media = MediaQuery.of(context);
              // Soma o tamanho escolhido ao tamanho de fonte do sistema.
              final scale = (media.textScaler.scale(1) * settings.fontScale.factor)
                  .clamp(1.0, 2.0)
                  .toDouble();
              return MediaQuery(
                data: media.copyWith(textScaler: TextScaler.linear(scale)),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
