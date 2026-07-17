import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/pdf_extraction_service.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import 'application_success_screen.dart';

class CandidateApplyScreen extends StatefulWidget {
  final Job job;
  const CandidateApplyScreen({super.key, required this.job});

  @override
  State<CandidateApplyScreen> createState() => _CandidateApplyScreenState();
}

class _CandidateApplyScreenState extends State<CandidateApplyScreen> {
  int _step = 0;
  static const int _totalSteps = 7;
  bool _submitting = false;
  String? _submitError;

  // Step 1 — Personal Info
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _step1Key = GlobalKey<FormState>();

  // Step 2 — Work & Pay
  final _salaryCtrl = TextEditingController();
  String _workType = 'hybrid';
  final _workTypeReasonCtrl = TextEditingController();
  final _step2Key = GlobalKey<FormState>();

  // Step 3 — Work-Life Balance
  String _wlbImportance = 'high';
  String _preferredHours = 'flexible';
  final _ptoCtrl = TextEditingController();
  final _step3Key = GlobalKey<FormState>();

  // Step 4 — Location
  final _locationCtrl = TextEditingController();
  bool _willingToRelocate = false;
  final _relocateCitiesCtrl = TextEditingController();
  final _step4Key = GlobalKey<FormState>();

  // Step 5 — Technical (AI-generated MCQ)
  List<TechScreeningQuestion>? _techQuestions;
  bool _loadingQuestions = false;
  String? _questionsError;
  final List<int?> _selectedAnswers = List.filled(12, null);
  bool _techScoreRevealed = false;
  int _techScore = 0;

  // Step 6 — Timeline
  String _noticePeriod = '1_month';
  final _startDateCtrl = TextEditingController();
  final _motivationCtrl = TextEditingController();
  final _step6Key = GlobalKey<FormState>();

  // Step 7 — Resume
  String? _resumeFileName;
  String _extractedText = '';
  bool _extracting = false;
  String? _resumeError;

  @override
  void initState() {
    super.initState();
    _loadTechQuestions();
  }

