import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import 'candidate_apply_screen.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

class CandidateHomeScreen extends StatefulWidget {
  const CandidateHomeScreen({super.key});

  @override
  State<CandidateHomeScreen> createState() => _CandidateHomeScreenState();
}

class _CandidateHomeScreenState extends State<CandidateHomeScreen> {
  List<Job> _jobs = [];
  CompanyInfo? _company;
  bool _loading = true;
  String? _error;
  final ScrollController _scroll = ScrollController();
  final GlobalKey _jobsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    CompanyInfo? company;
    try {
      company = await ApiService.getCompanyInfo();
    } catch (_) {
      // Non-critical: the hero banner just falls back to a generic message.
    }
    try {
      final jobs = await ApiService.getPublicJobs();
      setState(() {
        _jobs = jobs;
        _company = company;
        _loading = false;
      });
    } catch (_) {
      setState(() { _loading = false; _error = 'Could not load job listings. Please try again.'; });
    }
  }

  void _scrollToJobs() {
    final ctx = _jobsKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut);
    }
  }

  void _applyToJob(Job job) {
    Navigator.push(context,
      MaterialPageRoute(builder: (_) => CandidateApplyScreen(job: job)));
  }

  void _showAccountDetails(BuildContext context, AuthProvider auth) {
    final user = auth.user!;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: AppTheme.primary.withOpacity(0.15),
              child: Text(
                user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
                style: const TextStyle(color: AppTheme.primary,
                  fontSize: 30, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 16),
            Text(user.fullName,
              style: const TextStyle(fontWeight: FontWeight.w700,
                fontSize: 18, color: AppTheme.onSurface)),
            const SizedBox(height: 4),
            Text(user.email,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.business_outlined,
                  size: 13, color: AppTheme.primary),
                const SizedBox(width: 6),
                Text(user.companyName,
                  style: const TextStyle(color: AppTheme.primary,
                    fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(height: 24),
            const Divider(color: Color(0xFF2A2A3E)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(context,
                    MaterialPageRoute(
                      builder: (_) => const DashboardScreen()));
                },
                icon: const Icon(Icons.dashboard_outlined, size: 16),
                label: const Text('Go to Dashboard'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  auth.logout();
                },
                icon: const Icon(Icons.logout_rounded, size: 16),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.accent,
                  side: BorderSide(color: AppTheme.accent.withOpacity(0.5)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close',
                style: TextStyle(color: AppTheme.muted, fontSize: 13)),
            ),
          ]),
        ),
      ),
    );
  }

  void _showCandidateProfile(BuildContext context, AuthProvider auth) {
    final profile = auth.candidateProfile!;
    final hasApplication = profile.jobTitle.isNotEmpty;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: AppTheme.primary.withOpacity(0.15),
              child: Text(
                profile.name.isNotEmpty ? profile.name[0].toUpperCase() : '?',
                style: const TextStyle(color: AppTheme.primary,
                  fontSize: 30, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 16),
            Text(profile.name,
              style: const TextStyle(fontWeight: FontWeight.w700,
                fontSize: 18, color: AppTheme.onSurface)),
            const SizedBox(height: 4),
            Text(profile.email,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
            const SizedBox(height: 10),
            if (hasApplication) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.work_outline_rounded,
                    size: 13, color: AppTheme.primary),
                  const SizedBox(width: 6),
                  Text(profile.jobTitle,
                    style: const TextStyle(color: AppTheme.primary,
                      fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.secondary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.secondary.withOpacity(0.3)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.timeline_rounded,
                    size: 13, color: AppTheme.secondary),
                  const SizedBox(width: 6),
                  Text(
                    profile.status
                      .split('_').map((w) => w.isEmpty ? w :
                        '${w[0].toUpperCase()}${w.substring(1)}').join(' '),
                    style: const TextStyle(color: AppTheme.secondary,
                      fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            ] else
              const Text('You haven\'t applied to a role yet.',
                style: TextStyle(color: AppTheme.muted, fontSize: 12)),
            const SizedBox(height: 24),
            const Divider(color: Color(0xFF2A2A3E)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  auth.candidateLogout();
                },
                icon: const Icon(Icons.logout_rounded, size: 16),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.accent,
                  side: BorderSide(color: AppTheme.accent.withOpacity(0.5)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close',
                style: TextStyle(color: AppTheme.muted, fontSize: 13)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width > 900;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          // ── Navbar ──────────────────────────────────────────────────────────
          SliverAppBar(
            pinned: true,
            backgroundColor: AppTheme.surface.withOpacity(0.95),
            elevation: 0,
            expandedHeight: 0,
            title: Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.psychology_rounded, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              const Text('PickWise',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18,
                  color: AppTheme.onSurface)),
            ]),
            actions: [
              TextButton(
                onPressed: _scrollToJobs,
                child: const Text('Open Roles',
                  style: TextStyle(color: AppTheme.muted, fontSize: 13)),
              ),
              const SizedBox(width: 4),
              // HR login/account, or candidate profile/logout
              Consumer<AuthProvider>(
                builder: (context, auth, _) {
                  if (auth.isLoggedIn) {
                    final user = auth.user!;
                    return Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        OutlinedButton.icon(
                          onPressed: () => _showAccountDetails(context, auth),
                          icon: CircleAvatar(
                            radius: 10,
                            backgroundColor: AppTheme.primary.withOpacity(0.2),
                            child: Text(
                              user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
                              style: const TextStyle(color: AppTheme.primary,
                                fontSize: 10, fontWeight: FontWeight.w700),
                            ),
                          ),
                          label: Text(user.fullName.isNotEmpty ? user.fullName.split(' ').first : 'Account',
                            style: const TextStyle(fontSize: 13)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.onSurface,
                            side: const BorderSide(color: Color(0xFF3A3A5C)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => auth.logout(),
                          icon: const Icon(Icons.logout_rounded, size: 14),
                          label: const Text('Logout',
                            style: TextStyle(fontSize: 13)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.accent,
                            side: BorderSide(
                              color: AppTheme.accent.withOpacity(0.5)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                      ]),
                    );
                  }
                  if (auth.isCandidateLoggedIn) {
                    final profile = auth.candidateProfile!;
                    return Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        OutlinedButton.icon(
                          onPressed: () => _showCandidateProfile(context, auth),
                          icon: CircleAvatar(
                            radius: 10,
                            backgroundColor: AppTheme.primary.withOpacity(0.2),
                            child: Text(
                              profile.name.isNotEmpty
                                ? profile.name[0].toUpperCase() : '?',
                              style: const TextStyle(color: AppTheme.primary,
                                fontSize: 10, fontWeight: FontWeight.w700),
                            ),
                          ),
                          label: Text(
                            profile.name.isNotEmpty
                              ? profile.name.split(' ').first : 'Profile',
                            style: const TextStyle(fontSize: 13)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.onSurface,
                            side: const BorderSide(color: Color(0xFF3A3A5C)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => auth.candidateLogout(),
                          icon: const Icon(Icons.logout_rounded, size: 14),
                          label: const Text('Logout',
                            style: TextStyle(fontSize: 13)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.accent,
                            side: BorderSide(
                              color: AppTheme.accent.withOpacity(0.5)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                      ]),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const LoginScreen())),
                      icon: const Icon(Icons.lock_outline, size: 14),
                      label: const Text('HR Login',
                        style: TextStyle(fontSize: 13)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primary,
                        side: const BorderSide(color: AppTheme.primary),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),

          // ── Hero ────────────────────────────────────────────────────────────
          SliverToBoxAdapter(child: _HeroSection(
            openRoles: _company?.totalOpenRoles ?? 0,
            onBrowse: _scrollToJobs,
            isWide: isWide,
          )),

          // ── Company values ───────────────────────────────────────────────────
          SliverToBoxAdapter(child: _CompanyValuesSection(isWide: isWide)),

          // ── Open Positions ──────────────────────────────────────────────────
          SliverToBoxAdapter(child: Padding(
            key: _jobsKey,
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? ((width - 960) / 2).clamp(0.0, double.infinity) : 20,
              vertical: 48),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 4, height: 28,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.primary, AppTheme.secondary],
                      begin: Alignment.topCenter, end: Alignment.bottomCenter),
                    borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 12),
                Text('Open Positions',
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 6),
              Text(
                _loading ? 'Loading...' :
                _jobs.isEmpty ? 'No open positions at the moment. Check back soon!' :
                '${_jobs.length} role${_jobs.length != 1 ? "s" : ""} available',
                style: const TextStyle(color: AppTheme.muted, fontSize: 14)),
              const SizedBox(height: 28),
              if (_loading) const Center(
                child: Padding(padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2)))
              else if (_error != null) _ErrorBanner(message: _error!, onRetry: _load)
              else if (_jobs.isEmpty) const _EmptyJobs()
              else Consumer<AuthProvider>(
                builder: (context, auth, _) => _JobsGrid(
                  jobs: _jobs, onApply: _applyToJob, isWide: isWide,
                  alreadyApplied: auth.isCandidateLoggedIn &&
                    (auth.candidateProfile?.jobTitle.isNotEmpty ?? false),
                ),
              ),
            ]),
          )),

          // ── Why join us ─────────────────────────────────────────────────────
          SliverToBoxAdapter(child: _WhyJoinSection(isWide: isWide)),

          // ── Footer ──────────────────────────────────────────────────────────
          const SliverToBoxAdapter(child: _Footer()),
        ],
      ),
    );
  }
}


