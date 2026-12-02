import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as timezones;
import 'core/auth/auth_storage.dart';
import 'features/tasks/models/task.dart';
import 'cloud/account.dart';
import 'cloud/design.dart';
import 'cloud/home.dart';

late Box<Task> tasksBox;
final appNavigatorKey = GlobalKey<NavigatorState>();

class AppSession {
  static Future<void> handleUnauthorized() async {
    await AuthStorage.clear();
    appNavigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SessionGate()), (_) => false);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  Hive.registerAdapter(TaskAdapter());
  tasksBox = await Hive.openBox<Task>('tasks');
  timezones.initializeTimeZones();
  await initializeDateFormatting('ru', null);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'Questify',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: cloudTheme(),
      builder: (context, child) => ValueListenableBuilder<bool>(
          valueListenable: reducePetMotion,
          builder: (c, reduced, _) => MediaQuery(
              data: MediaQuery.of(c).copyWith(
                  disableAnimations:
                      MediaQuery.disableAnimationsOf(c) || reduced),
              child: NightSky(child ?? const SizedBox.shrink()))),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const SessionGate());
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<bool> session = AuthStorage.hasToken();
  void reload() => setState(() => session = AuthStorage.hasToken());
  @override
  Widget build(BuildContext c) => FutureBuilder<bool>(
      future: session,
      builder: (_, s) {
        if (s.connectionState != ConnectionState.done)
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        return s.data == true
            ? CloudHome(reload)
            : CloudAccount(onSignedIn: reload);
      });
}

class MainScreen extends StatelessWidget {
  const MainScreen({super.key});
  @override
  Widget build(BuildContext context) => const SessionGate();
}
