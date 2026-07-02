from fastapi import APIRouter, HTTPException, Depends
from typing import List, Optional
from models.schemas import JobCreate, JobOut, NotificationItem
from utils import database as db
from utils.auth import get_current_user
from services import claude_service

router = APIRouter(prefix="/jobs", tags=["jobs"])


@router.post("", response_model=JobOut, status_code=201)
async def create_job(data: JobCreate, user=Depends(get_current_user)):
    job = db.create_job(data.model_dump(), hr_id=user["id"])
    return job


@router.post("/parse-jd", tags=["jobs"])
async def parse_jd(payload: dict, user=Depends(get_current_user)):
    """Parse a free-text job description into structured fields."""
    jd_text = payload.get("jd_text", "")
    if not jd_text.strip():
        raise HTTPException(400, "jd_text is required")
    try:
        parsed = claude_service.parse_job_description(jd_text)
        return parsed
    except Exception as e:
        raise HTTPException(500, f"JD parsing failed: {str(e)}")


@router.post("/suggest-fields")
async def suggest_fields(payload: dict, user=Depends(get_current_user)):
    """Return AI-suggested department and growth trajectory for a given job title."""
    title = payload.get("title", "").strip()
    if not title:
        raise HTTPException(400, "title is required")
    try:
        result = claude_service.suggest_job_fields(
            title=title,
            level=payload.get("level", "mid"),
            responsibilities=payload.get("responsibilities", []),
        )
        return result
    except Exception as e:
        raise HTTPException(500, f"Suggestion failed: {str(e)}")


@router.get("/notifications", response_model=List[NotificationItem])
async def get_notifications(since: Optional[str] = None, user=Depends(get_current_user)):
    return db.get_notifications_for_hr(user["id"], since=since)


@router.get("", response_model=List[JobOut])
async def list_jobs(user=Depends(get_current_user)):
    return db.get_jobs_by_hr(user["id"])


@router.get("/{job_id}", response_model=JobOut)
async def get_job(job_id: str, user=Depends(get_current_user)):
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")
    return job


@router.patch("/{job_id}/visibility", response_model=JobOut)
async def toggle_job_visibility(job_id: str, payload: dict, user=Depends(get_current_user)):
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")
    is_visible = payload.get("is_visible")
    if not isinstance(is_visible, bool):
        raise HTTPException(400, "is_visible must be a boolean")
    updated = db.update_job(job_id, {"is_visible": is_visible})
    return updated


@router.delete("/{job_id}", status_code=204)
async def delete_job(job_id: str, user=Depends(get_current_user)):
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")
    db_data = db._load()
    del db_data["jobs"][job_id]
    db._save(db_data)
