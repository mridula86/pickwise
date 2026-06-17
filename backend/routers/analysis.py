"""
Analysis router — ATS filtering, RAG analysis, interview questions, comparison.
"""
from fastapi import APIRouter, HTTPException, Depends, BackgroundTasks
from utils import database as db
from utils.auth import get_current_user
from services import claude_service, rag_service

router = APIRouter(prefix="/analysis", tags=["analysis"])


def _get_candidate_and_job(candidate_id: str, user_id: str):
    candidate = db.get_candidate(candidate_id)
    if not candidate or candidate["hr_id"] != user_id:
        raise HTTPException(404, "Candidate not found")
    job = db.get_job(candidate["job_id"])
    if not job:
        raise HTTPException(404, "Job not found")
    return candidate, job


# ─── ATS Filter ──────────────────────────────────────────────────────────────

@router.post("/{candidate_id}/ats")
async def run_ats(candidate_id: str, user=Depends(get_current_user)):
    """Run ATS first-pass filtering on a candidate."""
    candidate, job = _get_candidate_and_job(candidate_id, user["id"])

    db.update_candidate(candidate_id, {"ats_status": "analyzing"})
    try:
        result = claude_service.run_ats_filter(candidate["extracted_text"], job)
        status = "passed" if result.get("passed") else "filtered"
        db.update_candidate(candidate_id, {
            "ats_status": status,
            "ats_score": result.get("score"),
            "ats_summary": result.get("summary")
        })
        db.save_analysis(candidate_id, "ats", result)
        return result
    except Exception as e:
        db.update_candidate(candidate_id, {"ats_status": "pending"})
        raise HTTPException(500, f"ATS analysis failed: {str(e)}")


@router.get("/{candidate_id}/ats")
async def get_ats_result(candidate_id: str, user=Depends(get_current_user)):
    candidate, _ = _get_candidate_and_job(candidate_id, user["id"])
    result = db.get_analysis(candidate_id, "ats")
    if not result:
        raise HTTPException(404, "ATS analysis not run yet")
    return result


# ─── Batch ATS for a Job ──────────────────────────────────────────────────────

@router.post("/job/{job_id}/ats-all")
async def run_ats_all(job_id: str, background_tasks: BackgroundTasks, user=Depends(get_current_user)):
    """Run ATS on all pending candidates for a job (async)."""
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")

    candidates = db.get_candidates_by_job(job_id, user["id"])
    pending = [c for c in candidates if c["ats_status"] == "pending"]

    async def _run_all():
        for c in pending:
            try:
                result = claude_service.run_ats_filter(c["extracted_text"], job)
                status = "passed" if result.get("passed") else "filtered"
                db.update_candidate(c["id"], {
                    "ats_status": status,
                    "ats_score": result.get("score"),
                    "ats_summary": result.get("summary")
                })
                db.save_analysis(c["id"], "ats", result)
            except Exception:
                pass

    background_tasks.add_task(_run_all)
    return {"message": f"ATS analysis started for {len(pending)} candidates", "total": len(pending)}


# ─── Deep Analysis ───────────────────────────────────────────────────────────

@router.post("/{candidate_id}/deep")
async def run_deep_analysis(candidate_id: str, user=Depends(get_current_user)):
    """Run deep RAG-powered analysis. Requires ATS to have passed."""
    candidate, job = _get_candidate_and_job(candidate_id, user["id"])

    if candidate["ats_status"] not in ("passed", "complete"):
        raise HTTPException(400, "Candidate must pass ATS before deep analysis")

    # Retrieve similar candidate context from ChromaDB
    context = rag_service.retrieve_similar_context(
        query_text=candidate["extracted_text"][:500],
        job_id=candidate["job_id"],
        exclude_candidate_id=candidate_id
    )

    try:
        result = claude_service.run_deep_analysis(candidate["extracted_text"], job, context)
        db.update_candidate(candidate_id, {
            "analysis_complete": True,
            "ats_status": "complete"
        })
        db.save_analysis(candidate_id, "deep", result)
        return result
    except Exception as e:
        raise HTTPException(500, f"Deep analysis failed: {str(e)}")


@router.get("/{candidate_id}/deep")
async def get_deep_analysis(candidate_id: str, user=Depends(get_current_user)):
    candidate, _ = _get_candidate_and_job(candidate_id, user["id"])
    result = db.get_analysis(candidate_id, "deep")
    if not result:
        raise HTTPException(404, "Deep analysis not run yet")
    return result


# ─── Interview Questions ──────────────────────────────────────────────────────

