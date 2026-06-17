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
        return {"users": {}, "jobs": {}, "candidates": {}, "analyses": {}, "encrypted_files": {}}
    with open(DB_PATH, "r") as f:
        return json.load(f)


def _save(data: Dict[str, Any]) -> None:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    with open(DB_PATH, "w") as f:
        json.dump(data, f, indent=2, default=str)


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


# --- Jobs ---

def create_job(job_data: Dict, hr_id: str) -> Dict:
    db = _load()
    job_id = str(uuid.uuid4())
    job = {**job_data, "id": job_id, "hr_id": hr_id,
           "created_at": datetime.utcnow().isoformat(), "candidate_count": 0}
    db["jobs"][job_id] = job
    _save(db)
    return job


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
