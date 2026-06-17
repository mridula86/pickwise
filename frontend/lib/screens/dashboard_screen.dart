import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'job_creation_screen.dart';
import 'job_detail_screen.dart';
import 'login_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Job> _jobs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadJobs();
  }

  Future<void> _loadJobs() async {
    setState(() { _loading = true; _error = null; });
    try {
      final jobs = await ApiService.getJobs();
      setState(() { _jobs = jobs; _loading = false; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _loading = false; });
    }
  }

  void _goToJobDetail(Job job) {
    Navigator.push(context,
      MaterialPageRoute(builder: (_) => JobDetailScreen(job: job)))
        .then((_) => _loadJobs());
  }

  Future<void> _createJob() async {
    final result = await Navigator.push<bool>(context,
      MaterialPageRoute(builder: (_) => const JobCreationScreen()));
    if (result == true) _loadJobs();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('PickWise'),
        actions: [
          PopupMenuButton(
            icon: CircleAvatar(
              backgroundColor: AppTheme.primary.withOpacity(0.2),
              child: Text(user?.fullName[0] ?? 'H',
                style: const TextStyle(color: AppTheme.primary)),
            ),
            itemBuilder: (_) => [
              PopupMenuItem(
                child: Row(children: const [
                  Icon(Icons.business_outlined, size: 16),
                  SizedBox(width: 8), Text('Company Profile'),
                ]),
              ),
              PopupMenuItem(
                onTap: () async {
                  await context.read<AuthProvider>().logout();
                  if (mounted) Navigator.pushReplacement(context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()));
                },
                child: Row(children: const [
                  Icon(Icons.logout, size: 16, color: AppTheme.accent),
                  SizedBox(width: 8),
                  Text('Sign Out', style: TextStyle(color: AppTheme.accent)),
                ]),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadJobs,
        color: AppTheme.primary,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Welcome
                  Text('Welcome, ${user?.fullName.split(' ').first ?? 'HR'}',
                    style: Theme.of(context).textTheme.displayMedium)
                      .animate().fadeIn().slideX(begin: -0.1),
                  const SizedBox(height: 4),
                  Text(user?.companyName ?? '',
                    style: const TextStyle(color: AppTheme.muted))
                      .animate().fadeIn(delay: 100.ms),
                  const SizedBox(height: 24),

                  // Stats row
                  Row(children: [
                    _stat('Active Roles', _jobs.length.toString(),
                      Icons.work_outline, AppTheme.primary),
                    const SizedBox(width: 12),
                    _stat('Total Candidates',
                      _jobs.fold(0, (s, j) => s + j.candidateCount).toString(),
                      Icons.people_outline, AppTheme.secondary),
                    const SizedBox(width: 12),
                    _stat('Encryption', 'AES-256',
                      Icons.lock, AppTheme.success),
                  ]).animate().fadeIn(delay: 200.ms),

                  const SizedBox(height: 32),
                  SectionHeader(
                    title: 'Job Openings',
                    action: ElevatedButton.icon(
                      onPressed: _createJob,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('New Role'),
                    ),
                  ),
                  const SizedBox(height: 16),
                ]),
              ),
            ),

            if (_loading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator(color: AppTheme.primary)))
            else if (_error != null)
              SliverFillRemaining(
                child: Center(child: Column(
                  mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.error_outline, size: 48, color: AppTheme.accent),
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: AppTheme.muted)),
                    const SizedBox(height: 16),
                    ElevatedButton(onPressed: _loadJobs, child: const Text('Retry')),
                  ],
                )))
            else if (_jobs.isEmpty)
              SliverFillRemaining(
                child: EmptyState(
                  icon: Icons.work_off_outlined,
                  title: 'No job openings yet',
                  subtitle: 'Create your first role to start screening candidates',
                  action: ElevatedButton.icon(
                    onPressed: _createJob,
                    icon: const Icon(Icons.add),
                    label: const Text('Create First Role'),
                  ),
                ))
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => AnimatedCard(
                      delay: i,
                      onTap: () => _goToJobDetail(_jobs[i]),
                      child: _JobCard(job: _jobs[i]),
                    ),
                    childCount: _jobs.length,
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 22,
            fontWeight: FontWeight.w700, color: color)),
          Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
        ]),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  final Job job;
  const _JobCard({required this.job});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.work_outline, color: AppTheme.primary, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(job.title, style: Theme.of(context).textTheme.titleMedium),
          Text(job.department, style: const TextStyle(
            color: AppTheme.muted, fontSize: 12)),
        ])),
        const Icon(Icons.chevron_right, color: AppTheme.muted),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        TagChip(
          label: job.experienceLevel,
          icon: Icons.bar_chart,
          color: AppTheme.secondary,
        ),
        TagChip(
          label: '${job.minExperienceYears}+ yrs',
          icon: Icons.schedule,
        ),
        if (job.location != null)
          TagChip(label: job.location!, icon: Icons.location_on_outlined),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        const Icon(Icons.people_outline, size: 14, color: AppTheme.muted),
        const SizedBox(width: 4),
        Text('${job.candidateCount} candidate${job.candidateCount != 1 ? 's' : ''}',
          style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        const Spacer(),
        Text(_timeAgo(job.createdAt),
          style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
      ]),
    ]);
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    return '${diff.inMinutes}m ago';
  }
}