@router.post("/{candidate_id}/interview-questions")
async def generate_questions(candidate_id: str, user=Depends(get_current_user)):
    """Generate personalized interview questions based on deep analysis."""
    candidate, job = _get_candidate_and_job(candidate_id, user["id"])
    analysis = db.get_analysis(candidate_id, "deep")
    if not analysis:
        raise HTTPException(400, "Run deep analysis first")

    try:
        result = claude_service.generate_interview_questions(
            candidate["extracted_text"], job, analysis
        )
        db.save_analysis(candidate_id, "interview_questions", result)
        return result
    except Exception as e:
        raise HTTPException(500, f"Question generation failed: {str(e)}")


@router.get("/{candidate_id}/interview-questions")
async def get_interview_questions(candidate_id: str, user=Depends(get_current_user)):
    candidate, _ = _get_candidate_and_job(candidate_id, user["id"])
    result = db.get_analysis(candidate_id, "interview_questions")
    if not result:
        raise HTTPException(404, "Interview questions not generated yet")
    return result


# ─── Candidate Comparison ────────────────────────────────────────────────────

@router.post("/job/{job_id}/compare")
async def compare_candidates(job_id: str, payload: dict, user=Depends(get_current_user)):
    """
    Compare multiple candidates for a job.
    payload: {"candidate_ids": ["id1", "id2", ...]}
    """
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")

    candidate_ids = payload.get("candidate_ids", [])
    if len(candidate_ids) < 2:
        raise HTTPException(400, "At least 2 candidates required for comparison")

    candidates_with_analysis = []
    for cid in candidate_ids:
        c = db.get_candidate(cid)
        if not c or c["hr_id"] != user["id"]:
            raise HTTPException(404, f"Candidate {cid} not found")
        analysis = db.get_analysis(cid, "deep")
        if not analysis:
            raise HTTPException(400, f"Candidate {c['name']} has no deep analysis yet")
        candidates_with_analysis.append({**c, "analysis": analysis})

    try:
        result = claude_service.compare_candidates(candidates_with_analysis, job)
        db.save_analysis(f"comparison_{job_id}", "comparison", {
            **result, "candidate_ids": candidate_ids
        })
        return result
    except Exception as e:
        raise HTTPException(500, f"Comparison failed: {str(e)}")


@router.get("/job/{job_id}/compare")
async def get_comparison(job_id: str, user=Depends(get_current_user)):
    job = db.get_job(job_id)
    if not job or job["hr_id"] != user["id"]:
        raise HTTPException(404, "Job not found")
    result = db.get_analysis(f"comparison_{job_id}", "comparison")
    if not result:
        raise HTTPException(404, "No comparison run yet for this job")
    return result


# ─── Full Pipeline ────────────────────────────────────────────────────────────

@router.post("/{candidate_id}/full-pipeline")
async def run_full_pipeline(candidate_id: str, user=Depends(get_current_user)):
    """
    Run ATS → Deep Analysis → Interview Questions in one call.
    Returns all results.
    """
    candidate, job = _get_candidate_and_job(candidate_id, user["id"])

    results = {}

    try:
        # Step 1: ATS
        ats = claude_service.run_ats_filter(candidate["extracted_text"], job)
        ats_status = "passed" if ats.get("passed") else "filtered"
        db.update_candidate(candidate_id, {
            "ats_status": ats_status,
            "ats_score": ats.get("score"),
            "ats_summary": ats.get("summary")
        })
        db.save_analysis(candidate_id, "ats", ats)
        results["ats"] = ats

        if not ats.get("passed"):
            return results

        # Step 2: Deep Analysis
        context = rag_service.retrieve_similar_context(
            candidate["extracted_text"][:500], candidate["job_id"], candidate_id
        )
        deep = claude_service.run_deep_analysis(candidate["extracted_text"], job, context)
        db.update_candidate(candidate_id, {"analysis_complete": True, "ats_status": "complete"})
        db.save_analysis(candidate_id, "deep", deep)
        results["deep"] = deep

        # Step 3: Interview Questions
        questions = claude_service.generate_interview_questions(candidate["extracted_text"], job, deep)
        db.save_analysis(candidate_id, "interview_questions", questions)
        results["interview_questions"] = questions

        return results
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(500, f"Pipeline failed: {str(e)}")


# ─── All Analyses for Candidate ──────────────────────────────────────────────

@router.get("/{candidate_id}/all")
async def get_all_analyses(candidate_id: str, user=Depends(get_current_user)):
    candidate, _ = _get_candidate_and_job(candidate_id, user["id"])
    return db.get_all_analyses(candidate_id)
