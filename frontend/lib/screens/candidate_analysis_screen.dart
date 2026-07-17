import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/common_widgets.dart';
import 'interview_questions_screen.dart';

class CandidateAnalysisScreen extends StatefulWidget {
  final Candidate candidate;
  final Job job;

  const CandidateAnalysisScreen({super.key, required this.candidate, required this.job});

  @override
  State<CandidateAnalysisScreen> createState() => _CandidateAnalysisScreenState();
}

class _CandidateAnalysisScreenState extends State<CandidateAnalysisScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  ATSResult? _ats;
  CandidateAnalysis? _deep;
  bool _loadingATS = false;
  bool _loadingDeep = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _loadExistingData();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadExistingData() async {
    try {
      final all = await ApiService.getAllAnalyses(widget.candidate.id);
      if (all['ats'] != null) setState(() => _ats = ATSResult.fromJson(all['ats']));
      if (all['deep'] != null) setState(() => _deep = CandidateAnalysis.fromJson(all['deep']));
    } catch (_) {}
  }

  Future<void> _runATS() async {
    setState(() { _loadingATS = true; _error = null; });
    try {
      final result = await ApiService.runATS(widget.candidate.id);
      setState(() { _ats = result; _loadingATS = false; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _loadingATS = false; });
    }
  }

  Future<void> _runFullPipeline() async {
    setState(() { _loadingDeep = true; _error = null; });
    try {
      final results = await ApiService.runFullPipeline(widget.candidate.id);
      if (results['ats'] != null) setState(() => _ats = ATSResult.fromJson(results['ats']));
      if (results['deep'] != null) setState(() => _deep = CandidateAnalysis.fromJson(results['deep']));
      setState(() => _loadingDeep = false);
      if (mounted && _deep != null) _tabs.animateTo(1);
    } on ApiException catch (e) {
      setState(() { _error = e.message; _loadingDeep = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.candidate.name),
          Text(widget.candidate.jobTitle,
            style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        ]),
        actions: [
          if (_deep != null)
            IconButton(
              icon: const Icon(Icons.quiz_outlined),
              tooltip: 'Interview Questions',
              onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => InterviewQuestionsScreen(
                  candidate: widget.candidate, job: widget.job))),
            ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'ATS Filter'),
            Tab(text: 'Deep Analysis'),
            Tab(text: 'Future Fit'),
          ],
          indicatorColor: AppTheme.primary,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.muted,
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _ATSTab(result: _ats, loading: _loadingATS, onRun: _runATS,
            candidateStatus: widget.candidate.atsStatus),
          _DeepAnalysisTab(analysis: _deep, loading: _loadingDeep,
            onRun: _runFullPipeline, atsResult: _ats),
          _FutureFitTab(analysis: _deep),
        ],
      ),
      bottomNavigationBar: _error != null
          ? Container(
              padding: const EdgeInsets.all(12),
              color: AppTheme.accent.withOpacity(0.15),
              child: Text(_error!, textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.accent)))
          : null,
    );
  }
}

// ─── ATS Tab ──────────────────────────────────────────────────────────────────

class _ATSTab extends StatelessWidget {
  final ATSResult? result;
  final bool loading;
  final VoidCallback onRun;
  final ATSStatus candidateStatus;

