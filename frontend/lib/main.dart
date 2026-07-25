import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/features/home/home_screen.dart';
import 'package:game_catch/features/auth/presentation/auth_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await SupabaseConfig.initialize();

  // Инициализируем настройки языка пользователя
  AppLanguage.init();
  
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  // Full-screen for the whole session. `manual` with only the top overlay would
  // be the precise way to drop just the navigation bar, but Android 15+ forces
  // edge-to-edge and silently ignores it — `immersiveSticky` is the only mode
  // that still hides the bars, and it takes the status bar with it. A swipe
  // from an edge reveals them briefly, then they hide again.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  
  runApp(const CatchAllApp());
}

class CatchAllApp extends StatelessWidget {
  const CatchAllApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLanguage.currentLanguage,
      builder: (context, lang, child) {
        return MaterialApp(
          title: 'CatchAll',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          home: const AuthGate(),
        );
      },
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: SupabaseConfig.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = SupabaseConfig.client.auth.currentSession;
        final user = SupabaseConfig.client.auth.currentUser;

        // User is authenticated and has an active session
        if (session != null && user != null && !user.isAnonymous) {
          return const HomeScreen();
        }

        // User is not authenticated -> redirect to AuthScreen
        return const AuthScreen();
      },
    );
  }
}
