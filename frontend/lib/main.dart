import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'services/auth_provider.dart';
import 'theme/app_theme.dart';
import 'screens/candidate_home_screen.dart';
import 'screens/candidate_login_screen.dart';
import 'screens/dashboard_screen.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
      ],
      child: const PickWiseApp(),
    ),
  );
}

class PickWiseApp extends StatelessWidget {
  const PickWiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PickWise',
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      home: const _SplashRouter(),
    );
  }
}

/// Shows a loading splash, then routes:
///   - authenticated HR        → DashboardScreen
///   - logged-in candidate     → CandidateHomeScreen
///   - unauthenticated         → CandidateLoginScreen
class _SplashRouter extends StatefulWidget {
  const _SplashRouter();

  @override
  State<_SplashRouter> createState() => _SplashRouterState();
}

class _SplashRouterState extends State<_SplashRouter> {
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkSession());
  }

  Future<void> _checkSession() async {
    final auth = context.read<AuthProvider>();
    try {
      await auth.tryRestoreSession();
      if (!auth.isLoggedIn) await auth.tryRestoreCandidateSession();
    } catch (_) {}
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _LogoMark(),
            SizedBox(height: 16),
            Text('PickWise', style: TextStyle(
              fontSize: 28, fontWeight: FontWeight.w800,
              color: AppTheme.onSurface)),
            SizedBox(height: 8),
            CircularProgressIndicator(
              color: AppTheme.primary, strokeWidth: 2),
          ]),
        ),
      );
    }

    final auth = context.watch<AuthProvider>();
    if (auth.isLoggedIn) return const DashboardScreen();
    if (auth.isCandidateLoggedIn) return const CandidateHomeScreen();
    return const CandidateLoginScreen();
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primary, AppTheme.secondary],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.psychology_rounded, size: 40, color: Colors.white),
    );
  }
}
