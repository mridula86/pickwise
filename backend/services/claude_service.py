"""
AI service — all LLM calls go through here (Groq backend).
"""
import json
import re
from typing import Optional
import json_repair
from groq import Groq
from utils.config import settings

client = Groq(api_key=settings.groq_api_key)
MODEL = "llama-3.3-70b-versatile"


def _call(system: str, user: str, max_tokens: int = 4096) -> str:
    completion = client.chat.completions.create(
        model=MODEL,
        max_tokens=max_tokens,
        messages=[
            {"role": "system", "content": system},
            {"role": "user", "content": user},
        ],
    )
    return completion.choices[0].message.content


def _parse_json(text: str) -> dict:
    """Extract JSON from Claude's response robustly."""
    # Try direct parse
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        pass
    # Try extracting from markdown code block
    match = re.search(r"```(?:json)?\s*(\{[\s\S]*?\})\s*```", text)
    if match:
        try:
            return json.loads(match.group(1))
        except json.JSONDecodeError:
            pass
    # Try finding first { ... } block
    match = re.search(r"\{[\s\S]*\}", text)
    if match:
        try:
            return json.loads(match.group())
        except json.JSONDecodeError:
            pass
    # Models occasionally emit near-JSON (e.g. unescaped quotes inside a
    # string value breaks strict parsing) — repair it as a last resort
    # rather than failing the whole analysis.
    repaired = json_repair.loads(text)
    if isinstance(repaired, dict) and repaired:
        return repaired
    raise ValueError(f"Could not parse JSON from response: {text[:200]}")


# ─── ATS Filtering ──────────────────────────────────────────────────────────

ATS_SYSTEM = """You are an expert ATS (Applicant Tracking System) analyst.
Your job is to perform a first-pass screening of a candidate's resume against a job description.
Be thorough but fair. Look for genuine skill matches, not just keyword matching.
Always return valid JSON."""

def run_ats_filter(resume_text: str, job: dict) -> dict:
    """First-layer ATS filtering. Returns score, pass/fail, and reasoning."""
    required_skills = [s["skill"] for s in job.get("required_skills", []) if s.get("importance") == "required"]
    preferred_skills = [s["skill"] for s in job.get("required_skills", []) if s.get("importance") == "preferred"]

    prompt = f"""Analyze this resume against the job requirements and return a JSON object.

JOB TITLE: {job['title']}
DEPARTMENT: {job.get('department', 'N/A')}
EXPERIENCE REQUIRED: {job.get('min_experience_years', 0)}+ years
REQUIRED SKILLS: {', '.join(required_skills)}
PREFERRED SKILLS: {', '.join(preferred_skills)}
JOB DESCRIPTION: {job['description'][:1500]}

RESUME TEXT:
{resume_text[:3000]}

Return JSON with this exact structure:
{{
  "score": <0-100 float>,
  "passed": <true if score >= 60>,
  "matched_skills": ["<short skill name only, e.g. 'Angular' — no sentences or explanations>"],
  "missing_skills": ["<short skill name only, e.g. 'Figma' — no sentences or explanations>"],
  "experience_match": <true/false>,
  "experience_years_detected": <number or null>,
  "summary": "<2-sentence human-readable summary>",
  "reasoning": "<detailed reasoning for the score>"
}}"""

    text = _call(ATS_SYSTEM, prompt)
    return _parse_json(text)


# ─── Deep RAG Analysis ───────────────────────────────────────────────────────

ANALYSIS_SYSTEM = """You are an expert talent intelligence analyst with deep expertise in:
- Reading career trajectories and growth patterns from resumes
- Understanding hidden signals of potential, adaptability, and leadership
- Predicting future role suitability based on past patterns
- Identifying cultural fit signals and learning velocity

Go BEYOND keywords. Understand the story the candidate's career tells.
Always return valid JSON."""

def run_deep_analysis(resume_text: str, job: dict, retrieved_context: Optional[str] = None) -> dict:
    """Deep RAG-powered candidate analysis."""
    context_section = f"\nADDITIONAL CONTEXT FROM SIMILAR PROFILES:\n{retrieved_context}" if retrieved_context else ""

    prompt = f"""Perform a comprehensive talent analysis of this candidate for the role below.

JOB: {job['title']} at {job.get('department', 'N/A')} department
EXPERIENCE NEEDED: {job.get('min_experience_years', 0)}+ years
LEVEL: {job.get('experience_level', 'mid')}
GROWTH TRAJECTORY: {job.get('growth_trajectory', 'Standard career progression')}
RESPONSIBILITIES: {'; '.join(job.get('responsibilities', [])[:5])}
REQUIRED SKILLS: {', '.join(s['skill'] for s in job.get('required_skills', []))}
{context_section}

FULL RESUME:
{resume_text[:5000]}

Analyze deeply. Return JSON:
{{
  "overall_score": <0-100>,
  "skill_match_score": <0-100>,
  "experience_depth_score": <0-100>,
  "growth_potential_score": <0-100>,
  "culture_fit_score": <0-100>,
  "career_patterns": [
    {{
      "pattern_type": "growth|pivot|specialization|leadership|breadth",
      "description": "<what this pattern means>",
      "evidence": ["<from resume>", "<from resume>"]
    }}
  ],
  "future_readiness": {{
    "score": <0-100>,
    "growth_potential": "<paragraph on their potential>",
    "adaptability_signals": ["<signal 1>", "<signal 2>"],
    "risk_factors": ["<risk 1>"],
    "recommendation": "<clear recommendation>"
  }},
  "strengths": ["<strength 1>", "<strength 2>", "<strength 3>"],
  "gaps": ["<gap 1>", "<gap 2>"],
  "unique_value": "<what makes this candidate uniquely valuable>",
  "executive_summary": "<3-4 sentence executive summary for the hiring decision>"
}}"""

    text = _call(ANALYSIS_SYSTEM, prompt, max_tokens=6000)
    return _parse_json(text)


