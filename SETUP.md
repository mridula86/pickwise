# PickWise — Setup Guide

## Prerequisites
- Python 3.11+
- Flutter 3.22+ (`flutter --version`)
- Anthropic API key → https://console.anthropic.com

---

## 1. Backend Setup

```bash
cd pickwise/backend

# Copy config
cp .env.example .env

# Edit .env — add your API key:
#   ANTHROPIC_API_KEY=sk-ant-...
#   SECRET_KEY=<any random 32+ char string>

# Install + run
./run.sh
```

API runs at **http://localhost:8000**
Interactive docs at **http://localhost:8000/docs**

---

## 2. Flutter Frontend Setup

```bash
cd pickwise/frontend

# Install Flutter packages
flutter pub get

# Run on web (easiest for testing)
flutter run -d chrome

# Or run on macOS desktop
flutter run -d macos

# Or run on iOS simulator
flutter run -d "iPhone 15"
```

> **Note:** The app connects to `http://localhost:8000` by default.
> Change `baseUrl` in `lib/services/api_service.dart` if your backend is elsewhere.

---

## 3. First Steps

1. Open the app → **Create Account** (company name, email, password)
2. Click **New Role** → paste a job description → Claude parses it automatically
3. Open a role → **Upload Resume** → pick a PDF
   - Text is extracted on your device
   - PDF is encrypted with AES-256-GCM before upload
4. Back on the job → **Run ATS** to filter candidates
5. Open a passing candidate → **Run Full Analysis Pipeline**
6. View: ATS results → Deep analysis → Future readiness
7. Tap the quiz icon → get personalized interview questions
8. Select 2+ candidates on job page → **Compare** them

---

## Key Files to Customize

| File | What to change |
|---|---|
| `backend/.env` | API key, JWT secret, CORS origins |
| `frontend/lib/services/api_service.dart` | `baseUrl` for production |
| `backend/services/claude_service.py` | `MODEL` constant to switch Claude version |
| `backend/utils/database.py` | Replace with PostgreSQL for production |

---

## E2EE — How It Works

1. When you upload a resume, Flutter reads the PDF bytes locally
2. Text is extracted with `syncfusion_flutter_pdf` — never transmitted
3. The original PDF is encrypted with a randomly generated AES-256-GCM key
4. That key is stored in `flutter_secure_storage` (device keychain) — **never sent to server**
5. Only the encrypted PDF (ciphertext) + extracted text are sent to the backend
6. The server runs AI analysis on the extracted text (in-memory only)
7. The encrypted PDF is stored for archiving; only you can decrypt it

**Result:** If the server is breached, attackers get only ciphertext — useless without your device's key.