  Future<void> _loadTechQuestions() async {
    if (_loadingQuestions) return;
    setState(() { _loadingQuestions = true; _questionsError = null; });
    try {
      final qs = await ApiService.getTechnicalQuestions(widget.job.id);
      if (mounted) setState(() { _techQuestions = qs; _loadingQuestions = false; });
    } catch (e) {
      if (mounted) {
        setState(() {
        _questionsError = 'Could not load questions. Tap retry.';
        _loadingQuestions = false;
      });
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _emailCtrl.dispose(); _phoneCtrl.dispose();
    _salaryCtrl.dispose(); _workTypeReasonCtrl.dispose();
    _ptoCtrl.dispose(); _locationCtrl.dispose(); _relocateCitiesCtrl.dispose();
    _startDateCtrl.dispose(); _motivationCtrl.dispose();
    super.dispose();
  }

  bool _validateStep() {
    switch (_step) {
      case 0: return _step1Key.currentState?.validate() ?? false;
      case 1: return _step2Key.currentState?.validate() ?? false;
      case 2: return _step3Key.currentState?.validate() ?? false;
      case 3: return _step4Key.currentState?.validate() ?? false;
      case 4:
        if (_loadingQuestions) return false;
        if (_techScoreRevealed) return true;
        final count = _techQuestions?.length ?? 0;
        final allAnswered = _selectedAnswers.take(count).every((a) => a != null);
        if (!allAnswered) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Please answer all questions before continuing.'),
            backgroundColor: AppTheme.accent,
            duration: Duration(seconds: 2),
          ));
          return false;
        }
        final qs = _techQuestions!;
        int correct = 0;
        for (int i = 0; i < qs.length && i < _selectedAnswers.length; i++) {
          if (_selectedAnswers[i] == qs[i].correctOption) correct++;
        }
        setState(() { _techScore = correct; _techScoreRevealed = true; });
        return false;
      case 5: return _step6Key.currentState?.validate() ?? false;
      case 6:
        if (_extractedText.isEmpty) {
          setState(() => _resumeError = 'Please upload your resume before submitting.');
          return false;
        }
        return true;
      default: return true;
    }
  }

  void _next() {
    if (!_validateStep()) return;
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _pickResume() async {
    setState(() { _extracting = true; _resumeError = null; });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        setState(() => _extracting = false);
        return;
      }
      final file = result.files.first;
      final bytes = file.bytes ?? Uint8List(0);
      final data = await compute(PdfExtractionService.extractAll, bytes);
      setState(() {
        _resumeFileName = file.name;
        _extractedText = data['text'] as String;
        _extracting = false;
        _resumeError = null;
      });
    } catch (e) {
      setState(() {
        _extracting = false;
        _resumeError = 'Failed to read PDF. Please try another file.';
      });
    }
  }

  Future<void> _submit() async {
    setState(() { _submitting = true; _submitError = null; });
    try {
      final questions = _techQuestions ?? [];
      final techAnswers = <TechnicalAnswer>[];
      for (int i = 0; i < questions.length; i++) {
        final q = questions[i];
        final sel = i < _selectedAnswers.length ? _selectedAnswers[i] : null;
        techAnswers.add(TechnicalAnswer(
          skill: q.skillArea.isEmpty ? q.difficulty : q.skillArea,
          experienceDescription: sel != null && sel < q.options.length
              ? q.options[sel]
              : '',
        ));
      }

      final relocateCities = _willingToRelocate
        ? _relocateCitiesCtrl.text.split(',')
            .map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
        : <String>[];

      final submission = ApplicationSubmission(
        jobId: widget.job.id,
        candidateName: _nameCtrl.text.trim(),
        candidateEmail: _emailCtrl.text.trim(),
        candidatePhone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        salaryExpectation: _salaryCtrl.text.trim(),
        workTypePreference: _workType,
        workTypeReason: _workTypeReasonCtrl.text.trim().isEmpty
          ? null : _workTypeReasonCtrl.text.trim(),
        wlbImportance: _wlbImportance,
        preferredHours: _preferredHours,
        ptoExpectations: _ptoCtrl.text.trim(),
        currentLocation: _locationCtrl.text.trim(),
        willingToRelocate: _willingToRelocate,
        preferredLocations: relocateCities,
        technicalAnswers: techAnswers,
        techScore: _techScoreRevealed ? _techScore : null,
        techTotal: _techScoreRevealed ? (_techQuestions?.length ?? 0) : null,
        noticePeriod: _noticePeriod,
        earliestStartDate: _startDateCtrl.text.trim(),
        joiningMotivation: _motivationCtrl.text.trim(),
        extractedText: _extractedText,
      );

      final result = await ApiService.submitApplication(submission);
      if (mounted) {
        Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => ApplicationSuccessScreen(
            result: result, job: widget.job)));
      }
    } catch (e) {
      String msg = 'Submission failed. Please try again.';
      if (e.toString().contains('already applied')) {
        msg = 'You have already applied for this position with that email address.';
      }
      setState(() { _submitting = false; _submitError = msg; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 18),
          onPressed: _back,
        ),
        title: Text(widget.job.title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600,
            color: AppTheme.onSurface),
          overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text('Step ${_step + 1} of $_totalSteps',
              style: const TextStyle(color: AppTheme.muted, fontSize: 13))),
          ),
        ],
      ),
      body: Column(children: [
        // Step indicator
        _StepIndicator(current: _step, total: _totalSteps),

        // Content
        Expanded(child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.04, 0), end: Offset.zero).animate(anim),
              child: child)),
          child: KeyedSubtree(
            key: ValueKey(_step),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: _buildStep(),
              )),
            ),
          ),
        )),

        // Error
        if (_submitError != null) _ErrorBar(message: _submitError!),

        // Navigation buttons
        _NavBar(
          step: _step, total: _totalSteps,
          onBack: _back, onNext: _next,
          submitting: _submitting,
        ),
      ]),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 0: return _Step1PersonalInfo(
        formKey: _step1Key, name: _nameCtrl, email: _emailCtrl, phone: _phoneCtrl);
      case 1: return _Step2WorkPay(
        formKey: _step2Key, salary: _salaryCtrl, workType: _workType,
        onWorkType: (v) => setState(() => _workType = v),
        reason: _workTypeReasonCtrl);
      case 2: return _Step3WLB(
        formKey: _step3Key, wlbImportance: _wlbImportance,
        onWLB: (v) => setState(() => _wlbImportance = v),
        preferredHours: _preferredHours,
        onHours: (v) => setState(() => _preferredHours = v),
        pto: _ptoCtrl);
      case 3: return _Step4Location(
        formKey: _step4Key, location: _locationCtrl,
        willingToRelocate: _willingToRelocate,
        onRelocate: (v) => setState(() => _willingToRelocate = v),
        relocateCities: _relocateCitiesCtrl);
      case 4: return _Step5Technical(
        questions: _techQuestions,
        loadingQuestions: _loadingQuestions,
        questionsError: _questionsError,
        selectedAnswers: _selectedAnswers,
        onAnswer: (qi, oi) => setState(() => _selectedAnswers[qi] = oi),
        scoreRevealed: _techScoreRevealed,
        score: _techScore,
        onRetry: _loadTechQuestions,
      );
      case 5: return _Step6Timeline(
        formKey: _step6Key, noticePeriod: _noticePeriod,
        onNotice: (v) => setState(() => _noticePeriod = v),
        startDate: _startDateCtrl, motivation: _motivationCtrl);
      case 6: return _Step7Resume(
        fileName: _resumeFileName, extractedText: _extractedText,
        extracting: _extracting, error: _resumeError, onPick: _pickResume);
      default: return const SizedBox.shrink();
    }
  }
}


