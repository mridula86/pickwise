import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'models/models.dart';
import 'services/auth_provider.dart';
import 'theme/app_theme.dart';
import 'screens/application_success_screen.dart';
import 'screens/candidate_analysis_screen.dart';
import 'screens/candidate_apply_screen.dart';
import 'screens/candidate_home_screen.dart';
import 'screens/candidate_login_screen.dart';
import 'screens/comparison_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/interview_questions_screen.dart';
import 'screens/job_creation_screen.dart';
import 'screens/job_detail_screen.dart';
import 'screens/login_screen.dart';
import 'screens/resume_upload_screen.dart';
import 'screens/score_reveal_screen.dart';

// ---------------------------------------------------------------------------
// Route names
// ---------------------------------------------------------------------------
class Routes {
  static const login             = '/login';
  static const candidateLogin    = '/candidate-login';
  static const candidateRegister = '/candidate-register';
  static const dashboard         = '/dashboard';
  static const candidateHome     = '/candidate-home';
  static const jobCreation       = '/job-creation';
  static const jobDetail         = '/job-detail';         // args: Job
  static const candidateApply    = '/candidate-apply';    // args: Job
  static const resumeUpload      = '/resume-upload';      // args: Job
  static const comparison        = '/comparison';         // args: {'job': Job, 'candidates': List<Candidate>}
  static const candidateAnalysis = '/candidate-analysis'; // args: {'candidate': Candidate, 'job': Job}
  static const interviewQuestions= '/interview-questions';// args: {'candidate': Candidate, 'job': Job}
  static const scoreReveal       = '/score-reveal';       // args: {'candidate': Candidate, 'job': Job}
  static const applicationSuccess= '/application-success';// args: {'result': ApplicationResult, 'job': Job}
}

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
      onGenerateRoute: _generateRoute,
    );
  }
}

Route<dynamic> _generateRoute(RouteSettings s) {
  Widget page;
  final args = s.arguments;

  switch (s.name) {
    // ── Public (no auth required) ──────────────────────────────────────────
    case Routes.login:
      page = const LoginScreen();
    case Routes.candidateLogin:
      page = const CandidateLoginScreen();
    case Routes.candidateRegister:
      page = const CandidateLoginScreen(initialSignUp: true);

    // ── HR-protected routes ────────────────────────────────────────────────
    case Routes.dashboard:
      page = const _HrGuard(child: DashboardScreen());
    case Routes.jobCreation:
      page = const _HrGuard(child: JobCreationScreen());
    case Routes.jobDetail:
      page = _HrGuard(child: JobDetailScreen(job: args as Job));
    case Routes.comparison:
      final m = args as Map<String, dynamic>;
      page = _HrGuard(child: ComparisonScreen(
          job: m['job'] as Job, candidates: m['candidates'] as List<Candidate>));
    case Routes.candidateAnalysis:
      final m = args as Map<String, dynamic>;
      page = _HrGuard(child: CandidateAnalysisScreen(
          candidate: m['candidate'] as Candidate, job: m['job'] as Job));
    case Routes.interviewQuestions:
      final m = args as Map<String, dynamic>;
      page = _HrGuard(child: InterviewQuestionsScreen(
          candidate: m['candidate'] as Candidate, job: m['job'] as Job));
    case Routes.scoreReveal:
      final m = args as Map<String, dynamic>;
      page = _HrGuard(child: ScoreRevealScreen(
          candidate: m['candidate'] as Candidate, job: m['job'] as Job));

    // ── Candidate-protected routes ─────────────────────────────────────────
    case Routes.candidateHome:
      page = const _CandidateGuard(child: CandidateHomeScreen());
    case Routes.candidateApply:
      page = _CandidateGuard(child: CandidateApplyScreen(job: args as Job));
    case Routes.resumeUpload:
      page = _CandidateGuard(child: ResumeUploadScreen(job: args as Job));
    case Routes.applicationSuccess:
      final m = args as Map<String, dynamic>;
      page = _CandidateGuard(child: ApplicationSuccessScreen(
          result: m['result'] as ApplicationResult, job: m['job'] as Job));

    default:
      page = const CandidateLoginScreen();
  }

  return MaterialPageRoute(builder: (_) => page, settings: s);
}

// ---------------------------------------------------------------------------
// Auth guards
// ---------------------------------------------------------------------------

class _HrGuard extends StatelessWidget {
  final Widget child;
  const _HrGuard({required this.child});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) =>
          Navigator.of(context).pushNamedAndRemoveUntil(
              Routes.login, (_) => false));
      return const Scaffold(
          body: Center(child: CircularProgressIndicator(color: AppTheme.primary)));
    }
    return child;
  }
}

class _CandidateGuard extends StatelessWidget {
  final Widget child;
  const _CandidateGuard({required this.child});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isCandidateLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) =>
          Navigator.of(context).pushNamedAndRemoveUntil(
              Routes.candidateLogin, (_) => false));
      return const Scaffold(
          body: Center(child: CircularProgressIndicator(color: AppTheme.primary)));
    }
    return child;
  }
}

// ---------------------------------------------------------------------------
// Splash / session router
// ---------------------------------------------------------------------------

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
