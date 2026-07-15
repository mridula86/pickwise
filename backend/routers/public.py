from fastapi import APIRouter, HTTPException
from typing import List
from models.schemas import (
    PublicJobOut, ApplicationCreate, ApplicationOut, CompanyInfo,
    TechScreeningOut, TechScreeningQuestion,
    CandidateLoginRequest, CandidateRegisterRequest, CandidateProfileOut,
)
from utils import database as db
from utils.auth import hash_password, verify_password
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


def _profile_from_email(account_id: str, name: str, email: str) -> CandidateProfileOut:
    apps = db.get_applications_by_email(email)
    if apps:
        app = sorted(apps, key=lambda a: a.get("created_at", ""), reverse=True)[0]
        return CandidateProfileOut(
            candidate_id=app["candidate_id"],
            application_id=app["id"],
            application_number=app.get("application_number"),
            name=app["candidate_name"],
            email=app["candidate_email"],
            job_title=app["job_title"],
            status=app.get("status", "submitted"),
        )
    return CandidateProfileOut(candidate_id=account_id, name=name, email=email)


@router.post("/candidate-register", response_model=CandidateProfileOut, status_code=201)
async def candidate_register(data: CandidateRegisterRequest):
    account = db.create_candidate_account(
        data.name, data.email, hash_password(data.password)
    )
    if not account:
        raise HTTPException(
            status_code=409,
            detail="An account with this email already exists. Please sign in.",
        )
    return _profile_from_email(account["id"], account["name"], account["email"])


@router.post("/candidate-login", response_model=CandidateProfileOut)
async def candidate_login(data: CandidateLoginRequest):
    account = db.get_candidate_account_by_email(data.email)
    if account:
        if not verify_password(data.password, account["hashed_password"]):
            raise HTTPException(status_code=401, detail="Invalid email or password.")
        return _profile_from_email(account["id"], account["name"], account["email"])

    # No account yet: candidates who applied before password-based accounts
    # existed have no stored password. Provision one from this first sign-in
    # so "sign in with the email you applied with" keeps working.
    apps = db.get_applications_by_email(data.email)
    if not apps:
        raise HTTPException(status_code=401, detail="Invalid email or password.")
    latest = sorted(apps, key=lambda a: a.get("created_at", ""), reverse=True)[0]
    account = db.create_candidate_account(
        latest["candidate_name"], data.email, hash_password(data.password)
    )
    return _profile_from_email(account["id"], account["name"], account["email"])


@router.post("/jobs/{job_id}/technical-questions", response_model=TechScreeningOut)
async def get_technical_questions(job_id: str):
    job = db.get_job(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    raw = claude_service.generate_technical_screening_questions(job)
    questions = [TechScreeningQuestion(**q) for q in raw[:12]]
    return TechScreeningOut(questions=questions)