// ── Step Indicator ───────────────────────────────────────────────────────────

class _StepIndicator extends StatelessWidget {
  final int current;
  final int total;
  const _StepIndicator({required this.current, required this.total});

  static const _labels = [
    'About You', 'Work & Pay', 'Balance', 'Location',
    'Technical', 'Timeline', 'Resume',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: List.generate(total, (i) {
          final done = i < current;
          final active = i == current;
          return Expanded(child: Row(children: [
            Expanded(child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 3,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: done || active ? AppTheme.primary
                  : const Color(0xFF2A2A3E),
              ),
            )),
            if (i < total - 1) const SizedBox(width: 3),
          ]));
        })),
        const SizedBox(height: 8),
        Text(_labels[current.clamp(0, _labels.length - 1)],
          style: const TextStyle(color: AppTheme.primary,
            fontWeight: FontWeight.w600, fontSize: 13)),
      ]),
    );
  }
}


// ── Nav Bar ──────────────────────────────────────────────────────────────────

class _NavBar extends StatelessWidget {
  final int step;
  final int total;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final bool submitting;

  const _NavBar({required this.step, required this.total, required this.onBack,
    required this.onNext, required this.submitting});

  @override
  Widget build(BuildContext context) {
    final isLast = step == total - 1;
    final isMobile = context.isMobile;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 16),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: Color(0xFF2A2A3E)))),
      child: Row(children: [
        OutlinedButton.icon(
          onPressed: submitting ? null : onBack,
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 14),
          label: Text(step == 0 ? 'Cancel' : 'Back'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.muted,
            side: const BorderSide(color: Color(0xFF3A3A5C)),
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const Spacer(),
        ElevatedButton(
          onPressed: submitting ? null : onNext,
          style: ElevatedButton.styleFrom(
            backgroundColor: isLast ? AppTheme.secondary : AppTheme.primary,
            foregroundColor: isLast ? Colors.black : Colors.white,
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 28, vertical: 13),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: submitting
            ? const SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Text(isLast ? 'Submit Application' : 'Continue',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Icon(isLast ? Icons.check_rounded : Icons.arrow_forward_ios_rounded,
                    size: 14),
                ],
              ]),
        ),
      ]),
    );
  }
}

class _ErrorBar extends StatelessWidget {
  final String message;
  const _ErrorBar({required this.message});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
    color: AppTheme.accent.withOpacity(0.1),
    child: Row(children: [
      const Icon(Icons.error_outline, color: AppTheme.accent, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
        style: const TextStyle(color: AppTheme.accent, fontSize: 13))),
    ]),
  );
}


// ─────────────────────────────────────────────────────────────────────────────
// Step 1 — Personal Info
// ─────────────────────────────────────────────────────────────────────────────

