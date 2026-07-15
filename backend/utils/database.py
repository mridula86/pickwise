"""
Simple JSON-based persistent storage.
In production, replace with PostgreSQL + SQLAlchemy.
"""
import json
import uuid
from pathlib import Path
from datetime import datetime
from typing import Optional, List, Dict, Any
from utils.config import settings

DB_PATH = Path(settings.storage_dir) / "db.json"


def _load() -> Dict[str, Any]:
    if not DB_PATH.exists():
        return {
            "users": {}, "jobs": {}, "candidates": {}, "analyses": {},
            "encrypted_files": {}, "applications": {}, "candidate_accounts": {},
            "next_application_seq": 0,
        }
    with open(DB_PATH, "r") as f:
        data = json.load(f)
    data.setdefault("applications", {})
    data.setdefault("candidate_accounts", {})
    data.setdefault("next_application_seq", 0)
    return data


def _save(data: Dict[str, Any]) -> None:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    with open(DB_PATH, "w") as f:
        json.dump(data, f, indent=2, default=str)


_STOPWORDS = {"a", "an", "the", "of", "and", "or", "for", "to", "in", "on", "at"}


def _role_code(job_title: str) -> str:
    """Short, human-readable code derived from a job title, e.g. 'Senior Software Engineer' -> 'SSE'."""
    words = [w for w in job_title.split() if w.lower() not in _STOPWORDS]
    letters = "".join(w[0] for w in words if w[0].isalnum()).upper()
    return letters[:4] or "ROLE"


def _generate_application_number(job_title: str, db: Dict[str, Any]) -> str:
    """Short, unique, role-derived reference (e.g. 'SSE-0007'). Mutates db's counter in place."""
    db["next_application_seq"] += 1
    return f"{_role_code(job_title)}-{db['next_application_seq']:04d}"


# --- Users ---

def create_user(email: str, hashed_password: str, company_name: str, full_name: str) -> Dict:
    db = _load()
    if any(u["email"] == email for u in db["users"].values()):
        return None
    user_id = str(uuid.uuid4())
    user = {
        "id": user_id, "email": email, "hashed_password": hashed_password,
        "company_name": company_name, "full_name": full_name,
        "created_at": datetime.utcnow().isoformat()
    }
    db["users"][user_id] = user
    _save(db)
    return user


def get_user_by_email(email: str) -> Optional[Dict]:
    db = _load()
    return next((u for u in db["users"].values() if u["email"] == email), None)


def get_user_by_id(user_id: str) -> Optional[Dict]:
    db = _load()
    return db["users"].get(user_id)


def has_any_user() -> bool:
    db = _load()
    return len(db["users"]) > 0


# --- Jobs ---

def create_job(job_data: Dict, hr_id: str) -> Dict:
    db = _load()
    job_id = str(uuid.uuid4())
    job = {**job_data, "id": job_id, "hr_id": hr_id,
           "created_at": datetime.utcnow().isoformat(), "candidate_count": 0,
           "is_visible": True}
    db["jobs"][job_id] = job
    _save(db)
    return job


def update_job(job_id: str, updates: Dict) -> Optional[Dict]:
    db = _load()
    if job_id not in db["jobs"]:
        return None
    db["jobs"][job_id].update(updates)
    _save(db)
    return db["jobs"][job_id]


def get_jobs_by_hr(hr_id: str) -> List[Dict]:
    db = _load()
    return [j for j in db["jobs"].values() if j["hr_id"] == hr_id]


def get_job(job_id: str) -> Optional[Dict]:
    db = _load()
    return db["jobs"].get(job_id)


def update_job_candidate_count(job_id: str) -> None:
    db = _load()
    if job_id in db["jobs"]:
        count = sum(1 for c in db["candidates"].values() if c["job_id"] == job_id)
        db["jobs"][job_id]["candidate_count"] = count
        _save(db)


# --- Candidates ---

