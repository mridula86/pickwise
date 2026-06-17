// ─── Auth ─────────────────────────────────────────────────────────────────────

class User {
  final String id;
  final String email;
  final String companyName;
  final String fullName;

  User({required this.id, required this.email,
        required this.companyName, required this.fullName});

  factory User.fromJson(Map<String, dynamic> j) => User(
    id: j['id'], email: j['email'],
    companyName: j['company_name'], fullName: j['full_name'],
  );
}


// ─── Job ──────────────────────────────────────────────────────────────────────

class SkillRequirement {
  final String skill;
  final String importance; // required | preferred | bonus
  final int? minYears;

  SkillRequirement({required this.skill, required this.importance, this.minYears});

  factory SkillRequirement.fromJson(Map<String, dynamic> j) => SkillRequirement(
    skill: j['skill'] ?? '',
    importance: j['importance'] ?? 'preferred',
    minYears: j['min_years'],
  );

  Map<String, dynamic> toJson() => {
    'skill': skill, 'importance': importance, 'min_years': minYears,
  };
}

class Job {
  final String id;
  final String title;
  final String department;
  final String description;
  final List<String> responsibilities;
  final List<SkillRequirement> requiredSkills;
  final String experienceLevel;
  final int minExperienceYears;
  final String growthTrajectory;
  final String? salaryRange;
  final String? location;
  final int candidateCount;
  final DateTime createdAt;

  Job({
    required this.id, required this.title, required this.department,
    required this.description, required this.responsibilities,
    required this.requiredSkills, required this.experienceLevel,
    required this.minExperienceYears, required this.growthTrajectory,
    this.salaryRange, this.location, this.candidateCount = 0,
    required this.createdAt,
  });

  factory Job.fromJson(Map<String, dynamic> j) => Job(
    id: j['id'] ?? '',
    title: j['title'] ?? '',
    department: j['department'] ?? '',
    description: j['description'] ?? '',
    responsibilities: List<String>.from(j['responsibilities'] ?? []),
    requiredSkills: (j['required_skills'] as List? ?? [])
        .map((s) => SkillRequirement.fromJson(s)).toList(),
    experienceLevel: j['experience_level'] ?? 'mid',
    minExperienceYears: j['min_experience_years'] ?? 0,
    growthTrajectory: j['growth_trajectory'] ?? '',
    salaryRange: j['salary_range'],
    location: j['location'],
    candidateCount: j['candidate_count'] ?? 0,
    createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
  );
}


// ─── Candidate ────────────────────────────────────────────────────────────────

enum ATSStatus { pending, passed, filtered, analyzing, complete }

ATSStatus atsStatusFromString(String s) =>
    ATSStatus.values.firstWhere((e) => e.name == s, orElse: () => ATSStatus.pending);

class Candidate {
  final String id;
  final String name;
  final String email;
  final String? phone;
  final String jobId;
  final String jobTitle;
  ATSStatus atsStatus;
  double? atsScore;
  String? atsSummary;
  bool analysisComplete;
  final DateTime createdAt;

  Candidate({
    required this.id, required this.name, required this.email,
    this.phone, required this.jobId, required this.jobTitle,
    this.atsStatus = ATSStatus.pending, this.atsScore,
    this.atsSummary, this.analysisComplete = false, required this.createdAt,
  });

  factory Candidate.fromJson(Map<String, dynamic> j) => Candidate(
    id: j['id'] ?? '',
    name: j['name'] ?? '',
    email: j['email'] ?? '',
    phone: j['phone'],
    jobId: j['job_id'] ?? '',
    jobTitle: j['job_title'] ?? '',
    atsStatus: atsStatusFromString(j['ats_status'] ?? 'pending'),
    atsScore: j['ats_score']?.toDouble(),
    atsSummary: j['ats_summary'],
    analysisComplete: j['analysis_complete'] ?? false,
    createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
  );
}


// ─── ATS Result ───────────────────────────────────────────────────────────────

class ATSResult {
  final double score;
  final bool passed;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final bool experienceMatch;
  final int? experienceYearsDetected;
  final String summary;
  final String reasoning;

  ATSResult({
    required this.score, required this.passed,
    required this.matchedSkills, required this.missingSkills,
    required this.experienceMatch, this.experienceYearsDetected,
    required this.summary, required this.reasoning,
  });

  factory ATSResult.fromJson(Map<String, dynamic> j) => ATSResult(
    score: (j['score'] ?? 0).toDouble(),
    passed: j['passed'] ?? false,
    matchedSkills: List<String>.from(j['matched_skills'] ?? []),
    missingSkills: List<String>.from(j['missing_skills'] ?? []),
    experienceMatch: j['experience_match'] ?? false,
    experienceYearsDetected: j['experience_years_detected'],
    summary: j['summary'] ?? '',
    reasoning: j['reasoning'] ?? '',
  );
}


// ─── Career Pattern ───────────────────────────────────────────────────────────

class CareerPattern {
  final String patternType;
  final String description;
  final List<String> evidence;

  CareerPattern({required this.patternType, required this.description,
                 required this.evidence});

  factory CareerPattern.fromJson(Map<String, dynamic> j) => CareerPattern(
    patternType: j['pattern_type'] ?? '',
    description: j['description'] ?? '',
    evidence: List<String>.from(j['evidence'] ?? []),
  );
}


// ─── Future Readiness ─────────────────────────────────────────────────────────

class FutureReadiness {
  final double score;
  final String growthPotential;
  final List<String> adaptabilitySignals;
  final List<String> riskFactors;
  final String recommendation;

