# QuickBill – Vehicle Billing & Fleet Management

Production-ready mobile & backend platform for vehicle owners, taxi operators, travel agencies, and fleet managers.

## Architecture

- **Frontend (`lib/`)**: Flutter (Dart), Material 3 (Light & Dark), Clean Architecture, Riverpod, SQLite (`sqflite`) as primary local database, local app documents storage for PDFs, `pdf` + `printing` + `share_plus`, `fl_chart`, `dio`, `connectivity_plus`, `archive`, and `supabase_flutter`.
- **Backend (`backend/`)**: Python 3.12+ FastAPI, Uvicorn, Pydantic v2, SQLAlchemy 2.0, Alembic, PyJWT (Supabase JWT verification), `zipfile` archive creation & integrity verification, `slowapi` rate limiting, and Supabase Python SDK.
- **Cloud (`backend/supabase/migrations/001_initial_schema.sql`)**: Supabase Authentication, Supabase PostgreSQL with Row Level Security (RLS), and private Supabase Storage buckets (`quickbill-pdfs`, `quickbill-archives`).

## Local Setup

### 1. Backend (FastAPI)

```bash
cd backend
cp .env.example .env
# Edit .env with your SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY, SUPABASE_JWT_SECRET, and DATABASE_URL

python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# Run Alembic migrations
alembic upgrade head

# Start FastAPI server (Swagger UI at http://127.0.0.1:8000/docs)
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Run backend tests:

```bash
cd backend
.venv/bin/pytest -v
```

### 2. Supabase Database & Storage

Execute `backend/supabase/migrations/001_initial_schema.sql` in the Supabase SQL Editor to create all 9 tables, indexes, constraints, RLS policies, and private storage buckets.

### 3. Flutter Mobile App

```bash
flutter pub get
flutter analyze
flutter test

# Run with Supabase + FastAPI backend configured:
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```
