import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/encryption_service.dart';
import '../services/pdf_extraction_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

enum UploadStep { select, extracting, encrypting, uploading, done }

class ResumeUploadScreen extends StatefulWidget {
  final Job job;
  const ResumeUploadScreen({super.key, required this.job});

  @override
  State<ResumeUploadScreen> createState() => _ResumeUploadScreenState();
}

// On Flutter Web, compute() has no real isolate to hop to and just runs the
// callback synchronously on the UI thread, so a setState() right before it
// never gets a chance to paint before the thread blocks. Yielding a frame
// first lets the browser render the spinner before the freeze.
Future<void> _yieldFrame() => Future.delayed(const Duration(milliseconds: 50));

class _ResumeUploadScreenState extends State<ResumeUploadScreen> {
  UploadStep _step = UploadStep.select;
  PlatformFile? _file;
  Uint8List? _fileBytes;
  String? _extractedText;
  String? _error;

  // Form fields
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // Progress
  String _progressMessage = '';
  int _pagesFound = 0;
  bool _autoExtracting = false;
  bool _nameAutoFilled = false;
  bool _emailAutoFilled = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.bytes == null) return;

    if (!PdfExtractionService.isValidPdf(file.bytes!)) {
      setState(() => _error = 'Invalid PDF file');
      return;
    }

    setState(() {
      _file = file;
      _fileBytes = file.bytes;
      _error = null;
      _extractedText = null;
      _autoExtracting = true;
      _nameAutoFilled = false;
      _emailAutoFilled = false;
    });
    await _yieldFrame();

    try {
      final data = await compute(PdfExtractionService.extractAll, file.bytes!);

      setState(() {
        _extractedText = data['text'] as String;
        _pagesFound = data['pageCount'] as int;
        _autoExtracting = false;
        if (data['name'] != null) {
          _nameCtrl.text = data['name'] as String;
          _nameAutoFilled = true;
        }
        if (data['email'] != null) {
          _emailCtrl.text = data['email'] as String;
          _emailAutoFilled = true;
        }
        if (data['phone'] != null && _phoneCtrl.text.isEmpty) {
          _phoneCtrl.text = data['phone'] as String;
        }
      });
    } catch (_) {
      setState(() => _autoExtracting = false);
    }
  }

  Future<void> _processAndUpload() async {
    if (!_formKey.currentState!.validate()) return;
    if (_fileBytes == null) {
      setState(() => _error = 'Please select a resume PDF');
      return;
    }

    setState(() {
      _step = UploadStep.extracting;
      _progressMessage = 'Extracting text locally...';
    });
    await _yieldFrame();

    try {
      // Reuse pre-extracted text from file pick if available
      if (_extractedText == null) {
        final data = await compute(PdfExtractionService.extractAll, _fileBytes!);
        _pagesFound = data['pageCount'] as int;
        _extractedText = data['text'] as String;
      }

      if (_extractedText == null || _extractedText!.trim().length < 100) {
        setState(() {
          _error = 'Could not extract readable text from this PDF';
          _step = UploadStep.select;
        });
        return;
      }

      setState(() {
        _step = UploadStep.encrypting;
        _progressMessage = 'Encrypting PDF with AES-256-GCM...';
      });
      await _yieldFrame();

      final sessionKey = EncryptionService.generateKey();
      final encrypted = await compute(
          EncryptionService.encryptAndHash, (_fileBytes!, sessionKey));

      setState(() {
        _step = UploadStep.uploading;
        _progressMessage = 'Uploading candidate profile...';
      });

      final candidate = await ApiService.uploadCandidate(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
        jobId: widget.job.id,
        extractedText: _extractedText!,
        encryptedPdfHash: encrypted['hash']!,
      );

      setState(() => _progressMessage = 'Storing encrypted PDF archive...');

      final keyHint =
          EncryptionService.generateKeyHint(sessionKey, _emailCtrl.text.trim());

      await ApiService.storeEncryptedPdf(
        candidateId: candidate.id,
        encryptedData: encrypted['ciphertext']!,
        iv: encrypted['iv']!,
        authTag: encrypted['auth_tag']!,
        keyHint: keyHint,
      );

      await EncryptionService.storeSessionKey(candidate.id, sessionKey);

      setState(() {
        _step = UploadStep.done;
      });
    } catch (e) {
      setState(() {
        _error = e is ApiException ? e.message : 'Upload failed: ${e.toString()}';
        _step = UploadStep.select;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upload Resume')),
      body: _step == UploadStep.done
          ? _buildSuccess()
          : (_step == UploadStep.extracting ||
                  _step == UploadStep.encrypting ||
                  _step == UploadStep.uploading)
              ? _buildProgress()
              : _buildUploadForm(),
    );
  }

  Widget _buildUploadForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GradientHeader(
            title: 'Add Candidate',
            subtitle: widget.job.title,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.secondary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.secondary.withOpacity(0.2)),
            ),
            child: const Row(children: [
              Icon(Icons.info_outline, color: AppTheme.secondary, size: 16),
              SizedBox(width: 8),
              Expanded(
                  child: Text(
                'Text is extracted on your device. The raw PDF is encrypted before upload â€” we never see it.',
                style: TextStyle(fontSize: 12, color: AppTheme.secondary),
              )),
            ]),
          ),
          const SizedBox(height: 24),

          // â”€â”€ Resume PDF picker â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          const SectionHeader(title: 'Resume PDF'),
          const SizedBox(height: 12),

          GestureDetector(
            onTap: _autoExtracting ? null : _pickFile,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _file != null
                    ? AppTheme.success.withOpacity(0.08)
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _file != null
                      ? AppTheme.success
                      : AppTheme.muted.withOpacity(0.3),
                  width: _file != null ? 2 : 1,
                ),
              ),
              child: _autoExtracting
                  ? const Column(children: [
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                            color: AppTheme.primary, strokeWidth: 2),
                      ),
                      SizedBox(height: 10),
                      Text('Reading resume...',
                          style: TextStyle(color: AppTheme.muted, fontSize: 13)),
                    ])
                  : Column(children: [
                      Icon(
                        _file != null
                            ? Icons.picture_as_pdf
                            : Icons.upload_file_outlined,
                        size: 48,
                        color: _file != null ? AppTheme.success : AppTheme.muted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _file != null
                            ? _file!.name
                            : 'Tap to select PDF resume',
                        style: TextStyle(
                          fontWeight: _file != null
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color:
                              _file != null ? AppTheme.success : AppTheme.muted,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (_file != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${(_fileBytes!.length / 1024).toStringAsFixed(1)} KB'
                          '${_pagesFound > 0 ? ' Â· $_pagesFound pages' : ''}',
                          style: const TextStyle(
                              fontSize: 11, color: AppTheme.muted),
                        ),
                      ] else ...[
                        const SizedBox(height: 4),
                        const Text(
                          'PDF files only Â· Name & email auto-detected',
                          style: TextStyle(fontSize: 11, color: AppTheme.muted),
                        ),
                      ],
                    ]),
            ),
          ),

          if (_file != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: _autoExtracting ? null : _pickFile,
                icon: const Icon(Icons.swap_horiz, size: 16),
                label: const Text('Change file'),
              ),
            ),

          // â”€â”€ Candidate info (auto-filled, editable) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
          if (_file != null) ...[
            const SizedBox(height: 28),
            const SectionHeader(title: 'Candidate Info'),
            const SizedBox(height: 4),
            Text(
              _nameAutoFilled || _emailAutoFilled
                  ? 'Auto-detected from resume â€” edit if needed'
                  : 'Could not auto-detect â€” please enter manually',
              style: TextStyle(
                fontSize: 11,
                color: _nameAutoFilled || _emailAutoFilled
                    ? AppTheme.success
                    : AppTheme.accent,
              ),
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Candidate Full Name',
                prefixIcon: const Icon(Icons.person_outline),
                suffixIcon: _nameAutoFilled
                    ? const Tooltip(
                        message: 'Auto-extracted from PDF',
                        child: Icon(Icons.auto_awesome,
                            size: 16, color: AppTheme.success),
                      )
                    : null,
              ),
              validator: (v) => v!.trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Candidate Email',
                prefixIcon: const Icon(Icons.email_outlined),
                suffixIcon: _emailAutoFilled
                    ? const Tooltip(
                        message: 'Auto-extracted from PDF',
                        child: Icon(Icons.auto_awesome,
                            size: 16, color: AppTheme.success),
                      )
                    : null,
              ),
              validator: (v) =>
                  v!.contains('@') ? null : 'Valid email required',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone (optional)',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
          ],

          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.accent.withOpacity(0.3)),
              ),
              child:
                  Text(_error!, style: const TextStyle(color: AppTheme.accent)),
            ),
          ],

          const SizedBox(height: 32),
          if (_file != null)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _autoExtracting ? null : _processAndUpload,
                icon: const Icon(Icons.lock_outlined, size: 18),
                label: const Text('Encrypt & Upload Resume'),
              ),
            ),
          const SizedBox(height: 40),
        ]),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress() {
    final steps = [
      ('Extracting text', UploadStep.extracting, Icons.text_snippet_outlined),
      ('Encrypting PDF', UploadStep.encrypting, Icons.lock_outlined),
      ('Uploading', UploadStep.uploading, Icons.cloud_upload_outlined),
    ];

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(
            width: 64,
            height: 64,
            child: CircularProgressIndicator(
                color: AppTheme.primary, strokeWidth: 3),
          ),
          const SizedBox(height: 32),
          Text(_progressMessage,
              style: const TextStyle(fontWeight: FontWeight.w600),
              textAlign: TextAlign.center),
          const SizedBox(height: 32),
          ...steps.map((s) {
            final (label, stepEnum, icon) = s;
            final isActive = _step == stepEnum;
            final isDone = _step.index > stepEnum.index;
            final color = isDone
                ? AppTheme.success
                : isActive
                    ? AppTheme.primary
                    : AppTheme.muted;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(isDone ? Icons.check_circle : icon,
                    color: color, size: 20),
                const SizedBox(width: 12),
                Text(label,
                    style: TextStyle(
                        color: color,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.normal)),
              ]),
            );
          }),
          if (_step == UploadStep.extracting && _pagesFound > 0) ...[
            const SizedBox(height: 12),
            Text('$_pagesFound pages found',
                style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
          ],
        ]),
      ),
    );
  }

  Widget _buildSuccess() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: AppTheme.success.withOpacity(0.15),
                shape: BoxShape.circle),
            child: const Icon(Icons.lock, size: 56, color: AppTheme.success),
          ).animate().scale(curve: Curves.elasticOut),
          const SizedBox(height: 24),
          Text('Uploaded Securely!',
              style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 8),
          Text(_nameCtrl.text,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 4),
          const Text(
            'PDF encrypted with AES-256-GCM\nKey stored securely on your device',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted, fontSize: 13),
          ),
          const SizedBox(height: 32),
          Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to Job'),
            ),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _step = UploadStep.select;
                  _file = null;
                  _fileBytes = null;
                  _extractedText = null;
                  _nameCtrl.clear();
                  _emailCtrl.clear();
                  _phoneCtrl.clear();
                  _nameAutoFilled = false;
                  _emailAutoFilled = false;
                  _pagesFound = 0;
                });
              },
              child: const Text('Add Another'),
            ),
          ]),
        ]),
      ),
    );
  }
}

