/// PDF Extraction Service
/// Extracts text from PDF locally in Flutter — before any network call.
/// This is the E2EE boundary: text extraction happens on the client.
library;

import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class PdfExtractionService {
  /// Extract full text from a PDF file's bytes
  static String extractText(Uint8List pdfBytes) {
    try {
      final document = PdfDocument(inputBytes: pdfBytes);
      final extractor = PdfTextExtractor(document);
      final text = extractor.extractText();
      document.dispose();
      return _normalize(text.trim());
    } catch (e) {
      throw Exception('Failed to extract text from PDF: $e');
    }
  }

  /// Extract text page by page (useful for large PDFs)
  static List<String> extractTextByPage(Uint8List pdfBytes) {
    try {
      final document = PdfDocument(inputBytes: pdfBytes);
      final extractor = PdfTextExtractor(document);
      final pages = <String>[];
      for (int i = 0; i < document.pages.count; i++) {
        final pageText = extractor.extractText(startPageIndex: i, endPageIndex: i);
        pages.add(_normalize(pageText.trim()));
      }
      document.dispose();
      return pages;
    } catch (e) {
      throw Exception('Failed to extract pages from PDF: $e');
    }
  }

  /// Some PDFs (often resume templates from web/design tools with subset
  /// embedded fonts) trip up the extractor's line-break heuristic so it
  /// emits a newline after *every* character — including a blank line for
  /// each space. Detect that signature and collapse it back into normal
  /// words/sentences.
  static String _normalize(String text) {
    if (text.isEmpty) return text;
    final lines = text.split('\n');
    final nonBlank = lines.where((l) => l.trim().isNotEmpty).toList();
    if (nonBlank.length < 10) return text;

    final singleCharCount =
        nonBlank.where((l) => l.trim().length == 1).length;
    if (singleCharCount / nonBlank.length < 0.6) return text;

    final buffer = StringBuffer();
    for (final line in lines) {
      if (line.trim().isEmpty) {
        buffer.write(' ');
      } else {
        buffer.write(line.trim());
      }
    }
    return buffer.toString().replaceAll(RegExp(r' {2,}'), ' ').trim();
  }

  /// Extract text, page count, and candidate info in a single pass.
  /// Designed to be run via `compute()` so the heavy PDF parsing happens on
  /// a background isolate instead of blocking the UI thread.
  static Map<String, dynamic> extractAll(Uint8List pdfBytes) {
    final document = PdfDocument(inputBytes: pdfBytes);
    try {
      final extractor = PdfTextExtractor(document);
      final text = _normalize(extractor.extractText().trim());
      final info = extractCandidateInfo(text);
      return {
        'text': text,
        'pageCount': document.pages.count,
        'name': info['name'],
        'email': info['email'],
        'phone': info['phone'],
      };
    } finally {
      document.dispose();
    }
  }

  /// Get page count
  static int getPageCount(Uint8List pdfBytes) {
    try {
      final document = PdfDocument(inputBytes: pdfBytes);
      final count = document.pages.count;
      document.dispose();
      return count;
    } catch (e) {
      return 0;
    }
  }

  /// Validate that a file is a valid PDF
  static bool isValidPdf(Uint8List bytes) {
    if (bytes.length < 4) return false;
    return bytes[0] == 0x25 && bytes[1] == 0x50 &&
           bytes[2] == 0x44 && bytes[3] == 0x46;
  }

  /// Extract candidate info (name, email, phone) from resume text
  static Map<String, String?> extractCandidateInfo(String text) {
    return {
      'name': _extractName(text),
      'email': _extractEmail(text),
      'phone': _extractPhone(text),
    };
  }

  static String? _extractEmail(String text) {
    final match = RegExp(
      r'[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}',
    ).firstMatch(text);
    return match?.group(0);
  }

  static String? _extractPhone(String text) {
    final match = RegExp(
      r'[\+]?[\(]?[0-9]{1,3}[\)]?[-\s\.]?[\(]?[0-9]{3}[\)]?[-\s\.]?[0-9]{3}[-\s\.]?[0-9]{4,6}',
    ).firstMatch(text);
    return match?.group(0)?.trim();
  }

  static String? _extractName(String text) {
    final lines = text
        .split(RegExp(r'[\n\r]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && l.length < 60)
        .toList();

    final skipPattern = RegExp(
      r'^(resume|curriculum vitae|cv|profile|contact|summary|objective|'
      r'education|experience|skills|name:|address:|phone:|email:|about|'
      r'linkedin|github|portfolio|references)',
      caseSensitive: false,
    );

    for (final line in lines.take(15)) {
      if (skipPattern.hasMatch(line)) continue;
      // Skip lines containing digits (addresses, phones, years)
      if (RegExp(r'\d').hasMatch(line)) continue;
      // Skip lines with special chars like @, /, |, ·
      if (RegExp(r'[@/|·•,]').hasMatch(line)) continue;

      final words = line.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      if (words.length < 2 || words.length > 4) continue;

      final isNameLike = words.every(
        (w) => RegExp(r"^[A-Za-z][a-zA-Z'\-\.]*$").hasMatch(w) && w.length >= 2,
      );
      if (isNameLike) return line;
    }
    return null;
  }
}