// ── Hero Section ──────────────────────────────────────────────────────────────

class _HeroSection extends StatelessWidget {
  final int openRoles;
  final VoidCallback onBrowse;
  final bool isWide;

  const _HeroSection({required this.openRoles,
    required this.onBrowse, required this.isWide});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF13131F), Color(0xFF1A1035), Color(0xFF0D2035)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
      ),
      child: Stack(children: [
        // Background blobs
        Positioned(top: -60, right: -60,
          child: Container(width: 300, height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.primary.withOpacity(0.07)))),
        Positioned(bottom: -80, left: -40,
          child: Container(width: 250, height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.secondary.withOpacity(0.06)))),

        // Content
        Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 0 : 24,
              vertical: isWide ? 100 : 64),
            child: Column(children: [
              // Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 6, height: 6,
                    decoration: const BoxDecoration(
                      color: AppTheme.secondary, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(
                    openRoles > 0 ? '$openRoles open role${openRoles != 1 ? "s" : ""} · Apply today'
                      : 'Join our team',
                    style: const TextStyle(color: AppTheme.secondary,
                      fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ).animate().fadeIn(delay: 100.ms),

              const SizedBox(height: 28),

              // Headline
              Text(
                'Build your future\nat PSGRKCW SOFTWARE SOLUTIONS',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: isWide ? 56 : 36,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.onSurface,
                  height: 1.15,
                ),
              ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1, end: 0),

              const SizedBox(height: 20),

              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: const Text(
                  'We\'re looking for talented, driven people who want to grow, '
                  'collaborate, and make an impact. Tell us about yourself and '
                  'let our AI-powered platform match you to the right role.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.muted, fontSize: 16, height: 1.6),
                ),
              ).animate().fadeIn(delay: 300.ms),

              const SizedBox(height: 40),

              Wrap(spacing: 12, runSpacing: 12,
                alignment: WrapAlignment.center, children: [
                ElevatedButton.icon(
                  onPressed: onBrowse,
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text('Browse Open Roles'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ]).animate().fadeIn(delay: 400.ms),

              const SizedBox(height: 56),

              // Stats row
              Wrap(spacing: 40, runSpacing: 20,
                alignment: WrapAlignment.center, children: [
                _stat('AI-Powered', 'Smart matching'),
                _divider(),
                _stat('E2EE', 'Resume privacy'),
                _divider(),
                _stat('Fast Process', '< 1 week response'),
              ]).animate().fadeIn(delay: 500.ms),
            ]),
          ),
        )),
      ]),
    );
  }

  Widget _stat(String title, String sub) => Column(children: [
    Text(title, style: const TextStyle(color: AppTheme.onSurface,
      fontWeight: FontWeight.w700, fontSize: 18)),
    const SizedBox(height: 2),
    Text(sub, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
  ]);

  Widget _divider() => Container(
    width: 1, height: 32,
    color: AppTheme.muted.withOpacity(0.2));
}