  const _ATSTab({this.result, required this.loading,
    required this.onRun, required this.candidateStatus});

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: AppTheme.primary),
        SizedBox(height: 16),
        Text('Running ATS analysis...', style: TextStyle(color: AppTheme.muted)),
      ]));
    }

    if (result == null) {
      return EmptyState(
        icon: Icons.filter_alt_outlined,
        title: 'ATS Not Run Yet',
        subtitle: 'First-pass screening checks skill match, experience, and keywords',
        action: ElevatedButton.icon(
          onPressed: onRun,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Run ATS Screen'),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Score + Status
        Row(children: [
          ScoreRing(score: result!.score, size: context.isDesktop ? 140 : 100, label: 'ATS Score'),
          const SizedBox(width: 24),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            StatusChip(status: result!.passed ? 'passed' : 'filtered'),
            const SizedBox(height: 8),
            Text(result!.summary, style: const TextStyle(fontSize: 13)),
          ])),
        ]).animate().fadeIn(),
        const SizedBox(height: 24),

        // Matched / Missing Skills
        SectionHeader(title: 'Matched Skills (${result!.matchedSkills.length})'),
        const SizedBox(height: 10),
        Wrap(children: result!.matchedSkills.map((s) =>
          TagChip(label: s, color: AppTheme.success, icon: Icons.check)).toList()),

        const SizedBox(height: 20),
        SectionHeader(title: 'Missing Skills (${result!.missingSkills.length})'),
        const SizedBox(height: 10),
        Wrap(children: result!.missingSkills.map((s) =>
          TagChip(label: s, color: AppTheme.accent, icon: Icons.close)).toList()),

        const SizedBox(height: 20),
        Row(children: [
          Icon(result!.experienceMatch ? Icons.check_circle : Icons.cancel,
            color: result!.experienceMatch ? AppTheme.success : AppTheme.accent, size: 20),
          const SizedBox(width: 8),
          Text('Experience: ${result!.experienceYearsDetected ?? '?'} years detected',
            style: const TextStyle(fontSize: 13)),
        ]),

        const SizedBox(height: 24),
        const SectionHeader(title: 'AI Reasoning'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(result!.reasoning,
            style: const TextStyle(fontSize: 13, height: 1.6, color: AppTheme.muted)),
        ),
      ]),
    );
  }
}

// ─── Deep Analysis Tab ────────────────────────────────────────────────────────

class _DeepAnalysisTab extends StatelessWidget {
  final CandidateAnalysis? analysis;
  final bool loading;
  final VoidCallback onRun;
  final ATSResult? atsResult;

  const _DeepAnalysisTab({this.analysis, required this.loading,
    required this.onRun, this.atsResult});

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: AppTheme.primary),
        SizedBox(height: 16),
        Text('Running deep analysis with Claude AI + RAG...',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.muted)),
      ]));
    }

    if (analysis == null) {
      final canRun = atsResult?.passed ?? false;
      return EmptyState(
        icon: Icons.psychology_outlined,
        title: 'Deep Analysis Pending',
        subtitle: canRun
            ? 'Run the full pipeline: ATS → RAG Analysis → Interview Questions'
            : 'Candidate must pass ATS first',
        action: canRun ? ElevatedButton.icon(
          onPressed: onRun,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Run Full Analysis Pipeline'),
        ) : null,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Overall Score
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          ScoreRing(score: analysis!.overallScore, size: context.isDesktop ? 160 : 120, label: 'Overall'),
        ]).animate().fadeIn(),
        const SizedBox(height: 24),

        // Score Breakdown
        const SectionHeader(title: 'Score Breakdown'),
        const SizedBox(height: 16),
        ScoreBar(label: 'Skill Match', score: analysis!.skillMatchScore),
        const SizedBox(height: 10),
        ScoreBar(label: 'Experience Depth', score: analysis!.experienceDepthScore),
        const SizedBox(height: 10),
        ScoreBar(label: 'Growth Potential', score: analysis!.growthPotentialScore),
        const SizedBox(height: 10),
        ScoreBar(label: 'Culture Fit', score: analysis!.cultureFitScore),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Executive Summary'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.primary.withOpacity(0.08),
                AppTheme.secondary.withOpacity(0.04)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
          ),
          child: Text(analysis!.executiveSummary,
            style: const TextStyle(fontSize: 13, height: 1.7)),
        ),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Unique Value Proposition'),
        const SizedBox(height: 10),
        Text(analysis!.uniqueValue,
          style: const TextStyle(color: AppTheme.secondary, fontSize: 13, height: 1.6)),

        const SizedBox(height: 24),
        if (context.isMobile) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _strengthsBlock(),
          const SizedBox(height: 24),
          _gapsBlock(),
        ])
        else Row(children: [
          Expanded(child: _strengthsBlock()),
          const SizedBox(width: 16),
          Expanded(child: _gapsBlock()),
        ]),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Career Patterns'),
        const SizedBox(height: 12),
        ...analysis!.careerPatterns.asMap().entries.map((e) {
          final p = e.value;
          final color = [AppTheme.primary, AppTheme.secondary, AppTheme.warning][e.key % 3];
          return AnimatedCard(
            delay: e.key,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(p.patternType.toUpperCase(),
                    style: TextStyle(fontSize: 10, color: color,
                      fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 8),
              Text(p.description, style: const TextStyle(fontSize: 13, height: 1.5)),
              const SizedBox(height: 8),
              ...p.evidence.map((ev) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  Icon(Icons.arrow_right, size: 16, color: color),
                  Expanded(child: Text(ev, style: const TextStyle(
                    fontSize: 11, color: AppTheme.muted))),
                ]),
              )),
            ]),
          );
        }),

        const SizedBox(height: 40),
      ]),
    );
  }

  Widget _strengthsBlock() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const SectionHeader(title: 'Strengths'),
    const SizedBox(height: 10),
    ...analysis!.strengths.map((s) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.star_outline, size: 14, color: AppTheme.success),
        const SizedBox(width: 8),
        Expanded(child: Text(s, style: const TextStyle(fontSize: 12, height: 1.5))),
      ]),
    )),
  ]);

  Widget _gapsBlock() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const SectionHeader(title: 'Gaps'),
    const SizedBox(height: 10),
    ...analysis!.gaps.map((g) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.info_outline, size: 14, color: AppTheme.warning),
        const SizedBox(width: 8),
        Expanded(child: Text(g, style: const TextStyle(fontSize: 12, height: 1.5))),
      ]),
    )),
  ]);
}

