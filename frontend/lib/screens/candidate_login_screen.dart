import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import 'candidate_home_screen.dart';
import 'login_screen.dart';

class CandidateLoginScreen extends StatefulWidget {
  const CandidateLoginScreen({super.key});

  @override
  State<CandidateLoginScreen> createState() => _CandidateLoginScreenState();
}

class _CandidateLoginScreenState extends State<CandidateLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final ok = await auth.candidateLogin(_email.text.trim());
    if (ok && mounted) {
      Navigator.pushReplacement(context,
        MaterialPageRoute(builder: (_) => const CandidateHomeScreen()));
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
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                // Logo
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppTheme.primary, AppTheme.secondary],
                    ),
                  ),
                  child: const Icon(
                    Icons.psychology_rounded,
                    color: Colors.white,
                    size: 42,
                  ),
                ).animate().scale(),

                const SizedBox(height: 16),

                const Text('PickWise',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800,
                    color: AppTheme.onSurface)),

                const SizedBox(height: 8),

                Text(
                  'Candidate Portal',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600, color: AppTheme.primary),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Enter the email address you applied with to access\nyour applications and job listings.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.5),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 32),

                Form(
                  key: _formKey,
                  child: Column(children: [
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: Icon(Icons.email_outlined),
                        helperText: 'Use the email you applied with',
                      ),
                      onFieldSubmitted: (_) => auth.loading ? null : _submit(),
                      validator: (v) {
                        if (v == null ||
                            !RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$')
                                .hasMatch(v)) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),

                    if (auth.error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.accent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.accent.withOpacity(0.4)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.error_outline,
                            color: AppTheme.accent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text(auth.error!,
                            style: const TextStyle(
                              color: AppTheme.accent, fontSize: 13))),
                        ]),
                      ),
                    ],

                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: auth.loading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                        child: auth.loading
                          ? const SizedBox(width: 20, height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                          : const Text('Sign In',
                              style: TextStyle(fontSize: 15,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ]),
                ),

                const SizedBox(height: 32),

                const Divider(color: Color(0xFF2A2A3E)),

                const SizedBox(height: 20),

                TextButton.icon(
                  icon: const Icon(Icons.lock_outline, size: 14),
                  label: const Text('HR Login'),
                  onPressed: () => Navigator.pushReplacement(context,
                    MaterialPageRoute(builder: (_) => const LoginScreen())),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.muted,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