// ── Company Values ────────────────────────────────────────────────────────────

class _CompanyValuesSection extends StatelessWidget {
  final bool isWide;
  const _CompanyValuesSection({required this.isWide});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Container(
      color: AppTheme.surface,
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? ((width - 960) / 2).clamp(0.0, double.infinity) : 24,
        vertical: 64),
      child: Column(children: [
        Text('Why you\'ll love it here',
          style: Theme.of(context).textTheme.displayMedium?.copyWith(
            fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ).animate().fadeIn(),
        const SizedBox(height: 8),
        const Text('We\'ve built a culture where great work thrives.',
          style: TextStyle(color: AppTheme.muted, fontSize: 15),
          textAlign: TextAlign.center,
        ).animate().fadeIn(delay: 100.ms),
        const SizedBox(height: 40),
        Wrap(spacing: 20, runSpacing: 20,
          alignment: WrapAlignment.center, children: [
          _valueCard(
            icon: Icons.trending_up_rounded,
            color: AppTheme.primary,
            title: 'Growth & Learning',
            body: 'Structured mentorship, learning budgets, and clear career '
              'progression paths for everyone.',
          ),
          _valueCard(
            icon: Icons.balance_rounded,
            color: AppTheme.secondary,
            title: 'Work-Life Balance',
            body: 'Flexible schedules, remote-friendly policies, and a team that '
              'genuinely respects your time.',
          ),
          _valueCard(
            icon: Icons.diversity_3_rounded,
            color: AppTheme.warning,
            title: 'Inclusive Culture',
            body: 'Diverse perspectives make us stronger. Everyone gets a seat at '
              'the table and a voice that matters.',
          ),
        ]),
      ]),
    ).animate().fadeIn(delay: 100.ms);
  }

  Widget _valueCard({
    required IconData icon, required Color color,
    required String title, required String body,
  }) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700,
          fontSize: 15, color: AppTheme.onSurface)),
        const SizedBox(height: 8),
        Text(body, style: const TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.5)),
      ]),
    );
  }
}