// ─── Future Fit Tab ───────────────────────────────────────────────────────────

class _FutureFitTab extends StatelessWidget {
  final CandidateAnalysis? analysis;
  const _FutureFitTab({this.analysis});

  @override
  Widget build(BuildContext context) {
    if (analysis == null) {
      return const EmptyState(
        icon: Icons.rocket_launch_outlined,
        title: 'Future Readiness Pending',
        subtitle: 'Run the deep analysis first to see future role readiness',
      );
    }

    final fr = analysis!.futureReadiness;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          ScoreRing(score: fr.score, size: context.isDesktop ? 160 : 120, label: 'Future Ready'),
        ]).animate().fadeIn(),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Growth Potential'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.secondary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.secondary.withOpacity(0.2)),
          ),
          child: Text(fr.growthPotential,
            style: const TextStyle(fontSize: 13, height: 1.7)),
        ),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Adaptability Signals'),
        const SizedBox(height: 12),
        ...fr.adaptabilitySignals.asMap().entries.map((e) => AnimatedCard(
          delay: e.key,
          child: Row(children: [
            const Icon(Icons.bolt, color: AppTheme.secondary, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(e.value, style: const TextStyle(fontSize: 13))),
          ]),
        )),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Risk Factors to Watch'),
        const SizedBox(height: 12),
        ...fr.riskFactors.asMap().entries.map((e) => AnimatedCard(
          delay: e.key,
          child: Row(children: [
            const Icon(Icons.warning_amber_outlined, color: AppTheme.warning, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(e.value, style: const TextStyle(fontSize: 13))),
          ]),
        )),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Recommendation'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.primary.withOpacity(0.12), AppTheme.secondary.withOpacity(0.06)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
          ),
          child: Text(fr.recommendation,
            style: const TextStyle(fontSize: 14, height: 1.7, fontWeight: FontWeight.w500)),
        ),

        const SizedBox(height: 40),
      ]),
    );
  }
}
