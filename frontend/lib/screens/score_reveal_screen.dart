import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/common_widgets.dart';

class ScoreRevealScreen extends StatefulWidget {
  final Candidate candidate;
  final Job job;

  const ScoreRevealScreen({
    super.key,
    required this.candidate,
    required this.job,
  });

  @override
  State<ScoreRevealScreen> createState() => _ScoreRevealScreenState();
}

class _ScoreRevealScreenState extends State<ScoreRevealScreen>
    with TickerProviderStateMixin {
  CandidateAnalysis? _analysis;
  ATSResult? _ats;
  bool _loading = true;
  String? _error;

  late AnimationController _counterController;
  late AnimationController _barsController;
  late AnimationController _pulseController;
  late Animation<double> _counterAnim;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _counterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _barsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 0.97, end: 1.03).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _loadData();
  }

  @override
  void dispose() {
    _counterController.dispose();
    _barsController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final all = await ApiService.getAllAnalyses(widget.candidate.id);
      if (!mounted) return;
      setState(() {
        if (all['ats'] != null) _ats = ATSResult.fromJson(all['ats']);
        if (all['deep'] != null) _analysis = CandidateAnalysis.fromJson(all['deep']);
        _loading = false;
      });
      if (_analysis != null) _startReveal();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load analysis data';
        _loading = false;
      });
    }
  }

  void _startReveal() async {
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    final score = _analysis!.overallScore;
    _counterAnim = Tween<double>(begin: 0, end: score).animate(
      CurvedAnimation(parent: _counterController, curve: Curves.easeOutExpo),
    );
    _counterController.forward();
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    _barsController.forward();
  }

  String _verdict(double score) {
    if (score >= 80) return 'STRONG HIRE';
    if (score >= 65) return 'HIRE';
    if (score >= 50) return 'CONSIDER';
    return 'PASS';
  }

  Color _verdictColor(double score) {
    if (score >= 80) return AppTheme.success;
    if (score >= 65) return AppTheme.secondary;
    if (score >= 50) return AppTheme.warning;
    return AppTheme.accent;
  }

  IconData _verdictIcon(double score) {
    if (score >= 80) return Icons.verified;
    if (score >= 65) return Icons.thumb_up_outlined;
    if (score >= 50) return Icons.balance_outlined;
    return Icons.thumb_down_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Score Summary'),
          Text(widget.candidate.name,
              style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        ]),
      ),
      body: _loading
          ? _buildLoading()
          : _error != null
              ? _buildError()
              : _analysis == null
                  ? _buildNoData()
                  : _buildReveal(),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: AppTheme.primary),
        SizedBox(height: 16),
        Text('Loading assessment...', style: TextStyle(color: AppTheme.muted)),
      ]),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, color: AppTheme.accent, size: 48),
        const SizedBox(height: 16),
        Text(_error!, style: const TextStyle(color: AppTheme.muted)),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: () => Navigator.pop(context),
            child: const Text('Go Back')),
      ]),
    );
  }

  Widget _buildNoData() {
    return EmptyState(
      icon: Icons.analytics_outlined,
      title: 'No Analysis Yet',
      subtitle: 'Run the deep analysis pipeline first to see the score summary',
      action: ElevatedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Go Back')),
    );
  }

  Widget _buildReveal() {
    final a = _analysis!;
    final score = a.overallScore;
    final verdictColor = _verdictColor(score);
    final verdict = _verdict(score);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ── Score Orb ────────────────────────────────────────────────────────
        Center(
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (_, child) => ScaleTransition(scale: _pulseAnim, child: child),
            child: AnimatedBuilder(
              animation: _counterController,
              builder: (_, __) {
                final displayed = _counterController.isAnimating || _counterController.isCompleted
                    ? (_counterAnim.value)
                    : 0.0;
                return _ScoreOrb(
                  score: displayed,
                  targetScore: score,
                  color: verdictColor,
                );
              },
            ),
          ),
        ).animate().fadeIn(duration: 600.ms).slideY(begin: -0.2),

        const SizedBox(height: 24),

        // ── Verdict Badge ────────────────────────────────────────────────────
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            decoration: BoxDecoration(
              color: verdictColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(50),
              border: Border.all(color: verdictColor.withOpacity(0.5), width: 1.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(_verdictIcon(score), color: verdictColor, size: 20),
              const SizedBox(width: 8),
              Text(verdict, style: TextStyle(
                color: verdictColor,
                fontWeight: FontWeight.w800,
                fontSize: 16,
                letterSpacing: 1.5,
              )),
            ]),
          ),
        ).animate(delay: 400.ms).fadeIn(duration: 500.ms).scale(begin: const Offset(0.8, 0.8)),

        const SizedBox(height: 8),
        Center(
          child: Text(widget.candidate.name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ).animate(delay: 500.ms).fadeIn(),
        Center(
          child: Text(widget.job.title,
            style: const TextStyle(fontSize: 13, color: AppTheme.muted)),
        ).animate(delay: 550.ms).fadeIn(),

        const SizedBox(height: 32),

        // ── Score Breakdown ──────────────────────────────────────────────────
        const SectionHeader(title: 'Score Breakdown')
            .animate(delay: 700.ms).fadeIn().slideX(begin: -0.1),
        const SizedBox(height: 16),
        _AnimatedScoreBar(
          label: 'Skill Match',
          score: a.skillMatchScore,
          controller: _barsController,
          delay: 0.0,
          color: AppTheme.primary,
        ),
        const SizedBox(height: 12),
        _AnimatedScoreBar(
          label: 'Experience Depth',
          score: a.experienceDepthScore,
          controller: _barsController,
          delay: 0.15,
          color: AppTheme.secondary,
        ),
        const SizedBox(height: 12),
        _AnimatedScoreBar(
          label: 'Growth Potential',
          score: a.growthPotentialScore,
          controller: _barsController,
          delay: 0.30,
          color: AppTheme.warning,
        ),
        const SizedBox(height: 12),
        _AnimatedScoreBar(
          label: 'Culture Fit',
          score: a.cultureFitScore,
          controller: _barsController,
          delay: 0.45,
          color: AppTheme.success,
        ),
        if (_ats != null) ...[
          const SizedBox(height: 12),
          _AnimatedScoreBar(
            label: 'ATS Screen',
            score: _ats!.score,
            controller: _barsController,
            delay: 0.60,
            color: AppTheme.accent,
          ),
        ],

        const SizedBox(height: 32),

        // ── Strengths ────────────────────────────────────────────────────────
        if (a.strengths.isNotEmpty) ...[
          const SectionHeader(title: 'Key Strengths')
              .animate(delay: 900.ms).fadeIn().slideX(begin: -0.1),
          const SizedBox(height: 12),
          ...a.strengths.take(3).toList().asMap().entries.map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.success.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.success.withOpacity(0.2)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.star, size: 14, color: AppTheme.success),
                const SizedBox(width: 8),
                Expanded(child: Text(e.value,
                    style: const TextStyle(fontSize: 13, height: 1.4))),
              ]),
            ).animate(delay: Duration(milliseconds: 950 + e.key * 80))
                .fadeIn(duration: 400.ms)
                .slideX(begin: 0.1),
          )),
          const SizedBox(height: 24),
        ],

        // ── Gaps ─────────────────────────────────────────────────────────────
        if (a.gaps.isNotEmpty) ...[
          const SectionHeader(title: 'Areas to Probe')
              .animate(delay: 1100.ms).fadeIn().slideX(begin: -0.1),
          const SizedBox(height: 12),
          ...a.gaps.take(2).toList().asMap().entries.map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.warning.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.warning.withOpacity(0.2)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, size: 14, color: AppTheme.warning),
                const SizedBox(width: 8),
                Expanded(child: Text(e.value,
                    style: const TextStyle(fontSize: 13, height: 1.4))),
              ]),
            ).animate(delay: Duration(milliseconds: 1150 + e.key * 80))
                .fadeIn(duration: 400.ms)
                .slideX(begin: 0.1),
          )),
          const SizedBox(height: 24),
        ],

        // ── Unique Value ─────────────────────────────────────────────────────
        if (a.uniqueValue.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                verdictColor.withOpacity(0.12),
                AppTheme.primary.withOpacity(0.06),
              ]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: verdictColor.withOpacity(0.25)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.auto_awesome, size: 14, color: verdictColor),
                const SizedBox(width: 6),
                Text('Unique Value', style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700,
                  color: verdictColor, letterSpacing: 0.8,
                )),
              ]),
              const SizedBox(height: 10),
              Text(a.uniqueValue,
                  style: const TextStyle(fontSize: 13, height: 1.6,
                      fontStyle: FontStyle.italic)),
            ]),
          ).animate(delay: 1300.ms).fadeIn(duration: 500.ms).slideY(begin: 0.1),
          const SizedBox(height: 32),
        ],

        // ── Done Button ──────────────────────────────────────────────────────
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Done — Back to Dashboard'),
          ),
        ).animate(delay: 1500.ms).fadeIn(duration: 400.ms),

        const SizedBox(height: 24),
      ]),
    );
  }
}