class _Step1PersonalInfo extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController name, email, phone;
  const _Step1PersonalInfo({required this.formKey, required this.name,
    required this.email, required this.phone});

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      icon: Icons.person_outline_rounded,
      title: 'About You',
      subtitle: 'Tell us who you are so we can get in touch.',
      child: Form(
        key: formKey,
        child: Column(children: [
          _field(name, 'Full Name', Icons.person_outline,
            validator: (v) => v!.trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 16),
          _field(email, 'Email Address', Icons.email_outlined,
            type: TextInputType.emailAddress,
            validator: (v) => v!.contains('@') && v.contains('.')
              ? null : 'Enter a valid email'),
          const SizedBox(height: 16),
          _field(phone, 'Phone Number (optional)', Icons.phone_outlined,
            type: TextInputType.phone),
        ]),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Step 2 — Work & Pay
// ─────────────────────────────────────────────────────────────────────────────

class _Step2WorkPay extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController salary, reason;
  final String workType;
  final void Function(String) onWorkType;

  const _Step2WorkPay({required this.formKey, required this.salary,
    required this.workType, required this.onWorkType, required this.reason});

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      icon: Icons.currency_rupee_rounded,
      title: 'Work & Pay Expectations',
      subtitle: 'Help us understand what you\'re looking for.',
      child: Form(
        key: formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _field(salary, 'Expected CTC in INR (e.g. ₹6,00,000 – ₹10,00,000)',
            Icons.currency_rupee_rounded,
            validator: (v) => v!.trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 24),
          const Text('Preferred Work Type',
            style: TextStyle(color: AppTheme.onSurface,
              fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 12),
          _ChoiceChips(
            options: const ['Remote', 'Hybrid', 'Onsite'],
            values: const ['remote', 'hybrid', 'onsite'],
            selected: workType,
            onSelect: onWorkType,
          ),
          const SizedBox(height: 20),
          _field(reason, 'Reason for preference (optional)',
            Icons.info_outline_rounded, maxLines: 3),
        ]),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Step 3 — Work-Life Balance
// ─────────────────────────────────────────────────────────────────────────────

class _Step3WLB extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String wlbImportance;
  final void Function(String) onWLB;
  final String preferredHours;
  final void Function(String) onHours;
  final TextEditingController pto;

  const _Step3WLB({required this.formKey, required this.wlbImportance,
    required this.onWLB, required this.preferredHours, required this.onHours,
    required this.pto});

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      icon: Icons.balance_rounded,
      title: 'Work-Life Balance',
      subtitle: 'We want to find a setup where you\'ll thrive.',
      child: Form(
        key: formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('How important is work-life balance to you?',
            style: TextStyle(color: AppTheme.onSurface,
              fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 12),
          _ChoiceChips(
            options: const ['Very Important', 'Somewhat Important', 'Flexible'],
            values: const ['high', 'medium', 'low'],
            selected: wlbImportance, onSelect: onWLB,
          ),
          const SizedBox(height: 24),
          const Text('Preferred Working Hours',
            style: TextStyle(color: AppTheme.onSurface,
              fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 12),
          _ChoiceChips(
            options: const ['Standard (9-5)', 'Flexible', 'Compressed Week'],
            values: const ['standard', 'flexible', 'compressed'],
            selected: preferredHours, onSelect: onHours,
          ),
          const SizedBox(height: 24),
          _field(pto,
            'Leave / PTO expectations (e.g. "20 days annual leave")',
            Icons.event_available_outlined, maxLines: 2,
            validator: (v) => v!.trim().isEmpty ? 'Required' : null),
        ]),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Step 4 — Location
// ─────────────────────────────────────────────────────────────────────────────

class _Step4Location extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController location, relocateCities;
  final bool willingToRelocate;
  final void Function(bool) onRelocate;

  const _Step4Location({required this.formKey, required this.location,
    required this.willingToRelocate, required this.onRelocate,
    required this.relocateCities});

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      icon: Icons.location_on_outlined,
      title: 'Location Preferences',
      subtitle: 'Where are you based and where are you willing to go?',
      child: Form(
        key: formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _field(location, 'Current City / Country', Icons.my_location_rounded,
            validator: (v) => v!.trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 24),
          Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Text('Open to Relocation?',
                style: TextStyle(color: AppTheme.onSurface,
                  fontWeight: FontWeight.w600, fontSize: 14)),
              SizedBox(height: 4),
              Text('Would you move for the right opportunity?',
                style: TextStyle(color: AppTheme.muted, fontSize: 12)),
            ])),
            Switch.adaptive(
              value: willingToRelocate,
              onChanged: onRelocate,
              activeColor: AppTheme.secondary,
            ),
          ]),
          if (willingToRelocate) ...[
            const SizedBox(height: 16),
            _field(relocateCities,
              'Preferred cities (comma-separated, e.g. "London, Berlin")',
              Icons.explore_outlined, maxLines: 2),
          ],
        ]),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Step 5 — Technical Screening (MCQ + Scoreboard)
