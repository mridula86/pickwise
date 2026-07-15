from fastapi import APIRouter, HTTPException, Depends, BackgroundTasks
from fastapi.responses import Response
from typing import List
from models.schemas import CandidateUpload, CandidateOut, EncryptedFileUpload
from utils import database as db
from utils.auth import get_current_user
from services import rag_service, storage_service

router = APIRouter(prefix="/candidates", tags=["candidates"])


@router.post("", response_model=CandidateOut, status_code=201)
async def upload_candidate(
    data: CandidateUpload, background_tasks: BackgroundTasks,
    user=Depends(get_current_user),
):
    """
    Upload candidate with client-extracted text.
    E2EE: The Flutter app extracts text from the PDF locally before sending.
    Raw PDF is never sent in plaintext to the server.
    """
    job = db.get_job(data.job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")

    candidate_data = data.model_dump()
    candidate_data["job_title"] = job["title"]
    candidate = db.create_candidate(candidate_data, hr_id=user["id"])
    if candidate is None:
        raise HTTPException(409, "A candidate with this email already exists for this job")

    # Embedding the resume is CPU-bound and can take a while, especially on
    # the first call after startup — run it after the response is sent so
    # the client isn't left waiting on it.
    background_tasks.add_task(
        rag_service.index_candidate,
        candidate_id=candidate["id"],
        job_id=data.job_id,
        text_chunks=rag_service.chunk_text(data.extracted_text),
        metadata={"candidate_name": data.name, "job_title": job["title"]},
    )

    return candidate


@router.post("/{candidate_id}/store-encrypted-pdf")
async def store_encrypted_pdf(
    candidate_id: str,
    payload: EncryptedFileUpload,
    user=Depends(get_current_user)
):
    """
    Store the encrypted PDF blob.
    Server stores ciphertext only — decryption key stays on client.
    """
    candidate = db.get_candidate(candidate_id)
    if not candidate or candidate["hr_id"] != user["id"]:
        raise HTTPException(404, "Candidate not found")

    result = storage_service.store_encrypted_pdf(
        candidate_id=candidate_id,
        encrypted_data_b64=payload.encrypted_data,
        iv_b64=payload.iv,
        auth_tag_b64=payload.auth_tag,
        key_hint=payload.key_hint
    )
    return result


@router.get("/{candidate_id}/encrypted-pdf-meta")
async def get_encrypted_pdf_meta(candidate_id: str, user=Depends(get_current_user)):
    """Get the IV and auth tag so client can decrypt their own file."""
    candidate = db.get_candidate(candidate_id)
    if not candidate or candidate["hr_id"] != user["id"]:
        raise HTTPException(404, "Candidate not found")

    meta = storage_service.get_encrypted_pdf_meta(candidate_id)
    if not meta:
        raise HTTPException(404, "No encrypted PDF stored for this candidate")
    return meta


@router.get("/{candidate_id}/download-encrypted-pdf")
async def download_encrypted_pdf(candidate_id: str, user=Depends(get_current_user)):
    """Download encrypted PDF blob — client decrypts locally."""
    candidate = db.get_candidate(candidate_id)
    if not candidate or candidate["hr_id"] != user["id"]:
        raise HTTPException(404, "Candidate not found")

    blob = storage_service.get_encrypted_pdf_bytes(candidate_id)
    if not blob:
        raise HTTPException(404, "Encrypted PDF not found")

    return Response(content=blob, media_type="application/octet-stream",
                    headers={"Content-Disposition": f"attachment; filename={candidate_id}.enc"})


@router.get("", response_model=List[CandidateOut])
async def list_candidates(job_id: str, user=Depends(get_current_user)):
    return db.get_candidates_by_job(job_id, user["id"])


@router.get("/{candidate_id}", response_model=CandidateOut)
async def get_candidate(candidate_id: str, user=Depends(get_current_user)):
    candidate = db.get_candidate(candidate_id)
    if not candidate or candidate["hr_id"] != user["id"]:
        raise HTTPException(404, "Candidate not found")
    return candidate


@router.get("/{candidate_id}/application")
async def get_candidate_application(candidate_id: str, user=Depends(get_current_user)):
    candidate = db.get_candidate(candidate_id)
    if not candidate or candidate["hr_id"] != user["id"]:
        raise HTTPException(404, "Candidate not found")
    application = db.get_application_by_candidate(candidate_id)
    if not application:
        raise HTTPException(404, "No application found for this candidate")
    # Merge resume text from candidate record so HR can view it in one call
    return {
        **application,
        "extracted_text": candidate.get("extracted_text", ""),
        "candidate_phone": candidate.get("phone") or application.get("candidate_phone"),
    }


@router.delete("/{candidate_id}", status_code=204)
async def delete_candidate(candidate_id: str, user=Depends(get_current_user)):
    candidate = db.get_candidate(candidate_id)
    if not candidate or candidate["hr_id"] != user["id"]:
        raise HTTPException(404, "Candidate not found")
    rag_service.delete_candidate_vectors(candidate_id, candidate["job_id"])
    db_data = db._load()
    del db_data["candidates"][candidate_id]
    db._save(db_data)
    db.update_job_candidate_count(candidate["job_id"])
