from fastapi import APIRouter, HTTPException, Depends
from typing import List
from models.schemas import JobCreate, JobOut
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


@router.get("", response_model=List[JobOut])
async def list_jobs(user=Depends(get_current_user)):
    return db.get_jobs_by_hr(user["id"])


@router.get("/{job_id}", response_model=JobOut)
async def get_job(job_id: str, user=Depends(get_current_user)):
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")
    return job


@router.delete("/{job_id}", status_code=204)
async def delete_job(job_id: str, user=Depends(get_current_user)):
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")
    db_data = db._load()
    del db_data["jobs"][job_id]
    db._save(db_data)
