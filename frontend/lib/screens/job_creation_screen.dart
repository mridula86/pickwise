import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class JobCreationScreen extends StatefulWidget {
  const JobCreationScreen({super.key});

  @override
  State<JobCreationScreen> createState() => _JobCreationScreenState();
}

class _JobCreationScreenState extends State<JobCreationScreen> {
  int _step = 0; // 0: JD Input, 1: Review & Edit, 2: Done
  final _jdController = TextEditingController();
  bool _parsing = false;
  bool _saving = false;
  bool _suggestingFields = false;
  Map<String, dynamic>? _parsed;
  String? _error;

  // Editable fields
  final _titleCtrl = TextEditingController();
  final _deptCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _growthCtrl = TextEditingController();
  String _level = 'mid';
  int _minYears = 3;
  final List<String> _responsibilities = [];
  final List<Map<String, dynamic>> _skills = [];
  final _respCtrl = TextEditingController();
  final _skillCtrl = TextEditingController();

  final List<String> _levels = ['junior', 'mid', 'senior', 'lead'];

  @override
  void dispose() {
    _jdController.dispose(); _titleCtrl.dispose(); _deptCtrl.dispose();
    _descCtrl.dispose(); _growthCtrl.dispose(); _respCtrl.dispose(); _skillCtrl.dispose();
    super.dispose();
  }

  Future<void> _parseJD() async {
    if (_jdController.text.trim().isEmpty) {
      setState(() => _error = 'Please paste a job description');
      return;
    }
    setState(() { _parsing = true; _error = null; });
    try {
      final parsed = await ApiService.parseJD(_jdController.text);
      _parsed = parsed;
      _titleCtrl.text = parsed['title'] ?? '';
      _deptCtrl.text = parsed['department'] ?? '';
      _descCtrl.text = _jdController.text;
      _growthCtrl.text = parsed['growth_trajectory'] ?? '';
      _level = parsed['experience_level'] ?? 'mid';
      _minYears = parsed['min_experience_years'] ?? 3;
      _responsibilities.clear();
      _responsibilities.addAll(List<String>.from(parsed['responsibilities'] ?? []));
      _skills.clear();
      _skills.addAll(List<Map<String, dynamic>>.from(
        (parsed['required_skills'] ?? []).map((s) => Map<String, dynamic>.from(s))));
      setState(() { _parsing = false; _step = 1; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _parsing = false; });
    }
  }