  FutureReadiness({
    required this.score, required this.growthPotential,
    required this.adaptabilitySignals, required this.riskFactors,
    required this.recommendation,
  });

  factory FutureReadiness.fromJson(Map<String, dynamic> j) => FutureReadiness(
    score: (j['score'] ?? 0).toDouble(),
    growthPotential: j['growth_potential'] ?? '',
    adaptabilitySignals: List<String>.from(j['adaptability_signals'] ?? []),
    riskFactors: List<String>.from(j['risk_factors'] ?? []),
    recommendation: j['recommendation'] ?? '',
  );
}


// ─── Deep Analysis ────────────────────────────────────────────────────────────

class CandidateAnalysis {
  final String candidateId;
  final double overallScore;
  final double skillMatchScore;
  final double experienceDepthScore;
  final double growthPotentialScore;
  final double cultureFitScore;
  final List<CareerPattern> careerPatterns;
  final FutureReadiness futureReadiness;
  final List<String> strengths;
  final List<String> gaps;
  final String uniqueValue;
  final String executiveSummary;

  CandidateAnalysis({
    required this.candidateId, required this.overallScore,
    required this.skillMatchScore, required this.experienceDepthScore,
    required this.growthPotentialScore, required this.cultureFitScore,
    required this.careerPatterns, required this.futureReadiness,
    required this.strengths, required this.gaps,
    required this.uniqueValue, required this.executiveSummary,
  });

  factory CandidateAnalysis.fromJson(Map<String, dynamic> j) => CandidateAnalysis(
    candidateId: j['candidate_id'] ?? '',
    overallScore: (j['overall_score'] ?? 0).toDouble(),
    skillMatchScore: (j['skill_match_score'] ?? 0).toDouble(),
    experienceDepthScore: (j['experience_depth_score'] ?? 0).toDouble(),
    growthPotentialScore: (j['growth_potential_score'] ?? 0).toDouble(),
    cultureFitScore: (j['culture_fit_score'] ?? 0).toDouble(),
    careerPatterns: (j['career_patterns'] as List? ?? [])
        .map((p) => CareerPattern.fromJson(p)).toList(),
    futureReadiness: FutureReadiness.fromJson(j['future_readiness'] ?? {}),
    strengths: List<String>.from(j['strengths'] ?? []),
    gaps: List<String>.from(j['gaps'] ?? []),
    uniqueValue: j['unique_value'] ?? '',
    executiveSummary: j['executive_summary'] ?? '',
  );
}


// ─── Interview Question ───────────────────────────────────────────────────────

class InterviewQuestion {
  final String category;
  final String question;
  final String rationale;
  final List<String> whatToListenFor;
  final String? followUp;

  InterviewQuestion({
    required this.category, required this.question, required this.rationale,
    required this.whatToListenFor, this.followUp,
  });

  factory InterviewQuestion.fromJson(Map<String, dynamic> j) => InterviewQuestion(
    category: j['category'] ?? 'behavioral',
    question: j['question'] ?? '',
    rationale: j['rationale'] ?? '',
    whatToListenFor: List<String>.from(j['what_to_listen_for'] ?? []),
    followUp: j['follow_up'],
  );
}

class InterviewPlan {
  final String interviewStrategy;
  final List<String> redFlagsToProbe;
  final List<InterviewQuestion> questions;

  InterviewPlan({required this.interviewStrategy,
                 required this.redFlagsToProbe, required this.questions});

  factory InterviewPlan.fromJson(Map<String, dynamic> j) => InterviewPlan(
    interviewStrategy: j['interview_strategy'] ?? '',
    redFlagsToProbe: List<String>.from(j['red_flags_to_probe'] ?? []),
    questions: (j['questions'] as List? ?? [])
        .map((q) => InterviewQuestion.fromJson(q)).toList(),
  );
}


// ─── Comparison ───────────────────────────────────────────────────────────────

class CandidateScore {
  final String candidateId;
  final String candidateName;
  final double overallScore;
  final int rank;
  final List<String> strengths;
  final List<String> gaps;
  final String verdict;

  CandidateScore({
    required this.candidateId, required this.candidateName,
    required this.overallScore, required this.rank,
    required this.strengths, required this.gaps, required this.verdict,
  });

  factory CandidateScore.fromJson(Map<String, dynamic> j) => CandidateScore(
    candidateId: j['candidate_id'] ?? '',
    candidateName: j['candidate_name'] ?? '',
    overallScore: (j['overall_score'] ?? 0).toDouble(),
    rank: j['rank'] ?? 0,
    strengths: List<String>.from(j['strengths'] ?? []),
    gaps: List<String>.from(j['gaps'] ?? []),
    verdict: j['verdict'] ?? '',
  );
}

class ComparisonResult {
  final List<CandidateScore> candidateScores;
  final CandidateScore winner;
  final Map<String, dynamic> comparisonMatrix;
  final String recommendation;
  final String reasoning;

  ComparisonResult({
    required this.candidateScores, required this.winner,
    required this.comparisonMatrix, required this.recommendation,
    required this.reasoning,
  });

  factory ComparisonResult.fromJson(Map<String, dynamic> j) => ComparisonResult(
    candidateScores: (j['candidate_scores'] as List? ?? [])
        .map((s) => CandidateScore.fromJson(s)).toList(),
    winner: CandidateScore.fromJson(j['winner'] ?? {}),
    comparisonMatrix: Map<String, dynamic>.from(j['comparison_matrix'] ?? {}),
    recommendation: j['recommendation'] ?? '',
    reasoning: j['reasoning'] ?? '',
  );
}