def create_candidate(data: Dict, hr_id: str) -> Optional[Dict]:
    db = _load()
    # Prevent duplicate: same email already uploaded for this job
    if any(
        c["email"].lower() == data["email"].lower() and c["job_id"] == data["job_id"]
        for c in db["candidates"].values()
    ):
        return None
    candidate_id = str(uuid.uuid4())
    candidate = {
        **data, "id": candidate_id, "hr_id": hr_id,
        "application_number": _generate_application_number(data.get("job_title", ""), db),
        "ats_status": "pending", "ats_score": None, "ats_summary": None,
        "analysis_complete": False, "created_at": datetime.utcnow().isoformat()
    }
    db["candidates"][candidate_id] = candidate
    _save(db)
    update_job_candidate_count(data["job_id"])
    return candidate


def get_candidates_by_job(job_id: str, hr_id: str) -> List[Dict]:
    db = _load()
    return [c for c in db["candidates"].values()
            if c["job_id"] == job_id and c["hr_id"] == hr_id]


def get_candidate(candidate_id: str) -> Optional[Dict]:
    db = _load()
    return db["candidates"].get(candidate_id)


def update_candidate(candidate_id: str, updates: Dict) -> Optional[Dict]:
    db = _load()
    if candidate_id not in db["candidates"]:
        return None
    db["candidates"][candidate_id].update(updates)
    _save(db)
    return db["candidates"][candidate_id]


# --- Analyses ---

def save_analysis(candidate_id: str, analysis_type: str, data: Dict) -> None:
    db = _load()
    if candidate_id not in db["analyses"]:
        db["analyses"][candidate_id] = {}
    db["analyses"][candidate_id][analysis_type] = {
        **data, "created_at": datetime.utcnow().isoformat()
    }
    _save(db)


def get_analysis(candidate_id: str, analysis_type: str) -> Optional[Dict]:
    db = _load()
    return db["analyses"].get(candidate_id, {}).get(analysis_type)


def get_all_analyses(candidate_id: str) -> Dict:
    db = _load()
    return db["analyses"].get(candidate_id, {})


# --- Encrypted Files ---

def store_encrypted_file_meta(candidate_id: str, meta: Dict) -> None:
    db = _load()
    db["encrypted_files"][candidate_id] = {
        **meta, "stored_at": datetime.utcnow().isoformat()
    }
    _save(db)


def get_encrypted_file_meta(candidate_id: str) -> Optional[Dict]:
    db = _load()
    return db["encrypted_files"].get(candidate_id)


# --- Public / Candidate Portal ---

def get_public_jobs() -> List[Dict]:
    db = _load()
    return [j for j in db["jobs"].values() if j.get("is_visible", True)]


def get_company_info() -> Dict:
    db = _load()
    # Use the earliest-registered user to guarantee a stable company name.
    users = sorted(db["users"].values(), key=lambda u: u.get("created_at", ""))
    company_name = users[0]["company_name"] if users else "Our Company"
    return {
        "company_name": company_name,
        "total_open_roles": sum(1 for j in db["jobs"].values() if j.get("is_visible", True)),
    }