// ─────────────────────────────────────────────────────────────────────────────

class _Step5Technical extends StatelessWidget {
  final List<TechScreeningQuestion>? questions;
  final bool loadingQuestions;
  final String? questionsError;
  final List<int?> selectedAnswers;
  final void Function(int qi, int oi) onAnswer;
  final bool scoreRevealed;
  final int score;
  final VoidCallback onRetry;

  const _Step5Technical({
    required this.questions,
    required this.loadingQuestions,
    required this.questionsError,
    required this.selectedAnswers,
    required this.onAnswer,
    required this.scoreRevealed,
    required this.score,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      icon: Icons.quiz_rounded,
      title: 'Technical Screening',
      subtitle: scoreRevealed
          ? 'Quiz complete — here\'s your result!'
          : '12 MCQ questions tailored to this role. Select the best answer for each.',
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (loadingQuestions) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2),
          SizedBox(height: 16),
          Text('Generating questions tailored to this role…',
            style: TextStyle(color: AppTheme.muted, fontSize: 13),
            textAlign: TextAlign.center),
        ]),
      );
    }

    if (questionsError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(children: [
          const Icon(Icons.error_outline, color: AppTheme.accent, size: 40),
          const SizedBox(height: 12),
          Text(questionsError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary, foregroundColor: Colors.white),
          ),
        ]),
      );
    }

    final qs = questions;
    if (qs == null || qs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text('No questions available.',
          style: TextStyle(color: AppTheme.muted)),
      );
    }

    return scoreRevealed ? _buildScoreboard(qs) : _buildQuestions(qs);
  }

  // ── MCQ Questions ──────────────────────────────────────────────────────────

  Widget _buildQuestions(List<TechScreeningQuestion> qs) {
    final easy     = qs.where((q) => q.difficulty == 'easy').toList();
    final moderate = qs.where((q) => q.difficulty == 'moderate').toList();
    final hard     = qs.where((q) => q.difficulty == 'hard').toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _section('Easy',     easy,     qs, AppTheme.success),
      _section('Moderate', moderate, qs, AppTheme.warning),
      _section('Hard',     hard,     qs, AppTheme.accent),
    ]);
  }

  Widget _section(String label, List<TechScreeningQuestion> subset,
      List<TechScreeningQuestion> all, Color color) {
    if (subset.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withOpacity(0.4)),
          ),
          child: Text(label,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        Text('${subset.length} question${subset.length > 1 ? "s" : ""}',
          style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      ]),
      const SizedBox(height: 16),
      ...subset.map((q) {
        final idx = all.indexOf(q);
        final sel = idx < selectedAnswers.length ? selectedAnswers[idx] : null;
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: _QuestionCard(
            index: idx, question: q, selected: sel, color: color,
            onSelect: (oi) => onAnswer(idx, oi),
          ),
        );
      }),
      const SizedBox(height: 8),
    ]);
  }

  // ── Scoreboard ─────────────────────────────────────────────────────────────

  Widget _buildScoreboard(List<TechScreeningQuestion> qs) {
    final total = qs.length;
    final pct   = total > 0 ? (score / total * 100).round() : 0;
    final color = pct >= 70 ? AppTheme.success
        : pct >= 40 ? AppTheme.warning
        : AppTheme.accent;

    final easyQs = qs.where((q) => q.difficulty == 'easy').toList();
    final modQs  = qs.where((q) => q.difficulty == 'moderate').toList();
    final hardQs = qs.where((q) => q.difficulty == 'hard').toList();

    int countCorrect(List<TechScreeningQuestion> sub) => sub.where((q) {
      final i = qs.indexOf(q);
      return i < selectedAnswers.length && selectedAnswers[i] == q.correctOption;
    }).length;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

      // ── Big score card ────────────────────────────────────────────────────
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
            width: 96, height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.12),
              border: Border.all(color: color, width: 3),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('$score',
                style: TextStyle(color: color, fontSize: 30, fontWeight: FontWeight.w800)),
              Text('/ $total',
                style: TextStyle(color: color.withOpacity(0.65), fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 14),
          Text('$pct% Score',
            style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            pct >= 70
              ? 'Excellent! You handled this role\'s technical screening really well.'
              : pct >= 40
              ? 'Good effort! A few areas to brush up on.'
              : 'Keep learning — this role requires deeper technical expertise.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.5),
          ),
        ]),
      ),

      const SizedBox(height: 20),

      // ── Difficulty breakdown ───────────────────────────────────────────────
      Row(children: [
        _diffBadge('Easy',     countCorrect(easyQs), easyQs.length, AppTheme.success),
        const SizedBox(width: 10),
        _diffBadge('Moderate', countCorrect(modQs),  modQs.length,  AppTheme.warning),
        const SizedBox(width: 10),
        _diffBadge('Hard',     countCorrect(hardQs), hardQs.length, AppTheme.accent),
      ]),

      const SizedBox(height: 24),

      // ── Per-question review ───────────────────────────────────────────────
      const Text('Question Review',
        style: TextStyle(color: AppTheme.onSurface,
          fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 12),

      ...qs.asMap().entries.map((e) {
        final i   = e.key;
        final q   = e.value;
        final sel = i < selectedAnswers.length ? selectedAnswers[i] : null;
        final ok  = sel == q.correctOption;
        final diffColor = q.difficulty == 'easy'     ? AppTheme.success
            : q.difficulty == 'moderate' ? AppTheme.warning
            : AppTheme.accent;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ok
                ? AppTheme.success.withOpacity(0.06)
                : AppTheme.accent.withOpacity(0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: ok
                ? AppTheme.success.withOpacity(0.3)
                : AppTheme.accent.withOpacity(0.3)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: ok ? AppTheme.success : AppTheme.accent, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: diffColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(4)),
                child: Text('Q${i + 1} · ${q.difficulty}',
                  style: TextStyle(color: diffColor,
                    fontSize: 10, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 6),
              Text(q.question,
                style: const TextStyle(color: AppTheme.onSurface,
                  fontSize: 13, height: 1.4)),
              if (q.options.isNotEmpty) ...[
                const SizedBox(height: 6),
                if (!ok && sel != null)
                  _reviewRow(Icons.close, AppTheme.accent,
                    'Your answer: ${q.options[sel]}'),
                _reviewRow(Icons.check, AppTheme.success,
                  'Correct: ${q.options[q.correctOption]}'),
              ],
            ])),
          ]),
        );
      }),
    ]);
  }

  Widget _diffBadge(String label, int correct, int total, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withOpacity(0.25)),
          ),
          child: Column(children: [
            Text('$correct/$total',
              style: TextStyle(color: color, fontSize: 18,
                fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label,
              style: TextStyle(color: color.withOpacity(0.8), fontSize: 11)),
          ]),
        ),
      );

  Widget _reviewRow(IconData icon, Color color, String text) =>
      Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 5),
          Expanded(child: Text(text,
            style: TextStyle(color: color, fontSize: 12))),
        ]),
      );
}