// ── Jobs Grid ─────────────────────────────────────────────────────────────────

class _JobsGrid extends StatelessWidget {
  final List<Job> jobs;
  final void Function(Job) onApply;
  final bool isWide;
  final bool alreadyApplied;

  const _JobsGrid({required this.jobs, required this.onApply, required this.isWide,
    this.alreadyApplied = false});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 16, runSpacing: 16,
      children: jobs.asMap().entries.map((e) =>
        _JobCard(job: e.value, onApply: onApply, index: e.key,
          wide: isWide, alreadyApplied: alreadyApplied)).toList());
  }
}

class _JobCard extends StatefulWidget {
  final Job job;
  final void Function(Job) onApply;
  final int index;
  final bool wide;
  final bool alreadyApplied;
  const _JobCard({required this.job, required this.onApply,
    required this.index, required this.wide, this.alreadyApplied = false});

  @override
  State<_JobCard> createState() => _JobCardState();
}

class _JobCardState extends State<_JobCard> {
  bool _hovered = false;

  String _expLabel(String level) {
    switch (level) {
      case 'junior': return 'Junior';
      case 'mid': return 'Mid-level';
      case 'senior': return 'Senior';
      case 'lead': return 'Lead';
      default: return level;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.wide ? 440.0 : double.infinity;
    final job = widget.job;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: width,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered ? AppTheme.primary.withOpacity(0.5)
              : AppTheme.surfaceVariant),
          boxShadow: _hovered ? [
            BoxShadow(color: AppTheme.primary.withOpacity(0.12),
              blurRadius: 20, offset: const Offset(0, 8))
          ] : [],
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Header
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.work_outline_rounded,
                  size: 20, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Text(job.title,
                  style: const TextStyle(fontWeight: FontWeight.w700,
                    fontSize: 16, color: AppTheme.onSurface)),
                const SizedBox(height: 3),
                Text(job.department,
                  style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.secondary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20)),
                child: const Text('Hiring',
                  style: TextStyle(color: AppTheme.secondary,
                    fontSize: 11, fontWeight: FontWeight.w600)),
              ),
            ]),

            const SizedBox(height: 16),
            const Divider(color: Color(0xFF2A2A3E), height: 1),
            const SizedBox(height: 16),

            // Meta chips
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (job.location != null) _chip(Icons.location_on_outlined, job.location!),
              _chip(Icons.bar_chart_rounded, _expLabel(job.experienceLevel)),
              _chip(Icons.access_time_rounded,
                '${job.minExperienceYears}+ yrs'),
              if (job.salaryRange != null) _chip(Icons.attach_money_rounded, job.salaryRange!),
            ]),

            const SizedBox(height: 16),

            // Description preview
            Text(job.description,
              maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.5)),

            const SizedBox(height: 16),

            // Required skills (top 4)
            if (job.requiredSkills.isNotEmpty) ...[
              Wrap(spacing: 6, runSpacing: 6,
                children: job.requiredSkills.take(4).map((s) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF3A3A5C))),
                  child: Text(s.skill,
                    style: const TextStyle(fontSize: 11, color: AppTheme.onSurface)),
                )).toList(),
              ),
              const SizedBox(height: 16),
            ],

            // CTA
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: widget.alreadyApplied ? null : () => widget.onApply(job),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppTheme.surfaceVariant,
                  disabledForegroundColor: AppTheme.muted,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(widget.alreadyApplied ? 'Already Applied' : 'Apply Now',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              ),
            ),
          ]),
        ),
      ).animate().fadeIn(delay: Duration(milliseconds: 100 + widget.index * 80))
        .slideY(begin: 0.08, end: 0),
    );
  }

  Widget _chip(IconData icon, String label) => Row(mainAxisSize: MainAxisSize.min,
    children: [
    Icon(icon, size: 13, color: AppTheme.muted),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
  ]);
}