def create_application(job_id: str, app_data: Dict) -> Optional[Dict]:
    db = _load()
    job = db["jobs"].get(job_id)
    if not job:
        return None
    # Prevent duplicate application for same email + job
    if any(
        a["candidate_email"].lower() == app_data["candidate_email"].lower()
        and a["job_id"] == job_id
        for a in db["applications"].values()
    ):
        return None
    app_id = str(uuid.uuid4())
    candidate_id = str(uuid.uuid4())
    application_number = _generate_application_number(job["title"], db)
    candidate = {
        "id": candidate_id, "hr_id": job["hr_id"],
        "name": app_data["candidate_name"], "email": app_data["candidate_email"],
        "phone": app_data.get("candidate_phone"),
        "job_id": job_id, "job_title": job["title"],
        "extracted_text": app_data.get("extracted_text", ""),
        "encrypted_pdf_hash": "",
        "ats_status": "pending", "ats_score": None, "ats_summary": None,
        "analysis_complete": False, "application_id": app_id,
        "application_number": application_number,
        "created_at": datetime.utcnow().isoformat(),
    }
    db["candidates"][candidate_id] = candidate
    # Normalise technical_answers to plain dicts (in case Pydantic models sneak through)
    tech = [
        t if isinstance(t, dict) else t.dict()
        for t in app_data.get("technical_answers", [])
    ]
    application = {
        "id": app_id, "application_number": application_number, "candidate_id": candidate_id,
        "job_id": job_id, "job_title": job["title"],
        "candidate_name": app_data["candidate_name"],
        "candidate_email": app_data["candidate_email"],
        "candidate_phone": app_data.get("candidate_phone"),
        "salary_expectation": app_data.get("salary_expectation", ""),
        "work_type_preference": app_data.get("work_type_preference", ""),
        "work_type_reason": app_data.get("work_type_reason", ""),
        "wlb_importance": app_data.get("wlb_importance", ""),
        "preferred_hours": app_data.get("preferred_hours", ""),
        "pto_expectations": app_data.get("pto_expectations", ""),
        "current_location": app_data.get("current_location", ""),
        "willing_to_relocate": app_data.get("willing_to_relocate", False),
        "preferred_locations": app_data.get("preferred_locations", []),
        "technical_answers": tech,
        "tech_score": app_data.get("tech_score"),
        "tech_total": app_data.get("tech_total"),
        "notice_period": app_data.get("notice_period", ""),
        "earliest_start_date": app_data.get("earliest_start_date", ""),
        "joining_motivation": app_data.get("joining_motivation", ""),
        "status": "submitted",
        "created_at": datetime.utcnow().isoformat(),
    }
    db["applications"][app_id] = application
    _save(db)
    update_job_candidate_count(job_id)
    return application


def get_notifications_for_hr(hr_id: str, since: Optional[str] = None) -> List[Dict]:
    db = _load()
    hr_job_ids = {jid for jid, j in db["jobs"].items() if j["hr_id"] == hr_id}
    apps = [a for a in db["applications"].values() if a.get("job_id") in hr_job_ids]
    if since:
        apps = [a for a in apps if a.get("created_at", "") > since]
    apps.sort(key=lambda a: a.get("created_at", ""), reverse=True)
    return [
        {
            "id": a["id"],
            "candidate_id": a["candidate_id"],
            "candidate_name": a["candidate_name"],
            "candidate_email": a["candidate_email"],
            "job_id": a["job_id"],
            "job_title": a["job_title"],
            "tech_score": a.get("tech_score"),
            "tech_total": a.get("tech_total"),
            "created_at": a["created_at"],
        }
        for a in apps[:50]
    ]


def get_application(app_id: str) -> Optional[Dict]:
    db = _load()
    return db["applications"].get(app_id)


def get_application_by_candidate(candidate_id: str) -> Optional[Dict]:
    db = _load()
    return next(
        (a for a in db["applications"].values() if a.get("candidate_id") == candidate_id),
        None,
    )


def get_applications_by_job(job_id: str) -> List[Dict]:
    db = _load()
    return [a for a in db["applications"].values() if a["job_id"] == job_id]


def get_applications_by_email(email: str) -> List[Dict]:
    db = _load()
    return [
        a for a in db["applications"].values()
        if a.get("candidate_email", "").lower() == email.lower()
    ]


# --- Candidate Accounts ---

def create_candidate_account(name: str, email: str, hashed_password: str) -> Optional[Dict]:
    db = _load()
    if any(a["email"].lower() == email.lower() for a in db["candidate_accounts"].values()):
        return None
    account_id = str(uuid.uuid4())
    account = {
        "id": account_id, "name": name, "email": email,
        "hashed_password": hashed_password,
        "created_at": datetime.utcnow().isoformat(),
    }
    db["candidate_accounts"][account_id] = account
    _save(db)
    return account


def get_candidate_account_by_email(email: str) -> Optional[Dict]:
    db = _load()
    return next(
        (a for a in db["candidate_accounts"].values() if a["email"].lower() == email.lower()),
        None,
    )