// ── Score Orb ─────────────────────────────────────────────────────────────────

class _ScoreOrb extends StatelessWidget {
  final double score;
  final double targetScore;
  final Color color;

  const _ScoreOrb({
    required this.score,
    required this.targetScore,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final size = context.isDesktop ? 200.0 : 180.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        // Glow
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.25),
                blurRadius: 40,
                spreadRadius: 8,
              ),
            ],
          ),
        ),
        // Track
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ArcPainter(
              progress: score / 100.0,
              color: color,
              trackColor: AppTheme.surface,
            ),
          ),
        ),
        // Inner circle
        Container(
          width: size * 0.72,
          height: size * 0.72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.surface,
            border: Border.all(color: color.withOpacity(0.1), width: 1),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(score.toInt().toString(),
              style: TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w800,
                color: color,
                height: 1,
              )),
            Text('/ 100', style: TextStyle(
              fontSize: 12,
              color: color.withOpacity(0.6),
              fontWeight: FontWeight.w500,
            )),
            const SizedBox(height: 2),
            Text(scoreLabel(targetScore), style: const TextStyle(
              fontSize: 10,
              color: AppTheme.muted,
              letterSpacing: 0.5,
            )),
          ]),
        ),
      ]),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  _ArcPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 16) / 2;
    const strokeWidth = 10.0;
    const startAngle = -pi / 2;
    const fullSweep = 2 * pi;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle, fullSweep, false, trackPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle, fullSweep * progress.clamp(0.0, 1.0), false, arcPaint,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress || old.color != color;
}

// ── Animated Score Bar ────────────────────────────────────────────────────────

class _AnimatedScoreBar extends StatelessWidget {
  final String label;
  final double score;
  final AnimationController controller;
  final double delay;
  final Color color;

  const _AnimatedScoreBar({
    required this.label,
    required this.score,
    required this.controller,
    required this.delay,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final interval = CurvedAnimation(
          parent: controller,
          curve: Interval(delay, (delay + 0.4).clamp(0.0, 1.0),
              curve: Curves.easeOutCubic),
        );
        final width = interval.value * (score / 100.0);

        return Row(children: [
          SizedBox(
            width: 120,
            child: Text(label,
                style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(children: [
                Container(height: 8, color: AppTheme.surface),
                FractionallySizedBox(
                  widthFactor: width,
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Text('${score.toInt()}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              )),
        ]);
      },
    );
  }
}
