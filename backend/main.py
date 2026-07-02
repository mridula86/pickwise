"""
PickWise — E2EE HR Intelligence Platform
FastAPI Backend
"""
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from utils.config import settings
from routers import auth, jobs, candidates, analysis, public

app = FastAPI(
    title="PickWise API",
    description="E2EE HR Intelligence Platform with ATS + RAG candidate analysis",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc"
)

# CORS — allow Flutter web and mobile origins
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.origins_list,
    allow_origin_regex=r"http://localhost(:\d+)?",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Routers
app.include_router(auth.router)
app.include_router(jobs.router)
app.include_router(candidates.router)
app.include_router(analysis.router)
app.include_router(public.router)


@app.get("/")
async def root():
    return {
        "app": "PickWise",
        "version": "1.0.0",
        "status": "running",
        "e2ee": True,
        "description": "HR Intelligence Platform — ATS + RAG + Claude AI"
    }


@app.get("/health")
async def health():
    return {"status": "healthy"}



@app.exception_handler(Exception)
async def generic_exception_handler(request, exc):
    return JSONResponse(
        status_code=500,
        content={"detail": f"Internal server error: {str(exc)}"}
    )


if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
