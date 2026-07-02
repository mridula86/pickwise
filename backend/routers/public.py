from fastapi import APIRouter, HTTPException
from typing import List
from models.schemas import (
    PublicJobOut, ApplicationCreate, ApplicationOut, CompanyInfo,
    TechScreeningOut, TechScreeningQuestion,
    CandidateLoginRequest, CandidateProfileOut,
)
from utils import database as db
from services import claude_service

router = APIRouter(prefix="/public", tags=["public"])


@router.get("/company", response_model=CompanyInfo)
async def get_company():
    return db.get_company_info()


@router.get("/jobs", response_model=List[PublicJobOut])
async def list_jobs():
    return db.get_public_jobs()


@router.get("/jobs/{job_id}", response_model=PublicJobOut)
async def get_job(job_id: str):
    job = db.get_job(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    return job


@router.post("/apply", response_model=ApplicationOut, status_code=201)
async def submit_application(data: ApplicationCreate):
    app = db.create_application(data.job_id, data.dict())
    if not app:
        raise HTTPException(
            status_code=409,
            detail="You have already applied for this position with that email.",
        )
    return app


@router.post("/candidate-login", response_model=CandidateProfileOut)
async def candidate_login(data: CandidateLoginRequest):
    apps = db.get_applications_by_email(data.email)
    if not apps:
        raise HTTPException(
            status_code=404,
            detail="No application found for this email address.",
        )
    # Return the most recent application
    app = sorted(apps, key=lambda a: a.get("created_at", ""), reverse=True)[0]
    return CandidateProfileOut(
        candidate_id=app["candidate_id"],
        application_id=app["id"],
        name=app["candidate_name"],
        email=app["candidate_email"],
        job_title=app["job_title"],
        status=app.get("status", "submitted"),
    )


@router.post("/jobs/{job_id}/technical-questions", response_model=TechScreeningOut)
async def get_technical_questions(job_id: str):
    job = db.get_job(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    raw = claude_service.generate_technical_screening_questions(job)
    questions = [TechScreeningQuestion(**q) for q in raw[:12]]
    return TechScreeningOut(questions=questions)


