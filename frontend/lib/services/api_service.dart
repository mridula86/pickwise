import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/models.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiService {
  // Change to your backend URL
  static const String baseUrl = 'http://localhost:8000';
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'pickwise_auth_token';

  // ─── Auth Token ─────────────────────────────────────────────────────────────

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  static Future<void> setToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<void> clearToken() => _storage.delete(key: _tokenKey);

  // ─── HTTP Helpers ────────────────────────────────────────────────────────────

  static Future<Map<String, String>> _headers({bool auth = true}) async {
    final h = {'Content-Type': 'application/json'};
    if (auth) {
      final token = await getToken();
      if (token != null) h['Authorization'] = 'Bearer $token';
    }
    return h;
  }

  static Map<String, dynamic> _parseResponse(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return {};
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    String detail = 'Request failed';
    try {
      final body = jsonDecode(res.body);
      detail = body['detail'] ?? detail;
    } catch (_) {}
    throw ApiException(res.statusCode, detail);
  }

  static List<dynamic> _parseListResponse(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as List<dynamic>;
    }
    String detail = 'Request failed';
    try {
      final body = jsonDecode(res.body);
      detail = body['detail'] ?? detail;
    } catch (_) {}
    throw ApiException(res.statusCode, detail);
  }

  // ─── Auth ────────────────────────────────────────────────────────────────────

  static Future<String> login(String email, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: await _headers(auth: false),
      body: jsonEncode({'email': email, 'password': password}),
    );
    final data = _parseResponse(res);
    final token = data['access_token'] as String;
    await setToken(token);
    return token;
  }

  static Future<User> register({
    required String email, required String password,
    required String companyName, required String fullName,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: await _headers(auth: false),
      body: jsonEncode({
        'email': email, 'password': password,
        'company_name': companyName, 'full_name': fullName,
      }),
    );
    return User.fromJson(_parseResponse(res));
  }

  static Future<User> getMe() async {
    final res = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: await _headers(),
    );
    return User.fromJson(_parseResponse(res));
  }

  // ─── Jobs ────────────────────────────────────────────────────────────────────

  static Future<List<Job>> getJobs() async {
    final res = await http.get(
      Uri.parse('$baseUrl/jobs'),
      headers: await _headers(),
    );
    return _parseListResponse(res).map((j) => Job.fromJson(j)).toList();
  }

  static Future<Job> createJob(Map<String, dynamic> jobData) async {
    final res = await http.post(
      Uri.parse('$baseUrl/jobs'),
      headers: await _headers(),
      body: jsonEncode(jobData),
    );
    return Job.fromJson(_parseResponse(res));
  }

  static Future<Map<String, dynamic>> parseJD(String jdText) async {
    final res = await http.post(
      Uri.parse('$baseUrl/jobs/parse-jd'),
      headers: await _headers(),
      body: jsonEncode({'jd_text': jdText}),
    );
    return _parseResponse(res);
  }

  // ─── Candidates ──────────────────────────────────────────────────────────────

  static Future<List<Candidate>> getCandidates(String jobId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/candidates?job_id=$jobId'),
      headers: await _headers(),
    );
    return _parseListResponse(res).map((c) => Candidate.fromJson(c)).toList();
  }

  static Future<Candidate> uploadCandidate({
    required String name, required String email, String? phone,
    required String jobId, required String extractedText,
    required String encryptedPdfHash,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/candidates'),
      headers: await _headers(),
      body: jsonEncode({
        'name': name, 'email': email, 'phone': phone,
        'job_id': jobId, 'extracted_text': extractedText,
        'encrypted_pdf_hash': encryptedPdfHash,
      }),
    );
    return Candidate.fromJson(_parseResponse(res));
  }

  static Future<Map<String, dynamic>> storeEncryptedPdf({
    required String candidateId,
    required String encryptedData,
    required String iv,
    required String authTag,
    required String keyHint,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/candidates/$candidateId/store-encrypted-pdf'),
      headers: await _headers(),
      body: jsonEncode({
        'candidate_id': candidateId,
        'encrypted_data': encryptedData,
        'iv': iv, 'auth_tag': authTag, 'key_hint': keyHint,
      }),
    );
    return _parseResponse(res);
  }

  // ─── Analysis ─────────────────────────────────────────────────────────────────

  static Future<ATSResult> runATS(String candidateId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/analysis/$candidateId/ats'),
      headers: await _headers(),
    );
    return ATSResult.fromJson(_parseResponse(res));
  }

  static Future<ATSResult> getATSResult(String candidateId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/analysis/$candidateId/ats'),
      headers: await _headers(),
    );
    return ATSResult.fromJson(_parseResponse(res));
  }

  static Future<CandidateAnalysis> runDeepAnalysis(String candidateId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/analysis/$candidateId/deep'),
      headers: await _headers(),
    );
    return CandidateAnalysis.fromJson(_parseResponse(res));
  }

  static Future<CandidateAnalysis> getDeepAnalysis(String candidateId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/analysis/$candidateId/deep'),
      headers: await _headers(),
    );
    return CandidateAnalysis.fromJson(_parseResponse(res));
  }

  static Future<InterviewPlan> generateInterviewQuestions(String candidateId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/analysis/$candidateId/interview-questions'),
      headers: await _headers(),
    );
    return InterviewPlan.fromJson(_parseResponse(res));
  }

  static Future<InterviewPlan> getInterviewQuestions(String candidateId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/analysis/$candidateId/interview-questions'),
      headers: await _headers(),
    );
    return InterviewPlan.fromJson(_parseResponse(res));
  }

  static Future<Map<String, dynamic>> runFullPipeline(String candidateId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/analysis/$candidateId/full-pipeline'),
      headers: await _headers(),
    );
    return _parseResponse(res);
  }

  static Future<ComparisonResult> compareCandidates(
      String jobId, List<String> candidateIds) async {
    final res = await http.post(
      Uri.parse('$baseUrl/analysis/job/$jobId/compare'),
      headers: await _headers(),
      body: jsonEncode({'candidate_ids': candidateIds}),
    );
    return ComparisonResult.fromJson(_parseResponse(res));
  }

  static Future<Map<String, dynamic>> getAllAnalyses(String candidateId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/analysis/$candidateId/all'),
      headers: await _headers(),
    );
    return _parseResponse(res);
  }

  static Future<void> deleteCandidate(String candidateId) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/candidates/$candidateId'),
      headers: await _headers(),
    );
    if (res.statusCode != 204) {
      String detail = 'Delete failed';
      try { detail = jsonDecode(res.body)['detail'] ?? detail; } catch (_) {}
      throw ApiException(res.statusCode, detail);
    }
  }

  // ─── Run ATS for all candidates in a job ────────────────────────────────────
  static Future<Map<String, dynamic>> runATSAll(String jobId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/analysis/job/$jobId/ats-all'),
      headers: await _headers(),
    );
    return _parseResponse(res);
  }
}