# ─── Interview Questions ──────────────────────────────────────────────────────

INTERVIEW_SYSTEM = """You are a senior HR strategist who crafts personalized, incisive interview questions.
Questions must be tailored to the SPECIFIC candidate — not generic.
They should probe both strengths and potential gaps revealed in the resume.
Focus on behavioral, situational, and pattern-revealing questions — not trivia.
Always return valid JSON."""

def generate_interview_questions(resume_text: str, job: dict, analysis: dict) -> dict:
    prompt = f"""Generate a personalized interview plan for this specific candidate.

ROLE: {job['title']}
CANDIDATE STRENGTHS: {', '.join(analysis.get('strengths', []))}
CANDIDATE GAPS: {', '.join(analysis.get('gaps', []))}
CAREER PATTERNS: {json.dumps(analysis.get('career_patterns', []), indent=2)}
FUTURE READINESS: {analysis.get('future_readiness', {}).get('recommendation', '')}
RISK FACTORS: {', '.join(analysis.get('future_readiness', {}).get('risk_factors', []))}

RESUME EXCERPT:
{resume_text[:2000]}

Generate 10-12 highly personalized questions. Return JSON:
{{
  "interview_strategy": "<overall approach and focus areas for THIS specific candidate>",
  "red_flags_to_probe": ["<thing to verify>", "<thing to clarify>"],
  "questions": [
    {{
      "category": "technical|behavioral|situational|growth|culture",
      "question": "<the actual question — specific to this candidate>",
      "rationale": "<why this question for THIS person>",
      "what_to_listen_for": ["<signal 1>", "<signal 2>"],
      "follow_up": "<optional follow-up if they give shallow answer>"
    }}
  ]
}}"""

    text = _call(INTERVIEW_SYSTEM, prompt, max_tokens=5000)
    return _parse_json(text)


# ─── Candidate Comparison ────────────────────────────────────────────────────

COMPARE_SYSTEM = """You are a chief talent officer making high-stakes hiring decisions.
Compare candidates HOLISTICALLY. Avoid keyword bias.
Consider: depth vs breadth, growth trajectory, team dynamics, long-term value.
Be decisive with a clear recommendation. Always return valid JSON."""

def compare_candidates(candidates: list[dict], job: dict) -> dict:
    """Compare multiple candidates and rank them."""
    candidates_summary = []
    for i, c in enumerate(candidates):
        analysis = c.get("analysis", {})
        candidates_summary.append({
            "index": i + 1,
            "id": c["id"],
            "name": c["name"],
            "overall_score": analysis.get("overall_score", 0),
            "strengths": analysis.get("strengths", []),
            "gaps": analysis.get("gaps", []),
            "unique_value": analysis.get("unique_value", ""),
            "future_readiness": analysis.get("future_readiness", {}).get("score", 0),
            "career_patterns": [p.get("pattern_type") for p in analysis.get("career_patterns", [])],
            "executive_summary": analysis.get("executive_summary", "")
        })

    prompt = f"""Compare these {len(candidates)} candidates for the role of {job['title']}.

JOB CONTEXT:
- Level: {job.get('experience_level', 'mid')}
- Growth path: {job.get('growth_trajectory', 'standard')}
- Key responsibilities: {'; '.join(job.get('responsibilities', [])[:4])}

CANDIDATES:
{json.dumps(candidates_summary, indent=2)}

Rank them and explain why. Return JSON:
{{
  "candidate_scores": [
    {{
      "candidate_id": "<id>",
      "candidate_name": "<name>",
      "overall_score": <adjusted score 0-100>,
      "rank": <1 = best>,
      "strengths": ["<top 2-3 strengths for THIS role>"],
      "gaps": ["<key gaps>"],
      "verdict": "<one sentence verdict>"
    }}
  ],
  "winner": {{
    "candidate_id": "<id>",
    "candidate_name": "<name>",
    "overall_score": <score>,
    "rank": 1,
    "strengths": [],
    "gaps": [],
    "verdict": "<why they win>"
  }},
  "comparison_matrix": {{
    "technical_depth": {{"<candidate_id>": <0-10>, ...}},
    "growth_potential": {{"<candidate_id>": <0-10>, ...}},
    "adaptability": {{"<candidate_id>": <0-10>, ...}},
    "leadership": {{"<candidate_id>": <0-10>, ...}},
    "culture_fit": {{"<candidate_id>": <0-10>, ...}}
  }},
  "recommendation": "<detailed hiring recommendation>",
  "reasoning": "<why the winner beats the others for THIS specific role>"
}}"""

    text = _call(COMPARE_SYSTEM, prompt, max_tokens=5000)
    return _parse_json(text)


