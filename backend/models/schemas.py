from pydantic import BaseModel, EmailStr
from typing import Optional, List, Dict, Any
from datetime import datetime
from enum import Enum


class ATSStatus(str, Enum):
    pending = "pending"
    passed = "passed"
    filtered = "filtered"
    analyzing = "analyzing"
    complete = "complete"


class UserCreate(BaseModel):
    email: EmailStr
    password: str
    company_name: str
    full_name: str


class UserLogin(BaseModel):
    email: EmailStr
    password: str


class Token(BaseModel):
    access_token: str
    token_type: str


class TokenData(BaseModel):
    email: Optional[str] = None


class UserOut(BaseModel):
    id: str
    email: str
    company_name: str
    full_name: str
    created_at: datetime


# Job models
class SkillRequirement(BaseModel):
    skill: str
    importance: str  # "required" | "preferred" | "bonus"
    min_years: Optional[int] = None


class JobCreate(BaseModel):
    title: str
    department: str
    description: str  # Free-text JD
    responsibilities: List[str]
    required_skills: List[SkillRequirement]
    experience_level: str  # "junior" | "mid" | "senior" | "lead"
    min_experience_years: int
    growth_trajectory: str  # What the role evolves into
    team_size: Optional[int] = None
    location: Optional[str] = None
    salary_range: Optional[str] = None


class JobOut(JobCreate):
    id: str
    hr_id: str
    created_at: datetime
    candidate_count: int = 0
    is_visible: bool = True


# Candidate models
class CandidateUpload(BaseModel):
    name: str
    email: str
    phone: Optional[str] = None
    job_id: str
    # Text chunks extracted client-side from PDF (E2EE: server never sees raw PDF)
    extracted_text: str
    encrypted_pdf_hash: str  # SHA256 of encrypted PDF for integrity verification


class CandidateOut(BaseModel):
    id: str
    application_number: Optional[str] = None
    name: str
    email: str
    phone: Optional[str] = None
    job_id: str
    job_title: str
    ats_status: ATSStatus
    ats_score: Optional[float] = None
    ats_summary: Optional[str] = None
    analysis_complete: bool = False
    created_at: datetime


# ATS models
class ATSResult(BaseModel):
    candidate_id: str
    score: float  # 0-100
    passed: bool
    matched_skills: List[str]
    missing_skills: List[str]
    experience_match: bool
    summary: str
    reasoning: str


# RAG Analysis models
class CareerPattern(BaseModel):
    pattern_type: str  # "growth", "pivot", "specialization", "leadership"
    description: str
    evidence: List[str]


class FutureReadiness(BaseModel):
    score: float  # 0-100
    growth_potential: str
    adaptability_signals: List[str]
    risk_factors: List[str]
    recommendation: str


class CandidateAnalysis(BaseModel):
    candidate_id: str
    candidate_name: str
    overall_score: float  # 0-100
    skill_match_score: float
    experience_depth_score: float
    growth_potential_score: float
    culture_fit_score: float
    career_patterns: List[CareerPattern]
    future_readiness: FutureReadiness
    strengths: List[str]
    gaps: List[str]
    unique_value: str
    executive_summary: str


class InterviewQuestion(BaseModel):
    category: str  # "technical", "behavioral", "situational", "growth"
    question: str
    rationale: str  # Why this question for this specific candidate
    what_to_listen_for: List[str]
    follow_up: Optional[str] = None


class InterviewPlan(BaseModel):
    candidate_id: str
    candidate_name: str
    job_title: str
    questions: List[InterviewQuestion]
    interview_strategy: str
    red_flags_to_probe: List[str]


# Comparison models
class CandidateScore(BaseModel):
    candidate_id: str
    candidate_name: str
    overall_score: float
    rank: int
    strengths: List[str]
    gaps: List[str]
    verdict: str


class ComparisonResult(BaseModel):
    job_id: str
    job_title: str
    candidate_scores: List[CandidateScore]
    winner: CandidateScore
    comparison_matrix: Dict[str, Dict[str, Any]]  # dimension -> candidate_id -> score
    recommendation: str
    reasoning: str


# Encrypted file upload
class EncryptedFileUpload(BaseModel):
    candidate_id: str
    encrypted_data: str  # base64 encoded AES-256-GCM encrypted PDF
    iv: str             # base64 encoded initialization vector
    auth_tag: str       # base64 encoded GCM auth tag
    key_hint: str       # encrypted key hint (never the actual key)


# ─── Public / Candidate Portal ─────────────────────────────────────────────────

class TechnicalAnswer(BaseModel):
    skill: str
    experience_description: str


class ApplicationCreate(BaseModel):
    job_id: str
    candidate_name: str
    candidate_email: EmailStr
    candidate_phone: Optional[str] = None
    # Work & Pay Expectations
    salary_expectation: str
    work_type_preference: str  # remote | hybrid | onsite
    work_type_reason: Optional[str] = None
    # Work-Life Balance
    wlb_importance: str  # high | medium | low
    preferred_hours: str  # standard | flexible | compressed | part-time
    pto_expectations: str
    # Location
    current_location: str
    willing_to_relocate: bool
    preferred_locations: List[str]
    # Technical experience per skill
    technical_answers: List[TechnicalAnswer]
    # Tech screening score (computed client-side)
    tech_score: Optional[int] = None
    tech_total: Optional[int] = None
    # Joining timeline
    notice_period: str  # immediately | 2_weeks | 1_month | 2_months | 3_months
    earliest_start_date: str
    joining_motivation: str
    # Resume (text extracted client-side)
    extracted_text: str


class ApplicationOut(BaseModel):
    id: str
    application_number: str
    candidate_id: str
    candidate_name: str
    candidate_email: str
    job_id: str
    job_title: str
    status: str
    created_at: datetime
    tech_score: Optional[int] = None
    tech_total: Optional[int] = None


class NotificationItem(BaseModel):
    id: str
    candidate_id: str
    candidate_name: str
    candidate_email: str
    job_id: str
    job_title: str
    tech_score: Optional[int] = None
    tech_total: Optional[int] = None
    created_at: datetime


class PublicJobOut(BaseModel):
    id: str
    title: str
    department: str
    description: str
    responsibilities: List[str]
    required_skills: List[SkillRequirement]
    experience_level: str
    min_experience_years: int
    growth_trajectory: str
    salary_range: Optional[str] = None
    location: Optional[str] = None
    candidate_count: int = 0
    created_at: datetime


class CompanyInfo(BaseModel):
    company_name: str
    total_open_roles: int


class TechScreeningQuestion(BaseModel):
    question: str
    difficulty: str  # easy | moderate | hard
    skill_area: str
    options: List[str] = []
    correct_option: int = 0  # 0-3 index


class TechScreeningOut(BaseModel):
    questions: List[TechScreeningQuestion]


class CandidateLoginRequest(BaseModel):
    email: EmailStr
    password: str


class CandidateRegisterRequest(BaseModel):
    name: str
    email: EmailStr
    password: str


class CandidateProfileOut(BaseModel):
    candidate_id: str
    application_id: Optional[str] = None
    application_number: Optional[str] = None
    name: str
    email: str
    job_title: Optional[str] = None
    status: Optional[str] = None
