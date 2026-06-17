import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isLogin = true;
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _companyName = TextEditingController();
  final _fullName = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose(); _password.dispose();
    _companyName.dispose(); _fullName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    bool success;

    if (_isLogin) {
      success = await auth.login(_email.text.trim(), _password.text);
    } else {
      success = await auth.register(
        email: _email.text.trim(), password: _password.text,
        companyName: _companyName.text.trim(), fullName: _fullName.text.trim(),
      );
    }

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
              // Logo & Title
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.psychology_rounded,
                  size: 48, color: Colors.white),
              ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),

              const SizedBox(height: 24),

              Text('PickWise',
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  foreground: Paint()..shader = LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                  ).createShader(const Rect.fromLTWH(0, 0, 200, 50)),
                ),
              ).animate().fadeIn(delay: 200.ms),

              const SizedBox(height: 6),
              Text('E2EE HR Intelligence Platform',
                style: const TextStyle(color: AppTheme.muted, fontSize: 14))
                  .animate().fadeIn(delay: 300.ms),

              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.lock, size: 12, color: AppTheme.secondary),
                const SizedBox(width: 4),
                Text('AES-256-GCM Encrypted · Resume data stays on your device',
                  style: const TextStyle(color: AppTheme.secondary, fontSize: 11)),
              ]).animate().fadeIn(delay: 400.ms),

              const SizedBox(height: 40),

              // Toggle
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  _tab('Sign In', _isLogin, () => setState(() => _isLogin = true)),
                  _tab('Create Account', !_isLogin, () => setState(() => _isLogin = false)),
                ]),
              ).animate().fadeIn(delay: 500.ms),

              const SizedBox(height: 32),

              // Form
              Form(
                key: _formKey,
                child: Column(children: [
                  if (!_isLogin) ...[
                    TextFormField(
                      controller: _fullName,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: Icon(Icons.person_outline)),
                      validator: (v) => v!.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _companyName,
                      decoration: const InputDecoration(
                        labelText: 'Company Name',
                        prefixIcon: Icon(Icons.business_outlined)),
                      validator: (v) => v!.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Work Email',
                      prefixIcon: Icon(Icons.email_outlined)),
                    validator: (v) => v!.contains('@') ? null : 'Valid email required',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => v!.length < 8
                        ? 'Minimum 8 characters' : null,
                  ),
                ]),
              ).animate().fadeIn(delay: 600.ms),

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
                      : Text(_isLogin ? 'Sign In' : 'Create Account'),
                ),
              ).animate().fadeIn(delay: 700.ms),

              const SizedBox(height: 32),

              // E2EE Badge
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.secondary.withOpacity(0.3)),
                ),
                child: Row(children: [
                  const Icon(Icons.security, color: AppTheme.secondary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: const [
                      Text('True End-to-End Encryption',
                        style: TextStyle(fontWeight: FontWeight.w600,
                          color: AppTheme.secondary, fontSize: 13)),
                      SizedBox(height: 4),
                      Text('Resumes are encrypted on your device before upload. '
                        'We never see your candidates\' raw documents.',
                        style: TextStyle(fontSize: 11, color: AppTheme.muted)),
                    ],
                  )),
                ]),
              ).animate().fadeIn(delay: 800.ms),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _tab(String label, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label, textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600, fontSize: 13,
              color: active ? Colors.white : AppTheme.muted)),
        ),
      ),
    );
  }
}