# ─── Candidate Technical Screening Questions ─────────────────────────────────

TECH_SCREENING_SYSTEM = """You are a senior technical interviewer creating a structured MCQ screening quiz for job applicants.
Generate practical, role-specific multiple-choice questions with exactly 4 options each and one correct answer.
Always return valid JSON."""

def generate_technical_screening_questions(job: dict) -> list:
    """Generate 12 MCQ technical screening questions: 2 easy, 4 moderate, 6 hard."""
    skills = [s["skill"] for s in job.get("required_skills", [])
              if s.get("importance") in ("required", "preferred")]

    prompt = f"""Generate exactly 12 multiple-choice technical screening questions for the role below.
Each question must have exactly 4 answer options. Only one option is correct.

ROLE: {job["title"]}
EXPERIENCE LEVEL: {job.get("experience_level", "mid")}
MIN EXPERIENCE: {job.get("min_experience_years", 0)}+ years
KEY SKILLS: {", ".join(skills[:10])}
RESPONSIBILITIES: {"; ".join(job.get("responsibilities", [])[:4])}

Distribution:
- 2 EASY questions  (basic concepts, definitions, common tools)
- 4 MODERATE questions (practical scenarios, trade-offs, implementation)
- 6 HARD questions  (architecture, edge cases, advanced problem solving)

Make the wrong options plausible — not obviously wrong.

Return ONLY a JSON array of exactly 12 objects, no extra text:
[
  {{
    "question": "<the actual question>",
    "difficulty": "easy",
    "skill_area": "<which skill/topic this tests>",
    "options": ["<option A>", "<option B>", "<option C>", "<option D>"],
    "correct_option": <0-3 index of the correct option>
  }},
  ...
]"""

    text = _call(TECH_SCREENING_SYSTEM, prompt, max_tokens=3000)
    for pattern in [
        r"```(?:json)?\s*(\[[\s\S]*?\])\s*```",
        r"(\[[\s\S]*\])",
    ]:
        m = re.search(pattern, text)
        if m:
            try:
                result = json.loads(m.group(1))
                if isinstance(result, list):
                    return result
            except json.JSONDecodeError:
                pass
    try:
        result = json.loads(text)
        if isinstance(result, list):
            return result
    except json.JSONDecodeError:
        pass
    raise ValueError(f"Could not parse questions list from response: {text[:200]}")


# ─── Job Field Suggester ─────────────────────────────────────────────────────

def suggest_job_fields(title: str, level: str, responsibilities: list) -> dict:
    """Infer department, growth trajectory, responsibilities, and required skills from job title + metadata."""
    resp_text = '; '.join(responsibilities[:5]) if responsibilities else 'Not specified'
    prompt = f"""Given this job role, suggest the most appropriate department, a concise growth
trajectory, key responsibilities, and required skills for a job posting.

ROLE TITLE: {title}
EXPERIENCE LEVEL: {level}
RESPONSIBILITIES ALREADY LISTED (do not repeat these, suggest new ones instead): {resp_text}

Return JSON:
{{
  "department": "<concise department name, e.g. Engineering, Product, Design, Marketing, Sales, Finance, HR, Operations, Data, DevOps>",
  "growth_trajectory": "<1-2 sentence description of where this role leads career-wise, what the next step is>",
  "responsibilities": ["<resp 1>", "<resp 2>", "... 5-8 concise, role- and level-appropriate responsibilities>"],
  "required_skills": [
    {{"skill": "<skill>", "importance": "required|preferred|bonus", "min_years": <number or null>}}
  ]
}}
Include 6-10 entries in required_skills, ordered by importance."""
    text = _call(JD_SYSTEM, prompt, max_tokens=900)
    return _parse_json(text)


# ─── JD Parser ───────────────────────────────────────────────────────────────

JD_SYSTEM = """You parse job descriptions into structured data. Always return valid JSON."""

def parse_job_description(jd_text: str) -> dict:
    """Parse free-text JD into structured fields."""
    prompt = f"""Parse this job description into structured JSON.

JD TEXT:
{jd_text[:3000]}

Return JSON:
{{
  "title": "<job title>",
  "department": "<department or null>",
  "experience_level": "junior|mid|senior|lead",
  "min_experience_years": <number>,
  "responsibilities": ["<resp 1>", "<resp 2>", ...],
  "required_skills": [
    {{"skill": "<skill>", "importance": "required|preferred|bonus", "min_years": <number or null>}}
  ],
  "growth_trajectory": "<what this role grows into>",
  "salary_range": "<range or null>",
  "location": "<location or null>"
}}"""

    text = _call(JD_SYSTEM, prompt)
    return _parse_json(text)