// ─────────────────────────────────────────────────────────────────────────────
// MCQ Option Card
// ─────────────────────────────────────────────────────────────────────────────

class _QuestionCard extends StatelessWidget {
  final int index;
  final TechScreeningQuestion question;
  final int? selected;
  final Color color;
  final void Function(int) onSelect;

  const _QuestionCard({
    required this.index, required this.question, required this.selected,
    required this.color, required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    const labels = ['A', 'B', 'C', 'D'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 26, height: 26,
          margin: const EdgeInsets.only(top: 1, right: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15), shape: BoxShape.circle),
          child: Center(child: Text('${index + 1}',
            style: TextStyle(color: color, fontSize: 11,
              fontWeight: FontWeight.w700))),
        ),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(question.question,
            style: const TextStyle(color: AppTheme.onSurface,
              fontSize: 14, fontWeight: FontWeight.w600, height: 1.4)),
          if (question.skillArea.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(question.skillArea,
              style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
          ],
        ])),
      ]),
      const SizedBox(height: 12),
      ...List.generate(question.options.length, (i) {
        final active = selected == i;
        return GestureDetector(
          onTap: () => onSelect(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: active ? color.withOpacity(0.12) : AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active ? color : const Color(0xFF3A3A5C),
                width: active ? 1.5 : 1),
            ),
            child: Row(children: [
              Container(
                width: 24, height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? color : Colors.transparent,
                  border: Border.all(
                    color: active ? color : AppTheme.muted, width: 1.5),
                ),
                child: Center(child: Text(labels[i],
                  style: TextStyle(
                    color: active ? Colors.white : AppTheme.muted,
                    fontSize: 11, fontWeight: FontWeight.w700))),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(question.options[i],
                style: TextStyle(
                  color: active ? AppTheme.onSurface : AppTheme.muted,
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w500 : FontWeight.normal))),
            ]),
          ),
        );
      }),
    ]);
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Step 6 — Joining Timeline
// ─────────────────────────────────────────────────────────────────────────────

