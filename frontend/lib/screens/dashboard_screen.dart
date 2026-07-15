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
// ApplicationDetailDialog is a public widget defined in job_detail_screen.dart

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Job> _jobs = [];
  bool _loading = true;
  String? _error;

  List<NotificationItem> _notifications = [];
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadJobs();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final since = await ApiService.getLastSeenNotifications();
      final items = await ApiService.getNotifications(since: since);
      if (mounted) {
        setState(() {
          _notifications = items;
          _unreadCount = items.length;
        });
      }
    } catch (_) {}
  }

  Future<void> _openNotifications() async {
    await ApiService.markNotificationsSeen();
    setState(() => _unreadCount = 0);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _NotificationsSheet(notifications: _notifications),
    );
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

  Future<void> _toggleVisibility(Job job) async {
    try {
      await ApiService.toggleJobVisibility(job.id, isVisible: !job.isVisible);
      _loadJobs();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.accent));
      }
    }
  }

  Future<void> _deleteJob(Job job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Role'),
        content: Text('Delete "${job.title}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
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
      await ApiService.deleteJob(job.id);
      _loadJobs();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.accent));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('PickWise'),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                tooltip: 'New applications',
                onPressed: _openNotifications,
              ),
              if (_unreadCount > 0)
                Positioned(
                  top: 8, right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: AppTheme.accent, shape: BoxShape.circle),
                    child: Text('$_unreadCount',
                      style: const TextStyle(color: Colors.white,
                        fontSize: 9, fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
          PopupMenuButton(
            icon: CircleAvatar(
              backgroundColor: AppTheme.primary.withOpacity(0.2),
              child: Text(user?.fullName[0] ?? 'H',
                style: const TextStyle(color: AppTheme.primary)),
            ),
            itemBuilder: (_) => [
              const PopupMenuItem(
                child: Row(children: [
                  Icon(Icons.business_outlined, size: 16),
                  SizedBox(width: 8), Text('Company Profile'),
                ]),
              ),
              PopupMenuItem(
                onTap: () async {
                  await context.read<AuthProvider>().logout();
                  if (context.mounted) {
                    Navigator.pushReplacement(context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()));
                  }
                },
                child: const Row(children: [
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
                      child: _JobCard(
                        job: _jobs[i],
                        onToggleVisibility: () => _toggleVisibility(_jobs[i]),
                        onDelete: () => _deleteJob(_jobs[i]),
                      ),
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
  final VoidCallback onToggleVisibility;
  final VoidCallback onDelete;

  const _JobCard({
    required this.job,
    required this.onToggleVisibility,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: (job.isVisible ? AppTheme.primary : AppTheme.muted).withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.work_outline,
            color: job.isVisible ? AppTheme.primary : AppTheme.muted, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(job.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: job.isVisible ? null : AppTheme.muted))),
            if (!job.isVisible)
              Container(
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.muted.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text('Hidden',
                  style: TextStyle(fontSize: 10, color: AppTheme.muted)),
              ),
          ]),
          Text(job.department, style: const TextStyle(
            color: AppTheme.muted, fontSize: 12)),
        ])),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: AppTheme.muted, size: 20),
          onSelected: (value) {
            if (value == 'visibility') onToggleVisibility();
            if (value == 'delete') onDelete();
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'visibility',
              child: Row(children: [
                Icon(job.isVisible ? Icons.visibility_off : Icons.visibility,
                  size: 16, color: AppTheme.secondary),
                const SizedBox(width: 8),
                Text(job.isVisible ? 'Hide from candidates' : 'Show to candidates'),
              ]),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(children: [
                Icon(Icons.delete_outline, size: 16, color: AppTheme.accent),
                SizedBox(width: 8),
                Text('Delete role',
                  style: TextStyle(color: AppTheme.accent)),
              ]),
            ),
          ],
        ),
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


// ── Notifications Bottom Sheet ────────────────────────────────────────────────

class _NotificationsSheet extends StatelessWidget {
  final List<NotificationItem> notifications;
  const _NotificationsSheet({required this.notifications});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: AppTheme.muted.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2)),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.notifications_outlined,
                  color: AppTheme.primary, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('New Applications',
                  style: TextStyle(fontWeight: FontWeight.w700,
                    fontSize: 16, color: AppTheme.onSurface)),
                Text('${notifications.length} since your last visit',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
              ])),
              IconButton(
                icon: const Icon(Icons.close, size: 20, color: AppTheme.muted),
                splashRadius: 18,
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          const Divider(height: 1, color: Color(0xFF2A2A3E)),
          // List
          Expanded(
            child: notifications.isEmpty
              ? const Center(child: Column(
                  mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.inbox_outlined, size: 48, color: AppTheme.muted),
                  SizedBox(height: 12),
                  Text('No new applications',
                    style: TextStyle(color: AppTheme.muted)),
                ]))
              : ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: notifications.length,
                  separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: Color(0xFF2A2A3E)),
                  itemBuilder: (_, i) =>
                    _NotificationTile(item: notifications[i]),
                ),
          ),
        ]),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationItem item;
  const _NotificationTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final hasScore = item.techScore != null && item.techTotal != null;
    final pct = hasScore
        ? (item.techScore! / item.techTotal! * 100).round()
        : null;
    final scoreColor = pct == null
        ? AppTheme.muted
        : pct >= 70 ? AppTheme.success
        : pct >= 40 ? AppTheme.warning
        : AppTheme.accent;

    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (_) => ApplicationDetailDialog(
            candidateId: item.candidateId,
            name: item.candidateName,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppTheme.primary.withOpacity(0.12),
            child: Text(
              item.candidateName.isNotEmpty ? item.candidateName[0].toUpperCase() : '?',
              style: const TextStyle(color: AppTheme.primary,
                fontWeight: FontWeight.w700, fontSize: 14)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.candidateName,
              style: const TextStyle(fontWeight: FontWeight.w600,
                fontSize: 14, color: AppTheme.onSurface)),
            const SizedBox(height: 2),
            Text('Applied for ${item.jobTitle}',
              style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
            if (hasScore) ...[
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.quiz_outlined, size: 13, color: scoreColor),
                const SizedBox(width: 4),
                Text('Tech score: ${item.techScore}/${item.techTotal} ($pct%)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                    color: scoreColor)),
              ]),
            ],
            const SizedBox(height: 4),
            const Text('Tap to view full application →',
              style: TextStyle(fontSize: 11, color: AppTheme.primary)),
          ])),
          Text(_timeAgo(item.createdAt),
            style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
        ]),
      ),
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    return '${diff.inMinutes}m ago';
  }
}
