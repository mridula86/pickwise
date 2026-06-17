# PickWise — Architecture Overview

## E2EE Flow (The Core Security Story)

```
[HR Device — Flutter App]                    [Server — FastAPI]
        │                                           │
  1. HR picks PDF                                   │
        │                                           │
  2. Extract text LOCALLY (syncfusion_flutter_pdf)  │
        │  ← text never leaves device as plaintext  │
  3. Generate AES-256-GCM session key (client-only) │
        │                                           │
  4. Encrypt PDF with key → ciphertext              │
        │                                           │
  5. Upload: extracted text + ciphertext ──────────▶│
        │                                           │  (server never has the key)
        │          ◀── candidate_id ────────────────│
        │                                           │
  6. Store session key in Flutter Secure Storage    │
        │                                           │
  7. Request deep analysis ────────────────────────▶│
                                                    │  6. Claude AI processes text
                                                    │  7. ChromaDB indexes embeddings
                                                    │  8. RAG retrieves context
                                                    │  9. Returns analysis
```

**Key invariant:** The server stores ciphertext + IV only. Decryption keys live in `flutter_secure_storage` on the HR's device — they are never transmitted.

---

## Pipeline Flow

```
PDF Upload
    │
    ▼
[ATS Filter — Layer 1]
Claude analyzes:
- Skill keyword matching (but smarter than pure keyword)
- Experience year detection
- Requirement fulfillment
- Score 0-100, pass threshold = 60
    │
    ├── FILTERED (<60) → flagged, HR notified
    │
    ▼
[RAG Deep Analysis — Layer 2]
ChromaDB vector search retrieves similar candidate patterns
Claude analyzes:
- Career trajectory patterns (growth, pivot, specialization, leadership)
- Experience DEPTH vs. breadth
- Future role readiness score
- Cultural signals
- Unique value proposition
- 5-dimension score card
    │
    ▼
[Interview Plan Generator]
Claude crafts 10-12 personalized questions:
- Probes candidate-specific strengths and gaps
- Behavioral, technical, situational, growth categories
- Includes "what to listen for" guidance
- Flags red areas to probe
    │
    ▼
[Candidate Comparison Engine]
Holistic multi-candidate ranking:
- Goes beyond scores — considers team dynamics, role fit, potential
- Comparison matrix across 5 dimensions
- Clear winner with reasoning
- Not keyword-matched; understands narrative and potential
```

---

## Tech Stack

| Layer | Technology | Why |
|---|---|---|
| Frontend | Flutter | Cross-platform (web + mobile + desktop) |
| State | Provider | Simple, effective for this scale |
| Encryption | AES-256-GCM (pointycastle) | Industry standard E2EE |
| Key Storage | flutter_secure_storage | OS keychain on mobile/desktop |
| PDF Extraction | syncfusion_flutter_pdf | Client-side, before network |
| Backend | FastAPI (Python) | Fast async API, great for AI workloads |
| Auth | JWT (python-jose) | Stateless, scalable |
| AI | Claude (claude-opus-4-8) | Best reasoning for nuanced analysis |
| Vector DB | ChromaDB | Local persistent embeddings for RAG |
| Embeddings | sentence-transformers (all-MiniLM-L6-v2) | Fast, free, runs locally |
| Storage | JSON file DB (demo) → PostgreSQL (prod) | Simple for demo, replace for prod |

---

## Directory Structure

```
pickwise/
├── backend/
│   ├── main.py                    # FastAPI app entry point
│   ├── requirements.txt
│   ├── .env.example               # Config template
│   ├── run.sh                     # Quick start script
│   ├── routers/
│   │   ├── auth.py                # JWT login/register
│   │   ├── jobs.py                # Job CRUD + JD parser
│   │   ├── candidates.py          # Candidate management + encrypted file storage
│   │   └── analysis.py            # ATS, deep analysis, questions, comparison
│   ├── services/
│   │   ├── claude_service.py      # All Claude AI calls
│   │   ├── rag_service.py         # ChromaDB vector indexing + retrieval
│   │   └── storage_service.py     # Encrypted file management
│   ├── models/
│   │   └── schemas.py             # Pydantic request/response models
│   └── utils/
│       ├── auth.py                # JWT helpers
│       ├── config.py              # Settings (pydantic-settings)
│       └── database.py            # JSON DB (replace with PostgreSQL in prod)
│
└── frontend/
    ├── pubspec.yaml               # Flutter dependencies
    └── lib/
        ├── main.dart              # App entry + session restore
        ├── theme/
        │   └── app_theme.dart     # Dark theme, brand colors
        ├── models/
        │   └── models.dart        # All Dart data models
        ├── services/
        │   ├── api_service.dart   # HTTP client, all API calls
        │   ├── auth_provider.dart # ChangeNotifier for auth state
        │   ├── encryption_service.dart  # AES-256-GCM + key management
        │   └── pdf_extraction_service.dart  # Client-side text extraction
        ├── screens/
        │   ├── login_screen.dart         # Login + register
        │   ├── dashboard_screen.dart     # Job listings dashboard
        │   ├── job_creation_screen.dart  # JD parser + job form
        │   ├── job_detail_screen.dart    # Candidates per job
        │   ├── resume_upload_screen.dart # E2EE upload flow
        │   ├── candidate_analysis_screen.dart  # ATS + deep + future tabs
        │   ├── interview_questions_screen.dart  # Personalized questions
        │   └── comparison_screen.dart    # Multi-candidate comparison
        └── widgets/
            └── common_widgets.dart  # ScoreRing, TagChip, AnimatedCard, etc.
```

---

## Production Checklist

- [ ] Replace JSON file DB with PostgreSQL + SQLAlchemy
- [ ] Increase PBKDF2 iterations to 100,000+ for key derivation
- [ ] Add rate limiting (slowapi)
- [ ] Add email verification flow
- [ ] Deploy backend to AWS/GCP/Railway with HTTPS
- [ ] Change `baseUrl` in `api_service.dart` to production URL
- [ ] Set strong `SECRET_KEY` and `ANTHROPIC_API_KEY` in server env
- [ ] Enable Flutter web CSP headers
- [ ] Add audit logging for compliance