class _Step6Timeline extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String noticePeriod;
  final void Function(String) onNotice;
  final TextEditingController startDate, motivation;

  const _Step6Timeline({required this.formKey, required this.noticePeriod,
    required this.onNotice, required this.startDate, required this.motivation});

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      icon: Icons.calendar_today_rounded,
      title: 'Joining Timeline',
      subtitle: 'When can you start? What drives you to join us?',
      child: Form(
        key: formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Notice Period',
            style: TextStyle(color: AppTheme.onSurface,
              fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 12),
          _ChoiceChips(
            options: const ['Immediately', '2 Weeks', '1 Month', '2 Months', '3 Months'],
            values: const ['immediately', '2_weeks', '1_month', '2_months', '3_months'],
            selected: noticePeriod, onSelect: onNotice,
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.now().add(const Duration(days: 30)),
                firstDate: DateTime.now(),
                lastDate: DateTime(DateTime.now().year + 3),
                builder: (ctx, child) => Theme(
                  data: Theme.of(ctx).copyWith(
                    colorScheme: const ColorScheme.dark(
                      primary: AppTheme.primary,
                      onPrimary: Colors.white,
                      surface: AppTheme.surface,
                      onSurface: AppTheme.onSurface,
                    ),
                  ),
                  child: child!,
                ),
              );
              if (picked != null) {
                startDate.text = DateFormat('d MMMM yyyy').format(picked);
              }
            },
            child: AbsorbPointer(
              child: TextFormField(
                controller: startDate,
                decoration: const InputDecoration(
                  labelText: 'Earliest possible joining date',
                  prefixIcon: Icon(Icons.calendar_month_rounded),
                  suffixIcon: Icon(Icons.arrow_drop_down_rounded,
                    color: AppTheme.muted),
                ),
                validator: (v) => v!.trim().isEmpty ? 'Required' : null,
              ),
            ),
          ),
          const SizedBox(height: 20),
          _field(motivation,
            'Why do you want to join us? What excites you about this role?',
            Icons.lightbulb_outline_rounded, maxLines: 4,
            validator: (v) => v!.trim().isEmpty ? 'Required' : null),
        ]),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Step 7 — Resume Upload
// ─────────────────────────────────────────────────────────────────────────────

class _Step7Resume extends StatelessWidget {
  final String? fileName;
  final String extractedText;
  final bool extracting;
  final String? error;
  final VoidCallback onPick;

