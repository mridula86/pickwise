import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/common_widgets.dart';

class ComparisonScreen extends StatefulWidget {
  final Job job;
  final List<Candidate> candidates;

  const ComparisonScreen({super.key, required this.job, required this.candidates});

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  ComparisonResult? _result;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _runComparison();
  }

  Future<void> _runComparison() async {
    setState(() { _loading = true; _error = null; });
    try {
      final ids = widget.candidates.map((c) => c.id).toList();
      final result = await ApiService.compareCandidates(widget.job.id, ids);
      setState(() { _result = result; _loading = false; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Candidate Comparison'),
          Text(widget.job.title,
            style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        ]),
      ),
      body: _loading
          ? const Center(child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(color: AppTheme.primary),
                SizedBox(height: 16),
                Text('Claude AI is comparing candidates holistically...',
                  style: TextStyle(color: AppTheme.muted),
                  textAlign: TextAlign.center),
                SizedBox(height: 8),
                Text('Going beyond keywords to understand true potential',
                  style: TextStyle(color: AppTheme.muted, fontSize: 11),
                  textAlign: TextAlign.center),
              ]))
          : _error != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, size: 48, color: AppTheme.accent),
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppTheme.muted),
                  textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: _runComparison, child: const Text('Retry')),
              ]))
            : _result == null ? const SizedBox()
            : _buildResults(),
    );
  }

  Widget _buildResults() {
    final r = _result!;
    final sortedScores = [...r.candidateScores]..sort((a, b) => a.rank.compareTo(b.rank));
    final dimensions = r.comparisonMatrix.keys.toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Winner Banner
        _WinnerBanner(winner: r.winner).animate().fadeIn().scale(begin: const Offset(0.95, 0.95)),
        const SizedBox(height: 24),

        // Recommendation
        const SectionHeader(title: 'AI Recommendation'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(r.recommendation,
            style: const TextStyle(fontSize: 13, height: 1.7)),
        ),
        const SizedBox(height: 8),
        Text(r.reasoning,
          style: const TextStyle(fontSize: 12, color: AppTheme.muted, height: 1.6)),

        const SizedBox(height: 28),
        const SectionHeader(title: 'Rankings'),
        const SizedBox(height: 16),
        ...sortedScores.asMap().entries.map((e) =>
          _RankCard(score: e.value, isWinner: e.value.rank == 1)
            .animate().fadeIn(delay: Duration(milliseconds: e.key * 100))
        ),

        const SizedBox(height: 28),
        const SectionHeader(title: 'Comparison Matrix'),
        const SizedBox(height: 16),

        context.isMobile
            ? _buildMobileCards(dimensions, r, sortedScores)
            : _buildDesktopTable(dimensions, r, sortedScores),

        const SizedBox(height: 40),
      ]),
    );
  }

  Widget _buildDesktopTable(List<String> dimensions, ComparisonResult r,
      List<CandidateScore> sortedScores) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        border: TableBorder.all(
          color: AppTheme.muted.withOpacity(0.2),
          borderRadius: BorderRadius.circular(8),
        ),
        defaultColumnWidth: const FixedColumnWidth(120),
        children: [
          // Header row
          TableRow(
            decoration: const BoxDecoration(
              color: AppTheme.surfaceVariant),
            children: [
              _tableCell('Dimension', header: true),
              ...sortedScores.map((s) => _tableCell(
                s.candidateName.split(' ').first, header: true)),
            ],
          ),
          // Dimension rows
          ...dimensions.map((dim) {
            final dimData = r.comparisonMatrix[dim] as Map<String, dynamic>? ?? {};
            final maxVal = dimData.values
                .whereType<num>().fold(0.0, (m, v) => v.toDouble() > m ? v.toDouble() : m);
            return TableRow(
              children: [
                _tableCell(_formatDim(dim)),
                ...sortedScores.map((s) {
                  final val = dimData[s.candidateId];
                  final score = val is num ? val.toDouble() : 0.0;
                  final isMax = score == maxVal && maxVal > 0;
                  return _tableCell(
                    '${score.toInt()}/10',
                    highlight: isMax,
                  );
                }),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMobileCards(List<String> dimensions, ComparisonResult r,
      List<CandidateScore> sortedScores) {
    return Column(children: dimensions.map((dim) {
      final dimData = r.comparisonMatrix[dim] as Map<String, dynamic>? ?? {};
      final maxVal = dimData.values
          .whereType<num>().fold(0.0, (m, v) => v.toDouble() > m ? v.toDouble() : m);
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_formatDim(dim), style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.muted)),
          const SizedBox(height: 10),
          ...sortedScores.map((s) {
            final val = dimData[s.candidateId];
            final score = val is num ? val.toDouble() : 0.0;
            final isMax = score == maxVal && maxVal > 0;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text(s.candidateName,
                  style: const TextStyle(fontSize: 13))),
                Text('${score.toInt()}/10',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isMax ? FontWeight.w700 : FontWeight.normal,
                    color: isMax ? AppTheme.success : AppTheme.onSurface,
                  )),
              ]),
            );
          }),
        ]),
      );
    }).toList());
  }

  Widget _tableCell(String text, {bool header = false, bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Text(
        text,
        textAlign: header ? TextAlign.center : TextAlign.center,
        style: TextStyle(
          fontSize: header ? 11 : 13,
          fontWeight: header || highlight ? FontWeight.w700 : FontWeight.normal,
          color: highlight ? AppTheme.success : header ? AppTheme.muted : AppTheme.onSurface,
        ),
      ),
    );
  }

  String _formatDim(String dim) {
    return dim.replaceAll('_', ' ').split(' ')
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() + w.substring(1) : w).join(' ');
  }
}

