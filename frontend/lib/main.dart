import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/auth_provider.dart';
import 'theme/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(),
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

/// Routes to dashboard if session exists, otherwise login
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
    _checkSession();
  }

  Future<void> _checkSession() async {
    final auth = context.read<AuthProvider>();
    await auth.tryRestoreSession();
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.psychology_rounded, size: 64, color: AppTheme.primary),
            SizedBox(height: 16),
            Text('PickWise', style: TextStyle(
              fontSize: 28, fontWeight: FontWeight.w800, color: AppTheme.onSurface)),
            SizedBox(height: 8),
            CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2),
          ]),
        ),
      );
    }

    final auth = context.watch<AuthProvider>();
    return auth.isLoggedIn ? const DashboardScreen() : const LoginScreen();
  }
}
