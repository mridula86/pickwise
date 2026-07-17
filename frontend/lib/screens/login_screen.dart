import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';
import 'candidate_login_screen.dart';

// Public email domains that are not valid work emails for HR registration.
const _publicDomains = {
  'gmail.com', 'yahoo.com', 'hotmail.com', 'outlook.com', 'live.com',
  'icloud.com', 'protonmail.com', 'aol.com', 'ymail.com', 'mail.com',
  'zoho.com', 'msn.com', 'me.com', 'googlemail.com', 'yandex.com',
};

bool _isWorkEmail(String email) {
  final parts = email.trim().toLowerCase().split('@');
  if (parts.length != 2 || parts[1].isEmpty) return false;
  return !_publicDomains.contains(parts[1]);
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose(); _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.login(_email.text.trim(), _password.text);

    if (success && mounted) {
      Navigator.pushReplacement(context,
        MaterialPageRoute(builder: (_) => const DashboardScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(children: [

              // Back to candidate portal
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => Navigator.pushReplacement(context,
                    MaterialPageRoute(builder: (_) => const CandidateLoginScreen())),
                  icon: const Icon(Icons.arrow_back_ios_rounded, size: 13),
                  label: const Text('Back to Candidate Portal',
                    style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.muted,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ).animate().fadeIn(delay: 50.ms),

              const SizedBox(height: 20),

              // Logo & Title
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.admin_panel_settings_rounded,
                  size: 40, color: Colors.white),
              ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),

              const SizedBox(height: 20),

              Text('HR Portal',
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  foreground: Paint()..shader = const LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                  ).createShader(const Rect.fromLTWH(0, 0, 200, 50)),
                ),
              ).animate().fadeIn(delay: 200.ms),

              const SizedBox(height: 6),
              const Text('PickWise · HR Intelligence Platform',
                style: TextStyle(color: AppTheme.muted, fontSize: 13))
                  .animate().fadeIn(delay: 280.ms),

              const SizedBox(height: 8),

              // Work email badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.shield_outlined, size: 12, color: AppTheme.warning),
                  SizedBox(width: 6),
                  Text('Work email required',
                    style: TextStyle(color: AppTheme.warning,
                      fontSize: 11, fontWeight: FontWeight.w600)),
                ]),
              ).animate().fadeIn(delay: 350.ms),

              const SizedBox(height: 32),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.25)),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.lock_person_rounded,
                    size: 14, color: AppTheme.primary),
                  SizedBox(width: 8),
                  Text('Single HR account · Sign in to continue',
                    style: TextStyle(color: AppTheme.primary,
                      fontSize: 12, fontWeight: FontWeight.w500)),
                ]),
              ).animate().fadeIn(delay: 400.ms),

              const SizedBox(height: 28),

              // Form
              Form(
                key: _formKey,
                child: Column(children: [
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Work Email',
                      prefixIcon: Icon(Icons.email_outlined),
                      helperText: 'Must be a company email (not Gmail, Yahoo, etc.)'),
                    validator: (v) {
                      if (!v!.contains('@')) return 'Valid email required';
                      if (!_isWorkEmail(v)) {
                        return 'Please use your company work email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure
                          ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => v!.length < 8
                        ? 'Minimum 8 characters' : null,
                  ),
                ]),
              ).animate().fadeIn(delay: 550.ms),

              if (auth.error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.accent.withOpacity(0.4)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.error_outline, color: AppTheme.accent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(auth.error!,
                      style: const TextStyle(color: AppTheme.accent, fontSize: 13))),
                  ]),
                ),
              ],

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: auth.loading ? null : _submit,
                  child: auth.loading
                      ? const SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                      : const Text('Sign In to HR Portal'),
                ),
              ).animate().fadeIn(delay: 650.ms),

              const SizedBox(height: 28),

              // E2EE security badge
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.secondary.withOpacity(0.3)),
                ),
                child: const Row(children: [
                  Icon(Icons.security, color: AppTheme.secondary, size: 26),
                  SizedBox(width: 12),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('End-to-End Encrypted',
                      style: TextStyle(fontWeight: FontWeight.w600,
                        color: AppTheme.secondary, fontSize: 13)),
                    SizedBox(height: 4),
                    Text('Candidate resumes are encrypted on device. '
                      'The server never holds unencrypted documents.',
                      style: TextStyle(fontSize: 11, color: AppTheme.muted)),
                  ])),
                ]),
              ).animate().fadeIn(delay: 750.ms),
            ]),
          ),
        ),
      ),
    );
  }
}
