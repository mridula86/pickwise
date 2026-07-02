import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import 'candidate_home_screen.dart';
import 'login_screen.dart';

class CandidateLoginScreen extends StatefulWidget {
  final bool initialSignUp;
  const CandidateLoginScreen({super.key, this.initialSignUp = false});

  @override
  State<CandidateLoginScreen> createState() => _CandidateLoginScreenState();
}

class _CandidateLoginScreenState extends State<CandidateLoginScreen> {
  late bool _isLogin;
  final _formKey    = GlobalKey<FormState>();
  final _name       = TextEditingController();
  final _email      = TextEditingController();
  final _password   = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _isLogin = !widget.initialSignUp;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _switchTab(bool toLogin) {
    if (_isLogin == toLogin) return;
    _formKey.currentState?.reset();
    setState(() => _isLogin = toLogin);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();

    final bool ok;
    if (_isLogin) {
      ok = await auth.candidateLogin(_email.text.trim(), _password.text);
    } else {
      ok = await auth.candidateRegister(
        name: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
      );
    }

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
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(children: [

              // ── Logo ──────────────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(22),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(Icons.psychology_rounded,
                    color: Colors.white, size: 44),
              ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),

              const SizedBox(height: 20),

              ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  colors: [AppTheme.primary, AppTheme.secondary],
                ).createShader(r),
                child: const Text('PickWise',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
              ).animate().fadeIn(delay: 150.ms),

              const SizedBox(height: 4),

              const Text('Candidate Portal',
                  style: TextStyle(color: AppTheme.muted, fontSize: 13))
                  .animate().fadeIn(delay: 220.ms),

              const SizedBox(height: 32),

              // ── Tab toggle ────────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(children: [
                  _Tab(label: 'Sign In',  active: _isLogin,  onTap: () => _switchTab(true)),
                  _Tab(label: 'Sign Up',  active: !_isLogin, onTap: () => _switchTab(false)),
                ]),
              ).animate().fadeIn(delay: 300.ms),

              const SizedBox(height: 28),

              // ── Form ──────────────────────────────────────────────────────
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                child: Form(
                  key: _formKey,
                  child: Column(children: [

                    if (!_isLogin) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                    ],

                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: const Icon(Icons.email_outlined),
                        helperText: _isLogin
                            ? 'Use the email you applied with'
                            : null,
                      ),
                      validator: (v) {
                        if (v == null ||
                            !RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$')
                                .hasMatch(v)) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: _isLogin ? 'Password' : 'Create Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        helperText: _isLogin ? null : 'Minimum 8 characters',
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 8)
                          ? 'Minimum 8 characters'
                          : null,
                    ),
                  ]),
                ),
              ).animate().fadeIn(delay: 380.ms),

              // ── Error ─────────────────────────────────────────────────────
              if (auth.error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppTheme.accent.withOpacity(0.4)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.error_outline,
                        color: AppTheme.accent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(auth.error!,
                        style: const TextStyle(
                            color: AppTheme.accent, fontSize: 13))),
                  ]),
                ).animate().shakeX(hz: 4, amount: 4),
              ],

              const SizedBox(height: 24),

              // ── Primary action ────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: auth.loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: auth.loading
                      ? const SizedBox(
                          width: 22, height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : Text(
                          _isLogin ? 'Sign In' : 'Create Account',
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600)),
                ),
              ).animate().fadeIn(delay: 460.ms),

              const SizedBox(height: 16),

              // ── Switch mode hint ──────────────────────────────────────────
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(
                  _isLogin
                      ? "Don't have an account? "
                      : 'Already have an account? ',
                  style: const TextStyle(
                      color: AppTheme.muted, fontSize: 13),
                ),
                GestureDetector(
                  onTap: () => _switchTab(!_isLogin),
                  child: Text(
                    _isLogin ? 'Sign Up' : 'Sign In',
                    style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ]).animate().fadeIn(delay: 520.ms),

              const SizedBox(height: 32),

              // ── Divider ───────────────────────────────────────────────────
              const Divider(color: Color(0xFF2A2A3E)),

              const SizedBox(height: 20),

              // ── HR login link ─────────────────────────────────────────────
              TextButton.icon(
                icon: const Icon(Icons.lock_outline, size: 14),
                label: const Text('HR Login'),
                onPressed: () => Navigator.pushReplacement(context,
                    MaterialPageRoute(
                        builder: (_) => const LoginScreen())),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.muted,
                  textStyle: const TextStyle(fontSize: 12),
                ),
              ).animate().fadeIn(delay: 600.ms),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _Tab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary])
                : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: active ? Colors.white : AppTheme.muted,
            ),
          ),
        ),
      ),
    );
  }
}
