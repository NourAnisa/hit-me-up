import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/app_config.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/ws_service.dart';

const kHitMeUpOrange = Color(0xFFFF6B35);
const kHitMeUpNavy = Color(0xFF002B6B);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );
  runApp(const HitMeUpApp());
}

class HitMeUpApp extends StatelessWidget {
  const HitMeUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hit Me Up',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kHitMeUpOrange,
          primary: kHitMeUpOrange,
          secondary: kHitMeUpNavy,
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kHitMeUpOrange,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  @override
  void initState() {
    super.initState();
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.session != null) {
        wsService.connect();
      } else {
        wsService.disconnect();
      }
      if (mounted) setState(() {});
    });
    if (Supabase.instance.client.auth.currentSession != null) {
      wsService.connect();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = Supabase.instance.client.auth.currentSession;
    return session == null ? const AuthScreen() : const HomeShell();
  }
}
