import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'resume_upload_screen.dart';
import 'candidate_analysis_screen.dart';
import 'comparison_screen.dart';

class JobDetailScreen extends StatefulWidget {
  final Job job;
  const JobDetailScreen({super.key, required this.job});

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  List<Candidate> _candidates = [];
  bool _loading = true;
  bool _runningATS = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  Future<void> _loadCandidates() async {
    setState(() => _loading = true);
    try {
      final cs = await ApiService.getCandidates(widget.job.id);
      setState(() { _candidates = cs; _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _uploadResume() async {
    await Navigator.push(context,
      MaterialPageRoute(builder: (_) => ResumeUploadScreen(job: widget.job)));
    _loadCandidates();
  }

  Future<void> _runATSAll() async {
    setState(() => _runningATS = true);
    try {
      await ApiService.runATSAll(widget.job.id);
      await _loadCandidates();
    } finally {
      setState(() => _runningATS = false);
    }
  }

  void _openCandidate(Candidate c) {
    Navigator.push(context,
      MaterialPageRoute(builder: (_) => CandidateAnalysisScreen(
        candidate: c, job: widget.job)))
        .then((_) => _loadCandidates());
  }

  Future<void> _deleteCandidate(Candidate candidate) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Candidate'),
        content: Text('Remove ${candidate.name} from this job? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.accent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiService.deleteCandidate(candidate.id);
      _selectedIds.remove(candidate.id);
      _loadCandidates();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete candidate')));
      }
    }
  }

  void _compareSelected() {
    final candidates = _candidates
        .where((c) => _selectedIds.contains(c.id)).toList();
    Navigator.push(context,
      MaterialPageRoute(builder: (_) => ComparisonScreen(
        job: widget.job, candidates: candidates)));
  }

  @override
  Widget build(BuildContext context) {
    final passed = _candidates.where((c) =>
      c.atsStatus == ATSStatus.passed || c.atsStatus == ATSStatus.complete).length;
    final filtered = _candidates.where((c) => c.atsStatus == ATSStatus.filtered).length;
    final pending = _candidates.where((c) => c.atsStatus == ATSStatus.pending).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.job.title),
        actions: [
          if (_selectedIds.length >= 2)
            TextButton.icon(
              onPressed: _compareSelected,
              icon: const Icon(Icons.compare_arrows, size: 18),
              label: Text('Compare (${_selectedIds.length})'),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _uploadResume,
        icon: const Icon(Icons.upload_file),
        label: const Text('Upload Resume'),
        backgroundColor: AppTheme.primary,
      ),
      body: RefreshIndicator(
        onRefresh: _loadCandidates,
        color: AppTheme.primary,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Job Info Card
                GradientHeader(
                  title: widget.job.title,
                  subtitle: '${widget.job.department} · ${widget.job.experienceLevel} · ${widget.job.minExperienceYears}+ years',
                  trailing: Column(children: [
                    Text('${_candidates.length}', style: Theme.of(context).textTheme.displayMedium
                      ?.copyWith(color: AppTheme.primary, fontWeight: FontWeight.w800)),
                    const Text('total', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
                  ]),
                ),
                const SizedBox(height: 20),

                // ATS Stats
                Row(children: [
                  _atsStat('Passed', passed, AppTheme.success),
                  const SizedBox(width: 10),
                  _atsStat('Filtered', filtered, AppTheme.accent),
                  const SizedBox(width: 10),
                  _atsStat('Pending', pending, AppTheme.muted),
                ]),

                const SizedBox(height: 16),

                if (pending > 0)
                  OutlinedButton.icon(
                    onPressed: _runningATS ? null : _runATSAll,
                    icon: _runningATS
                        ? const SizedBox(width: 16, height: 16,
                            child: CircularProgressIndicator(
                              color: AppTheme.primary, strokeWidth: 2))
                        : const Icon(Icons.filter_alt_outlined, size: 18),
                    label: Text(_runningATS
                        ? 'Running ATS...'
                        : 'Run ATS on $pending pending'),
                  ),

                const SizedBox(height: 24),
                SectionHeader(
                  title: 'Candidates',
                  action: _selectedIds.isNotEmpty
                      ? TextButton(
                          onPressed: () => setState(() => _selectedIds.clear()),
                          child: Text('Clear (${_selectedIds.length})',
                            style: const TextStyle(color: AppTheme.muted)))
                      : null,
                ),
                const SizedBox(height: 4),
                const Text('Select 2+ candidates to compare',
                  style: TextStyle(fontSize: 11, color: AppTheme.muted)),
                const SizedBox(height: 16),
              ]),
            ),
          ),

          if (_loading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: AppTheme.primary)))
          else if (_candidates.isEmpty)
            SliverFillRemaining(
              child: EmptyState(
                icon: Icons.person_add_outlined,
                title: 'No candidates yet',
                subtitle: 'Upload resumes to start screening',
                action: ElevatedButton.icon(
                  onPressed: _uploadResume,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Upload First Resume'),
                ),
              ))
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) {
                    final c = _candidates[i];
                    final selected = _selectedIds.contains(c.id);
                    return AnimatedCard(
                      delay: i,
                      onTap: () => _openCandidate(c),
                      child: _CandidateRow(
                        candidate: c,
                        selected: selected,
                        onSelect: () => setState(() {
                          if (selected) _selectedIds.remove(c.id);
                          else _selectedIds.add(c.id);
                        }),
                        onAnalyze: () => _openCandidate(c),
                        onDelete: () => _deleteCandidate(c),
                      ),
                    );
                  },
                  childCount: _candidates.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ]),
      ),
    );
  }

  Widget _atsStat(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(children: [
          Text('$count', style: TextStyle(fontSize: 22,
            fontWeight: FontWeight.w700, color: color)),
          Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
        ]),
      ),
    );
  }
}

class _CandidateRow extends StatelessWidget {
  final Candidate candidate;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onAnalyze;
  final VoidCallback onDelete;

  const _CandidateRow({
    required this.candidate, required this.selected,
    required this.onSelect, required this.onAnalyze,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      GestureDetector(
        onTap: onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 24, height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? AppTheme.primary : Colors.transparent,
            border: Border.all(
              color: selected ? AppTheme.primary : AppTheme.muted.withValues(alpha: 0.4),
              width: 2,
            ),
          ),
          child: selected
              ? const Icon(Icons.check, size: 14, color: Colors.white)
              : null,
        ),
      ),
      const SizedBox(width: 12),
      CircleAvatar(
        backgroundColor: AppTheme.primary.withValues(alpha: 0.15),
        child: Text(candidate.name[0].toUpperCase(),
          style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(candidate.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(candidate.email, style: const TextStyle(
          color: AppTheme.muted, fontSize: 11)),
      ])),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        StatusChip(status: candidate.atsStatus.name),
        if (candidate.atsScore != null) ...[
          const SizedBox(height: 4),
          Text('${candidate.atsScore!.toInt()}%',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
              color: scoreColor(candidate.atsScore!))),
        ],
      ]),
      const SizedBox(width: 8),
      IconButton(
        icon: const Icon(Icons.delete_outline, size: 18),
        color: AppTheme.muted,
        splashRadius: 18,
        tooltip: 'Delete candidate',
        onPressed: onDelete,
      ),
    ]);
  }
}