class _WinnerBanner extends StatelessWidget {
  final CandidateScore winner;
  const _WinnerBanner({required this.winner});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFFD700).withOpacity(0.15),
            AppTheme.primary.withOpacity(0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFD700).withOpacity(0.4), width: 2),
      ),
      child: Column(children: [
        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.emoji_events, color: Color(0xFFFFD700), size: 32),
          SizedBox(width: 8),
          Text('Top Candidate', style: TextStyle(
            color: Color(0xFFFFD700), fontWeight: FontWeight.w700, fontSize: 16)),
        ]),
        const SizedBox(height: 16),
        Text(winner.candidateName,
          style: Theme.of(context).textTheme.displayMedium),
        const SizedBox(height: 8),
        ScoreRing(score: winner.overallScore, size: 80, label: 'Score'),
        const SizedBox(height: 16),
        Text(winner.verdict,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: AppTheme.muted, height: 1.6)),
      ]),
    );
  }
}

class _RankCard extends StatelessWidget {
  final CandidateScore score;
  final bool isWinner;

  const _RankCard({required this.score, required this.isWinner});

  @override
  Widget build(BuildContext context) {
    final rankColor = score.rank == 1 ? const Color(0xFFFFD700)
        : score.rank == 2 ? const Color(0xFFC0C0C0)
        : const Color(0xFFCD7F32);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: rankColor.withOpacity(0.2),
                shape: BoxShape.circle,
                border: Border.all(color: rankColor, width: 2),
              ),
              child: Center(child: Text('#${score.rank}',
                style: TextStyle(color: rankColor,
                  fontWeight: FontWeight.w800, fontSize: 12))),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(score.candidateName,
                style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(score.verdict,
                style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
            ])),
            ScoreRing(score: score.overallScore, size: 52),
          ]),
          if (score.strengths.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(children: score.strengths.map((s) =>
              TagChip(label: s, color: AppTheme.success)).toList()),
          ],
          if (score.gaps.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(children: score.gaps.map((g) =>
              TagChip(label: g, color: AppTheme.warning)).toList()),
          ],
        ]),
      ),
    );
  }
}