// ── Why Join Section ─────────────────────────────────────────────────────────

class _WhyJoinSection extends StatelessWidget {
  final bool isWide;
  const _WhyJoinSection({required this.isWide});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.background, AppTheme.primary.withOpacity(0.04)],
          begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? ((width - 960) / 2).clamp(0.0, double.infinity) : 24,
        vertical: 64),
      child: Column(children: [
        Text('Your application journey',
          style: Theme.of(context).textTheme.displayMedium?.copyWith(
            fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ).animate().fadeIn(),
        const SizedBox(height: 8),
        const Text(
          'We\'ve designed a simple, transparent hiring process.',
          style: TextStyle(color: AppTheme.muted, fontSize: 15),
          textAlign: TextAlign.center,
        ).animate().fadeIn(delay: 100.ms),
        const SizedBox(height: 40),
        Wrap(spacing: 20, runSpacing: 20,
          alignment: WrapAlignment.center, children: [
          _step('1', 'Apply Online', 'Fill out our smart application form — '
            'share your experience and expectations.', AppTheme.primary),
          _step('2', 'AI Review', 'Our AI matches your profile to the role '
            'requirements. No bias, just data.', AppTheme.secondary),
          _step('3', 'HR Interview', 'A quick chat with our HR team to get to '
            'know you better.', AppTheme.warning),
          _step('4', 'Offer', 'Receive a competitive offer tailored to your '
            'experience and expectations.', AppTheme.success),
        ]),
      ]),
    ).animate().fadeIn(delay: 100.ms);
  }

  Widget _step(String num, String title, String body, Color color) => Container(
    width: 210,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withOpacity(0.2)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(8)),
        alignment: Alignment.center,
        child: Text(num, style: TextStyle(color: color,
          fontWeight: FontWeight.w800, fontSize: 15)),
      ),
      const SizedBox(height: 12),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700,
        fontSize: 14, color: AppTheme.onSurface)),
      const SizedBox(height: 6),
      Text(body, style: const TextStyle(color: AppTheme.muted,
        fontSize: 12, height: 1.5)),
    ]),
  );
}


// ── Error / Empty helpers ─────────────────────────────────────────────────────

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.accent.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.accent.withOpacity(0.3)),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline, color: AppTheme.accent),
        const SizedBox(width: 12),
        Expanded(child: Text(message,
          style: const TextStyle(color: AppTheme.accent))),
        TextButton(onPressed: onRetry,
          child: const Text('Retry')),
      ]),
    );
  }
}

class _EmptyJobs extends StatelessWidget {
  const _EmptyJobs();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(40),
      child: const Column(children: [
        Icon(Icons.inbox_outlined, size: 48, color: AppTheme.muted),
        SizedBox(height: 12),
        Text('No open positions right now.',
          style: TextStyle(color: AppTheme.muted, fontSize: 15)),
        SizedBox(height: 4),
        Text('Check back soon — we\'re always growing!',
          style: TextStyle(color: AppTheme.muted, fontSize: 13)),
      ]),
    );
  }
}


// ── Footer ────────────────────────────────────────────────────────────────────

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: const Column(children: [
        Divider(color: Color(0xFF2A2A3E)),
        SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('PSGRKCW SOFTWARE SOLUTIONS · Powered by PickWise',
            style: TextStyle(color: AppTheme.muted, fontSize: 12)),
          Row(children: [
            Icon(Icons.lock, size: 12, color: AppTheme.secondary),
            SizedBox(width: 4),
            Text('Your data is protected',
              style: TextStyle(color: AppTheme.secondary, fontSize: 11)),
          ]),
        ]),
      ]),
    );
  }
}