  const _Step7Resume({this.fileName, required this.extractedText,
    required this.extracting, this.error, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final uploaded = fileName != null && extractedText.isNotEmpty;
    return _StepCard(
      icon: Icons.description_outlined,
      title: 'Upload Your Resume',
      subtitle: 'Your resume will be read by our AI before it reaches HR.',
      child: Column(children: [
        // Privacy note
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.secondary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.secondary.withOpacity(0.25))),
          child: const Row(children: [
            Icon(Icons.security, color: AppTheme.secondary, size: 20),
            SizedBox(width: 10),
            Expanded(child: Text(
              'Your resume text is extracted on your device. Only the text '
              'content is sent to our servers for AI matching.',
              style: TextStyle(color: AppTheme.secondary, fontSize: 12, height: 1.4))),
          ]),
        ),

        const SizedBox(height: 24),

        // Upload area
        GestureDetector(
          onTap: extracting ? null : onPick,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: uploaded ? AppTheme.secondary.withOpacity(0.06)
                : AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: uploaded ? AppTheme.secondary.withOpacity(0.4)
                  : error != null ? AppTheme.accent.withOpacity(0.4)
                  : const Color(0xFF3A3A5C),
                width: 1.5,
                style: BorderStyle.solid,
              ),
            ),
            child: Column(children: [
              if (extracting)
                const CircularProgressIndicator(
                  color: AppTheme.primary, strokeWidth: 2)
              else if (uploaded) ...[
                const Icon(Icons.check_circle_rounded,
                  color: AppTheme.secondary, size: 40),
                const SizedBox(height: 12),
                Text(fileName!,
                  style: const TextStyle(fontWeight: FontWeight.w600,
                    color: AppTheme.secondary, fontSize: 14)),
                const SizedBox(height: 4),
                const Text('Resume uploaded successfully',
                  style: TextStyle(color: AppTheme.muted, fontSize: 12)),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: onPick,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.muted,
                    side: const BorderSide(color: Color(0xFF3A3A5C)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Change file',
                    style: TextStyle(fontSize: 12)),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withOpacity(0.1),
                    shape: BoxShape.circle),
                  child: const Icon(Icons.upload_file_rounded,
                    color: AppTheme.primary, size: 28)),
                const SizedBox(height: 14),
                const Text('Click to upload your resume',
                  style: TextStyle(fontWeight: FontWeight.w600,
                    color: AppTheme.onSurface, fontSize: 14)),
                const SizedBox(height: 4),
                const Text('PDF format only · Max 10MB',
                  style: TextStyle(color: AppTheme.muted, fontSize: 12)),
              ],
            ]),
          ),
        ),

        if (error != null) ...[
          const SizedBox(height: 10),
          Text(error!,
            style: const TextStyle(color: AppTheme.accent, fontSize: 12)),
        ],

        if (uploaded && extractedText.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Extracted content preview',
                style: TextStyle(color: AppTheme.muted,
                  fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(
                extractedText.length > 300
                  ? '${extractedText.substring(0, 300)}…'
                  : extractedText,
                style: const TextStyle(color: AppTheme.onSurface,
                  fontSize: 12, height: 1.5)),
            ]),
          ),
        ],
      ]),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Shared helpers
// ─────────────────────────────────────────────────────────────────────────────

class _StepCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  const _StepCard({required this.icon, required this.title,
    required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 8),
      Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.primary, AppTheme.secondary],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700,
            fontSize: 18, color: AppTheme.onSurface)),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(
            color: AppTheme.muted, fontSize: 13)),
        ])),
      ]).animate().fadeIn().slideX(begin: -0.03, end: 0),
      const SizedBox(height: 28),
      child.animate().fadeIn(delay: 100.ms),
    ]);
  }
}

class _ChoiceChips extends StatelessWidget {
  final List<String> options;
  final List<String> values;
  final String selected;
  final void Function(String) onSelect;

  const _ChoiceChips({required this.options, required this.values,
    required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8,
      children: List.generate(options.length, (i) {
        final active = selected == values[i];
        return GestureDetector(
          onTap: () => onSelect(values[i]),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: active ? AppTheme.primary : AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: active ? AppTheme.primary : const Color(0xFF3A3A5C)),
            ),
            child: Text(options[i], style: TextStyle(
              color: active ? Colors.white : AppTheme.muted,
              fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              fontSize: 13)),
          ),
        );
      }),
    );
  }
}

Widget _field(
  TextEditingController ctrl,
  String label,
  IconData icon, {
  TextInputType? type,
  int maxLines = 1,
  String? Function(String?)? validator,
}) {
  return TextFormField(
    controller: ctrl,
    keyboardType: type,
    maxLines: maxLines,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: maxLines == 1 ? Icon(icon) : null,
      alignLabelWithHint: maxLines > 1,
    ),
    validator: validator,
  );
}
