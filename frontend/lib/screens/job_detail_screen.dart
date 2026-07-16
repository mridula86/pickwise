import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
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

  Future<void> _viewApplication(Candidate c) async {
    showDialog(
      context: context,
      builder: (_) => ApplicationDetailDialog(candidateId: c.id, name: c.name),
    );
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
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20),
            color: AppTheme.accent,
            tooltip: 'Logout',
            onPressed: () {
              context.read<AuthProvider>().logout();
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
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
                          if (selected) {
                            _selectedIds.remove(c.id);
                          } else {
                            _selectedIds.add(c.id);
                          }
                        }),
                        onAnalyze: () => _openCandidate(c),
                        onDelete: () => _deleteCandidate(c),
                        onViewApplication: () => _viewApplication(c),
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
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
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
  final VoidCallback onViewApplication;

  const _CandidateRow({
    required this.candidate, required this.selected,
    required this.onSelect, required this.onAnalyze,
    required this.onDelete, required this.onViewApplication,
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
              color: selected ? AppTheme.primary : AppTheme.muted.withOpacity(0.4),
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
        backgroundColor: AppTheme.primary.withOpacity(0.15),
        child: Text(candidate.name.isNotEmpty ? candidate.name[0].toUpperCase() : '?',
          style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(candidate.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(candidate.email, style: const TextStyle(
          color: AppTheme.muted, fontSize: 11)),
      ])),
      Flexible(
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          StatusChip(status: candidate.atsStatus.name),
          if (candidate.atsScore != null) ...[
            const SizedBox(height: 4),
            Text('${candidate.atsScore!.toInt()}%',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                color: scoreColor(candidate.atsScore!))),
          ],
        ]),
      ),
      const SizedBox(width: 4),
      if (context.isMobile)
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: AppTheme.muted, size: 20),
          onSelected: (value) {
            if (value == 'view') onViewApplication();
            if (value == 'delete') onDelete();
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'view',
              child: Row(children: [
                Icon(Icons.assignment_outlined, size: 16, color: AppTheme.secondary),
                SizedBox(width: 8),
                Text('View application'),
              ]),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(children: [
                Icon(Icons.delete_outline, size: 16, color: AppTheme.muted),
                SizedBox(width: 8),
                Text('Delete candidate'),
              ]),
            ),
          ],
        )
      else ...[
        IconButton(
          icon: const Icon(Icons.assignment_outlined, size: 18),
          color: AppTheme.secondary,
          splashRadius: 18,
          tooltip: 'View application responses',
          onPressed: onViewApplication,
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline, size: 18),
          color: AppTheme.muted,
          splashRadius: 18,
          tooltip: 'Delete candidate',
          onPressed: onDelete,
        ),
      ],
    ]);
  }
}


// ── Application Detail Dialog (public — also used from dashboard notifications) ─

class ApplicationDetailDialog extends StatefulWidget {
  final String candidateId;
  final String name;

  const ApplicationDetailDialog({
    super.key, required this.candidateId, required this.name,
  });

  @override
  State<ApplicationDetailDialog> createState() => _ApplicationDetailDialogState();
}

class _ApplicationDetailDialogState extends State<ApplicationDetailDialog>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await ApiService.getCandidateApplication(widget.candidateId);
      setState(() { _data = data; _loading = false; });
    } catch (_) {
      setState(() {
        _loading = false;
        _error = 'No application form data found for this candidate.\n'
            '(May have been uploaded directly by HR.)';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 780),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 0),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFF2A2A3E)))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.assignment_outlined,
                    color: AppTheme.secondary, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Full Application',
                    style: TextStyle(fontWeight: FontWeight.w700,
                      fontSize: 15, color: AppTheme.onSurface)),
                  Text(widget.name,
                    style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                ])),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  color: AppTheme.muted,
                  splashRadius: 16,
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
              if (!_loading && _error == null) ...[
                const SizedBox(height: 12),
                TabBar(
                  controller: _tabs,
                  labelStyle: const TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w600),
                  unselectedLabelStyle: const TextStyle(fontSize: 12),
                  indicatorColor: AppTheme.primary,
                  labelColor: AppTheme.primary,
                  unselectedLabelColor: AppTheme.muted,
                  tabs: const [
                    Tab(text: 'Responses'),
                    Tab(text: 'Tech Score'),
                    Tab(text: 'Resume'),
                  ],
                ),
              ],
            ]),
          ),

          // Body
          Flexible(child: _loading
            ? const Center(child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(
                  color: AppTheme.primary, strokeWidth: 2)))
            : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.info_outline,
                      color: AppTheme.muted, size: 36),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
                  ]))
              : TabBarView(
                  controller: _tabs,
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: _ResponsesTab(data: _data!)),
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: _TechScoreTab(data: _data!)),
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: _ResumeTab(data: _data!)),
                  ],
                )),
        ]),
      ),
    );
  }
}


// ── Tab 1 — Responses ─────────────────────────────────────────────────────────

