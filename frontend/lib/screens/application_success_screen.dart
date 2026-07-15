import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'candidate_home_screen.dart';

class ApplicationSuccessScreen extends StatelessWidget {
  final ApplicationResult result;
  final Job job;

  const ApplicationSuccessScreen({
    super.key, required this.result, required this.job,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(children: [
              // Success icon
              Container(
                width: 100, height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AppTheme.secondary, Color(0xFF00B89C)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(color: AppTheme.secondary.withOpacity(0.3),
                      blurRadius: 30, offset: const Offset(0, 10)),
                  ],
                ),
                child: const Icon(Icons.check_rounded, size: 52, color: Colors.black),
              ).animate()
                .scale(begin: const Offset(0, 0), end: const Offset(1, 1),
                  duration: 500.ms, curve: Curves.elasticOut)
                .fadeIn(duration: 300.ms),

              const SizedBox(height: 32),

              Text('Application Submitted!',
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1, end: 0),

              const SizedBox(height: 12),

              Text(
                'Thank you, ${result.candidateName}. Your application for '
                '${result.jobTitle} has been received.',
                style: const TextStyle(color: AppTheme.muted, fontSize: 15, height: 1.6),
                textAlign: TextAlign.center,
              ).animate().fadeIn(delay: 400.ms),

              const SizedBox(height: 32),

              // Application ID card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2A2A3E)),
                ),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.confirmation_number_outlined,
                      color: AppTheme.primary, size: 20)),
                  const SizedBox(width: 14),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Application Number',
                      style: TextStyle(color: AppTheme.muted, fontSize: 11,
                        fontWeight: FontWeight.w500)),
                    const SizedBox(height: 3),
                    Text(result.applicationNumber,
                      style: const TextStyle(color: AppTheme.onSurface,
                        fontWeight: FontWeight.w700, fontSize: 13,
                        fontFamily: 'monospace')),
                  ]),
                ]),
              ).animate().fadeIn(delay: 500.ms),

              const SizedBox(height: 24),

              // Next steps
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2A2A3E)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('What happens next?',
                    style: TextStyle(fontWeight: FontWeight.w700,
                      fontSize: 14, color: AppTheme.onSurface)),
                  const SizedBox(height: 16),
                  _nextStep('1', 'AI Review',
                    'Our AI will match your profile against the role requirements.',
                    AppTheme.primary),
                  const SizedBox(height: 12),
                  _nextStep('2', 'HR Review',
                    'The HR team will review your application and quiz responses.',
                    AppTheme.secondary),
                  const SizedBox(height: 12),
                  _nextStep('3', 'We\'ll be in touch',
                    'Expect to hear from us within 5–7 business days at '
                    '${result.candidateName.split(' ').first}\'s email.',
                    AppTheme.warning),
                ]),
              ).animate().fadeIn(delay: 600.ms),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CandidateHomeScreen()),
                    (_) => false,
                  ),
                  icon: const Icon(Icons.home_rounded, size: 18),
                  label: const Text('Back to Home',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ).animate().fadeIn(delay: 700.ms),

              const SizedBox(height: 16),

              TextButton(
                onPressed: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const CandidateHomeScreen()),
                  (_) => false,
                ),
                child: const Text('Browse other open roles',
                  style: TextStyle(color: AppTheme.muted, fontSize: 13)),
              ).animate().fadeIn(delay: 800.ms),

              const SizedBox(height: 24),

              // Privacy footer
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.lock_outline, size: 13, color: AppTheme.muted),
                SizedBox(width: 6),
                Text('Your data is handled with care and kept secure.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 11)),
              ]).animate().fadeIn(delay: 900.ms),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _nextStep(String num, String title, String body, Color color) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 26, height: 26,
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(6)),
        alignment: Alignment.center,
        child: Text(num, style: TextStyle(color: color,
          fontWeight: FontWeight.w700, fontSize: 12)),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600,
          fontSize: 13, color: AppTheme.onSurface)),
        const SizedBox(height: 3),
        Text(body, style: const TextStyle(color: AppTheme.muted,
          fontSize: 12, height: 1.4)),
      ])),
    ]);
  }
}