  Future<void> _suggestFields() async {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter a job title first so AI can suggest the department and growth trajectory.');
      return;
    }
    setState(() { _suggestingFields = true; _error = null; });
    try {
      final result = await ApiService.suggestJobFields(
        title: _titleCtrl.text.trim(),
        level: _level,
        responsibilities: List<String>.from(_responsibilities),
      );
      setState(() {
        if ((result['department'] ?? '').toString().isNotEmpty) {
          _deptCtrl.text = result['department'];
        }
        if ((result['growth_trajectory'] ?? '').toString().isNotEmpty) {
          _growthCtrl.text = result['growth_trajectory'];
        }
        _suggestingFields = false;
      });
    } catch (_) {
      setState(() { _suggestingFields = false; _error = 'AI suggestion failed. Please fill manually.'; });
    }
  }

  Future<void> _saveJob() async {
    setState(() { _saving = true; _error = null; });
    try {
      await ApiService.createJob({
        'title': _titleCtrl.text,
        'department': _deptCtrl.text,
        'description': _descCtrl.text,
        'responsibilities': _responsibilities,
        'required_skills': _skills,
        'experience_level': _level,
        'min_experience_years': _minYears,
        'growth_trajectory': _growthCtrl.text,
      });
      setState(() { _saving = false; _step = 2; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Job Role'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context, _step == 2),
        ),
      ),
      body: _step == 0 ? _buildJDStep()
          : _step == 1 ? _buildEditStep()
          : _buildSuccessStep(),
    );
  }

  Widget _buildJDStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const GradientHeader(
          title: 'Paste Job Description',
          subtitle: 'Claude AI will parse it into structured requirements',
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _jdController,
          maxLines: 18,
          decoration: const InputDecoration(
            hintText: 'Paste the full job description here...',
            alignLabelWithHint: true,
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: AppTheme.accent, fontSize: 13)),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _parsing ? null : _parseJD,
            icon: _parsing
                ? const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.auto_awesome),
            label: Text(_parsing ? 'Parsing with Claude AI...' : 'Parse & Continue'),
          ),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('— or —',
          style: TextStyle(color: AppTheme.muted, fontSize: 12))),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              // Skip JD parsing, go directly to manual form
              setState(() => _step = 1);
            },
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Fill Form Manually'),
          ),
        ),
      ]),
    );
  }

  Widget _buildEditStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_parsed != null) Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.success.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.success.withOpacity(0.3)),
          ),
          child: const Row(children: [
            Icon(Icons.check_circle_outline, color: AppTheme.success, size: 18),
            SizedBox(width: 8),
            Text('AI parsed your JD — review and edit below',
              style: TextStyle(color: AppTheme.success, fontSize: 13)),
          ]),
        ),

        const SizedBox(height: 24),
        _field(_titleCtrl, 'Job Title', Icons.work_outline),
        const SizedBox(height: 16),

        // Department — with AI suggest button
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextFormField(
              controller: _deptCtrl,
              decoration: const InputDecoration(
                labelText: 'Department',
                prefixIcon: Icon(Icons.business_outlined),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _AiSuggestButton(
            loading: _suggestingFields,
            onTap: _suggestFields,
          ),
        ]),

        const SizedBox(height: 16),

        // Growth Trajectory — with AI suggest button
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextFormField(
              controller: _growthCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Growth Trajectory',
                prefixIcon: Icon(Icons.trending_up),
                hintText: 'e.g., This role evolves into Senior Engineer within 2 years',
                alignLabelWithHint: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _AiSuggestButton(
            loading: _suggestingFields,
            onTap: _suggestFields,
          ),
        ]),

        const SizedBox(height: 24),
        const SectionHeader(title: 'Experience Requirements'),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _level,
              decoration: const InputDecoration(labelText: 'Level'),
              items: _levels.map((l) => DropdownMenuItem(value: l,
                child: Text(l[0].toUpperCase() + l.substring(1)))).toList(),
              onChanged: (v) => setState(() => _level = v!),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              initialValue: _minYears.toString(),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Min Years'),
              onChanged: (v) => _minYears = int.tryParse(v) ?? _minYears,
            ),
          ),
        ]),

        const SizedBox(height: 24),
        SectionHeader(title: 'Responsibilities (${_responsibilities.length})'),
        const SizedBox(height: 12),
        ..._responsibilities.asMap().entries.map((e) => ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.check_circle_outline,
            color: AppTheme.secondary, size: 18),
          title: Text(e.value, style: const TextStyle(fontSize: 13)),
          trailing: IconButton(
            icon: const Icon(Icons.remove_circle_outline, color: AppTheme.accent, size: 18),
            onPressed: () => setState(() => _responsibilities.removeAt(e.key)),
          ),
        )),
        Row(children: [
          Expanded(
            child: TextFormField(
              controller: _respCtrl,
              decoration: const InputDecoration(
                hintText: 'Add responsibility...', isDense: true),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle, color: AppTheme.primary),
            onPressed: () {
              if (_respCtrl.text.trim().isNotEmpty) {
                setState(() {
                  _responsibilities.add(_respCtrl.text.trim());
                  _respCtrl.clear();
                });
              }
            },
          ),
        ]),

        const SizedBox(height: 24),
        SectionHeader(title: 'Required Skills (${_skills.length})'),
        const SizedBox(height: 12),
        ..._skills.asMap().entries.map((e) {
          final s = e.value;
          final color = s['importance'] == 'required' ? AppTheme.accent
              : s['importance'] == 'preferred' ? AppTheme.secondary : AppTheme.muted;
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(s['importance'] ?? 'preferred',
                style: TextStyle(fontSize: 10, color: color)),
            ),
            title: Text(s['skill'] ?? '', style: const TextStyle(fontSize: 13)),
            trailing: IconButton(
              icon: const Icon(Icons.remove_circle_outline, color: AppTheme.accent, size: 18),
              onPressed: () => setState(() => _skills.removeAt(e.key)),
            ),
          );
        }),
        Row(children: [
          Expanded(
            child: TextFormField(
              controller: _skillCtrl,
              decoration: const InputDecoration(
                hintText: 'Add skill...', isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          DropdownButton<String>(
            value: 'required',
            items: ['required', 'preferred', 'bonus'].map((i) =>
              DropdownMenuItem(value: i, child: Text(i))).toList(),
            onChanged: (importance) {
              if (_skillCtrl.text.trim().isNotEmpty) {
                setState(() {
                  _skills.add({'skill': _skillCtrl.text.trim(),
                    'importance': importance, 'min_years': null});
                  _skillCtrl.clear();
                });
              }
            },
          ),
        ]),

        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: const TextStyle(color: AppTheme.accent)),
        ],

        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _saveJob,
            icon: _saving
                ? const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Creating Role...' : 'Create Role'),
          ),
        ),
        const SizedBox(height: 32),
      ]),
    );
  }

  Widget _buildSuccessStep() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.success.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, size: 64, color: AppTheme.success),
          ).animate().scale(curve: Curves.elasticOut),
          const SizedBox(height: 24),
          Text('Role Created!', style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 8),
          Text(_titleCtrl.text, style: const TextStyle(color: AppTheme.muted)),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Go to Dashboard'),
          ),
        ]),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon,
      {int maxLines = 1, String? hint}) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label, hintText: hint,
        prefixIcon: Icon(icon),
        alignLabelWithHint: maxLines > 1,
      ),
    );
  }
}


class _AiSuggestButton extends StatelessWidget {
  final bool loading;
  final VoidCallback onTap;
  const _AiSuggestButton({required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Auto-fill with AI',
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 44,
          height: 56,
          decoration: BoxDecoration(
            gradient: loading
                ? null
                : const LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            color: loading ? AppTheme.surfaceVariant : null,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF3A3A5C)),
          ),
          child: loading
              ? const Center(
                  child: SizedBox(
                    width: 16, height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppTheme.primary),
                  ),
                )
              : const Icon(Icons.auto_awesome_rounded,
                  size: 18, color: Colors.white),
        ),
      ),
    );
  }
}