class _ResponsesTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _ResponsesTab({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _section('Work & Pay', [
        _row('Salary Expectation', data['salary_expectation']),
        _row('Work Type', data['work_type_preference']),
        if ((data['work_type_reason'] ?? '').isNotEmpty)
          _row('Reason', data['work_type_reason']),
      ]),
      _section('Work-Life Balance', [
        _row('WLB Importance', data['wlb_importance']),
        _row('Preferred Hours', data['preferred_hours']),
        _row('PTO Expectations', data['pto_expectations']),
      ]),
      _section('Location', [
        _row('Current Location', data['current_location']),
        _row('Willing to Relocate',
          (data['willing_to_relocate'] ?? false) ? 'Yes' : 'No'),
        if ((data['preferred_locations'] as List? ?? []).isNotEmpty)
          _row('Preferred Locations',
            (data['preferred_locations'] as List).join(', ')),
      ]),
      _section('Joining Timeline', [
        _row('Notice Period', data['notice_period']),
        _row('Earliest Start', data['earliest_start_date']),
        _row('Motivation', data['joining_motivation']),
      ]),
    ]);
  }

  Widget _section(String title, List<Widget> rows) {
    final visible = rows.where((w) => w is! SizedBox).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700,
          fontSize: 13, color: AppTheme.primary)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceVariant,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF2A2A3E))),
          child: Column(children: rows.asMap().entries.map((e) =>
            Column(children: [
              e.value,
              if (e.key < rows.length - 1)
                const Divider(height: 1, color: Color(0xFF2A2A3E)),
            ])).toList()),
        ),
      ]),
    );
  }

  Widget _row(String label, dynamic value) {
    final text = value?.toString() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 140,
          child: Text(label, style: const TextStyle(
            color: AppTheme.muted, fontSize: 12))),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(
          color: AppTheme.onSurface, fontSize: 13))),
      ]),
    );
  }
}


// ── Tab 2 — Tech Score ────────────────────────────────────────────────────────

class _TechScoreTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _TechScoreTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final score = data['tech_score'] as int?;
    final total = data['tech_total'] as int?;
    final answers = data['technical_answers'] as List? ?? [];

    if (score == null || total == null || total == 0) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.quiz_outlined, size: 48, color: AppTheme.muted),
            SizedBox(height: 12),
            Text('No tech screening data available for this candidate.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 13)),
          ]),
        ),
      );
    }

    final pct = (score / total * 100).round();
    final color = pct >= 70 ? AppTheme.success
        : pct >= 40 ? AppTheme.warning
        : AppTheme.accent;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Score card
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(children: [
          Container(
            width: 88, height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.12),
              border: Border.all(color: color, width: 3),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('$score',
                style: TextStyle(color: color, fontSize: 28,
                  fontWeight: FontWeight.w800)),
              Text('/ $total',
                style: TextStyle(color: color.withOpacity(0.65), fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 12),
          Text('$pct% Score',
            style: TextStyle(color: color, fontSize: 18,
              fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            pct >= 70
              ? 'Strong technical performance — well prepared for this role.'
              : pct >= 40
              ? 'Moderate score — some gaps in technical knowledge.'
              : 'Below expectations — significant technical gaps.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.5)),
          const SizedBox(height: 16),
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: score / total,
              minHeight: 8,
              backgroundColor: color.withOpacity(0.15),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ]),
      ),

      if (answers.isNotEmpty) ...[
        const SizedBox(height: 24),
        const Text('Technical Experience Answers',
          style: TextStyle(fontWeight: FontWeight.w700,
            fontSize: 13, color: AppTheme.primary)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceVariant,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF2A2A3E))),
          child: Column(
            children: answers.asMap().entries.map((e) {
              final t = e.value as Map<String, dynamic>;
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    SizedBox(width: 120,
                      child: Text(t['skill'] ?? '',
                        style: const TextStyle(color: AppTheme.muted,
                          fontSize: 12))),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      t['experience_description'] ?? '—',
                      style: const TextStyle(color: AppTheme.onSurface,
                        fontSize: 13))),
                  ]),
                ),
                if (e.key < answers.length - 1)
                  const Divider(height: 1, color: Color(0xFF2A2A3E)),
              ]);
            }).toList(),
          ),
        ),
      ],
    ]);
  }
}


// ── Tab 3 — Resume ────────────────────────────────────────────────────────────

class _ResumeTab extends StatelessWidget {
  final Map<String, dynamic> data;
  const _ResumeTab({required this.data});

  @override
  Widget build(BuildContext context) {
    final text = (data['extracted_text'] ?? '').toString().trim();

    if (text.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.description_outlined, size: 48, color: AppTheme.muted),
            SizedBox(height: 12),
            Text('No resume text available for this candidate.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 13)),
          ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppTheme.secondary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.secondary.withOpacity(0.2))),
        child: const Row(children: [
          Icon(Icons.security, color: AppTheme.secondary, size: 14),
          SizedBox(width: 6),
          Expanded(child: Text(
            'Text was extracted on the candidate\'s device — raw PDF is never sent to the server.',
            style: TextStyle(color: AppTheme.secondary, fontSize: 11, height: 1.4))),
        ]),
      ),
      const SizedBox(height: 16),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceVariant,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF2A2A3E))),
        child: SelectableText(
          text,
          style: const TextStyle(
            color: AppTheme.onSurface, fontSize: 13, height: 1.6,
            fontFamily: 'monospace'),
        ),
      ),
    ]);
  }
}

