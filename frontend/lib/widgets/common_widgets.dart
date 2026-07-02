import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import '../theme/app_theme.dart';

// ─── Score Ring ────────────────────────────────────────────────────────────────

class ScoreRing extends StatelessWidget {
  final double score;
  final double size;
  final String? label;

  const ScoreRing({super.key, required this.score, this.size = 80, this.label});

  @override
  Widget build(BuildContext context) {
    final color = scoreColor(score);
    return CircularPercentIndicator(
      radius: size / 2,
      lineWidth: size * 0.1,
      percent: (score / 100).clamp(0, 1),
      center: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(score.toInt().toString(),
            style: TextStyle(fontSize: size * 0.25,
              fontWeight: FontWeight.w700, color: color)),
          if (label != null)
            Text(label!, style: TextStyle(fontSize: size * 0.12,
              color: AppTheme.muted)),
        ],
      ),
      progressColor: color,
      backgroundColor: color.withOpacity(0.15),
      circularStrokeCap: CircularStrokeCap.round,
      animation: true,
      animationDuration: 800,
    );
  }
}

// ─── Score Bar ─────────────────────────────────────────────────────────────────

class ScoreBar extends StatelessWidget {
  final String label;
  final double score;

  const ScoreBar({super.key, required this.label, required this.score});

  @override
  Widget build(BuildContext context) {
    final color = scoreColor(score);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        Text('${score.toInt()}',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: (score / 100).clamp(0, 1),
          backgroundColor: color.withOpacity(0.15),
          valueColor: AlwaysStoppedAnimation(color),
          minHeight: 6,
        ),
      ),
    ]);
  }
}

// ─── Status Chip ───────────────────────────────────────────────────────────────

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip({super.key, required this.status});

  Color get _color {
    switch (status.toLowerCase()) {
      case 'passed': case 'complete': return AppTheme.success;
      case 'filtered': return AppTheme.accent;
      case 'analyzing': return AppTheme.warning;
      default: return AppTheme.muted;
    }
  }

  String get _label => status.isEmpty ? 'Unknown' : status[0].toUpperCase() + status.substring(1);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _color.withOpacity(0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6,
          decoration: BoxDecoration(shape: BoxShape.circle, color: _color)),
        const SizedBox(width: 6),
        Text(_label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
          color: _color)),
      ]),
    );
  }
}

// ─── Section Header ────────────────────────────────────────────────────────────

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;

  const SectionHeader({super.key, required this.title, this.action});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(width: 3, height: 18,
        decoration: BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.circular(2))),
      const SizedBox(width: 10),
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
      if (action != null) action!,
    ]);
  }
}

// ─── Animated Card ─────────────────────────────────────────────────────────────

class AnimatedCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final int delay;

  const AnimatedCard({super.key, required this.child, this.onTap, this.delay = 0});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ).animate().fadeIn(delay: Duration(milliseconds: delay * 80))
     .slideY(begin: 0.1, end: 0);
  }
}

// ─── Tag Chip ──────────────────────────────────────────────────────────────────

class TagChip extends StatelessWidget {
  final String label;
  final Color? color;
  final IconData? icon;

  const TagChip({super.key, required this.label, this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.primary;
    return Container(
      margin: const EdgeInsets.only(right: 6, bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withOpacity(0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: c),
          const SizedBox(width: 4),
        ],
        Text(label, style: TextStyle(fontSize: 11, color: c,
          fontWeight: FontWeight.w500)),
      ]),
    );
  }
}

// ─── Loading Overlay ───────────────────────────────────────────────────────────

class LoadingOverlay extends StatelessWidget {
  final String message;
  const LoadingOverlay({super.key, this.message = 'Processing...'});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.7),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(color: AppTheme.primary),
            const SizedBox(height: 20),
            Text(message, style: const TextStyle(color: AppTheme.onSurface)),
          ]),
        ),
      ),
    );
  }
}

// ─── Empty State ───────────────────────────────────────────────────────────────

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const EmptyState({super.key, required this.icon, required this.title,
    required this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 64, color: AppTheme.muted.withOpacity(0.5)),
        const SizedBox(height: 16),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(subtitle, textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium),
        if (action != null) ...[const SizedBox(height: 24), action!],
      ]),
    ).animate().fadeIn();
  }
}

// ─── Gradient Header ───────────────────────────────────────────────────────────

class GradientHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const GradientHeader({super.key, required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primary.withOpacity(0.3), AppTheme.secondary.withOpacity(0.1)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
            ],
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}
