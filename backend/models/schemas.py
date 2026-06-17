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
