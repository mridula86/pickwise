import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'score_reveal_screen.dart';

class InterviewQuestionsScreen extends StatefulWidget {
  final Candidate candidate;
  final Job job;

  const InterviewQuestionsScreen({super.key, required this.candidate, required this.job});

  @override
  State<InterviewQuestionsScreen> createState() => _InterviewQuestionsScreenState();
}

class _InterviewQuestionsScreenState extends State<InterviewQuestionsScreen> {
  InterviewPlan? _plan;
  bool _loading = false;
  bool _generating = false;
  String? _error;
  String _filterCategory = 'all';

  final _categories = ['all', 'technical', 'behavioral', 'situational', 'growth', 'culture'];

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    setState(() => _loading = true);
    try {
      final plan = await ApiService.getInterviewQuestions(widget.candidate.id);
      setState(() { _plan = plan; _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _generate() async {
    setState(() { _generating = true; _error = null; });
    try {
      final plan = await ApiService.generateInterviewQuestions(widget.candidate.id);
      setState(() { _plan = plan; _generating = false; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _generating = false; });
    }
  }

  void _copyAll() {
    if (_plan == null) return;
    final buffer = StringBuffer();
    buffer.writeln('INTERVIEW PLAN: ${widget.candidate.name}');
    buffer.writeln('Role: ${widget.job.title}\n');
    buffer.writeln('STRATEGY: ${_plan!.interviewStrategy}\n');
    buffer.writeln('RED FLAGS TO PROBE:');
    for (final f in _plan!.redFlagsToProbe) {
      buffer.writeln('- $f');
    }
    buffer.writeln('\nQUESTIONS:');
    for (int i = 0; i < _plan!.questions.length; i++) {
      final q = _plan!.questions[i];
      buffer.writeln('\n${i + 1}. [${q.category.toUpperCase()}] ${q.question}');
      buffer.writeln('   Why: ${q.rationale}');
      if (q.followUp != null) buffer.writeln('   Follow-up: ${q.followUp}');
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Interview plan copied to clipboard')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Interview Questions'),
          Text(widget.candidate.name,
            style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        ]),
        actions: [
          if (_plan != null)
            IconButton(
              icon: const Icon(Icons.copy_outlined),
              tooltip: 'Copy all',
              onPressed: _copyAll,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : _plan == null
            ? _buildEmpty()
            : _buildPlan(),
    );
  }

  Widget _buildEmpty() {
    return EmptyState(
      icon: Icons.quiz_outlined,
      title: 'No Questions Yet',
      subtitle: _error ?? 'Generate personalized interview questions based on this candidate\'s profile',
      action: _generating
          ? const Column(mainAxisSize: MainAxisSize.min, children: [
              CircularProgressIndicator(color: AppTheme.primary),
              SizedBox(height: 12),
              Text('Claude is crafting personalized questions...',
                style: TextStyle(color: AppTheme.muted)),
            ])
          : ElevatedButton.icon(
              onPressed: _generate,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Generate Interview Plan'),
            ),
    );
  }

  Widget _buildPlan() {
    final filtered = _filterCategory == 'all'
        ? _plan!.questions
        : _plan!.questions.where((q) => q.category == _filterCategory).toList();

    return Column(children: [
      // Strategy banner
      Container(
        width: double.infinity,
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.primary.withOpacity(0.15), AppTheme.secondary.withOpacity(0.05)]),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.psychology, color: AppTheme.primary, size: 16),
            SizedBox(width: 6),
            Text('Interview Strategy', style: TextStyle(
              fontWeight: FontWeight.w600, color: AppTheme.primary, fontSize: 13)),
          ]),
          const SizedBox(height: 8),
          Text(_plan!.interviewStrategy,
            style: const TextStyle(fontSize: 12, height: 1.6, color: AppTheme.muted)),
        ]),
      ),

      // Red flags
      if (_plan!.redFlagsToProbe.isNotEmpty)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.warning.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.flag_outlined, color: AppTheme.warning, size: 14),
              SizedBox(width: 6),
              Text('Probe These Areas', style: TextStyle(
                color: AppTheme.warning, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 6),
            ..._plan!.redFlagsToProbe.map((f) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                const Text('• ', style: TextStyle(color: AppTheme.warning)),
                Expanded(child: Text(f, style: const TextStyle(
                  fontSize: 11, color: AppTheme.muted))),
              ]),
            )),
          ]),
        ),

      const SizedBox(height: 12),

      // Category filter
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: _categories.map((c) {
          final active = c == _filterCategory;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(c == 'all' ? 'All (${_plan!.questions.length})' : c),
              selected: active,
              onSelected: (_) => setState(() => _filterCategory = c),
            ),
          );
        }).toList()),
      ),
      const SizedBox(height: 8),

      // Questions list
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          itemBuilder: (_, i) => _QuestionCard(
            question: filtered[i],
            index: i + 1,
          ).animate().fadeIn(delay: Duration(milliseconds: i * 60)),
        ),
      ),

      // Action buttons
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => ScoreRevealScreen(
                candidate: widget.candidate, job: widget.job))),
            icon: const Icon(Icons.analytics_outlined, size: 18),
            label: const Text('View Score Summary'),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _generating ? null : _generate,
            icon: _generating
                ? const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh, size: 16),
            label: Text(_generating ? 'Regenerating...' : 'Regenerate Questions'),
          ),
        ),
      ),
    ]);
  }
}

class _QuestionCard extends StatefulWidget {
  final InterviewQuestion question;
  final int index;

  const _QuestionCard({required this.question, required this.index});

  @override
  State<_QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<_QuestionCard> {
  bool _expanded = false;

  Color get _categoryColor {
    switch (widget.question.category) {
      case 'technical': return AppTheme.primary;
      case 'behavioral': return AppTheme.secondary;
      case 'situational': return AppTheme.warning;
      case 'growth': return const Color(0xFF9C27B0);
      case 'culture': return AppTheme.success;
      default: return AppTheme.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 28, height: 28,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Center(child: Text('${widget.index}',
                  style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w700))),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(widget.question.category.toUpperCase(),
                  style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w700)),
              ),
              const Spacer(),
              Icon(_expanded ? Icons.expand_less : Icons.expand_more,
                color: AppTheme.muted, size: 20),
            ]),
            const SizedBox(height: 12),
            Text(widget.question.question,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, height: 1.5)),

            if (_expanded) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 12),

              // Rationale
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, size: 14, color: AppTheme.muted),
                const SizedBox(width: 6),
                Expanded(child: Text('Why ask: ${widget.question.rationale}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.muted, height: 1.5))),
              ]),

              const SizedBox(height: 12),

              // What to listen for
              Text('Listen for:', style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600, color: color)),
              const SizedBox(height: 6),
              ...widget.question.whatToListenFor.map((w) => Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.check, size: 12, color: color),
                  const SizedBox(width: 6),
                  Expanded(child: Text(w, style: const TextStyle(fontSize: 11, height: 1.5))),
                ]),
              )),

              // Follow-up
              if (widget.question.followUp != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('↳ ', style: TextStyle(color: AppTheme.muted)),
                    Expanded(child: Text('Follow-up: ${widget.question.followUp}',
                      style: const TextStyle(fontSize: 11, color: AppTheme.muted,
                        fontStyle: FontStyle.italic))),
                  ]),
                ),
              ],
            ],
          ]),
        ),
      ),
    );
  }
}
