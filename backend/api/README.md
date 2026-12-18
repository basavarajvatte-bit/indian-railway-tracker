# FastAPI fallback backend

Same contract as the Cloudflare Worker, for the day the Worker's daily cap or
10 ms CPU budget becomes binding.

Render's free web service gives 750 instance hours a month, but it **spins down
after 15 minutes without traffic and takes about a minute to wake**. That is
acceptable for a pilot and not for a released app, which is why the Worker is
primary.

```bash
cd backend/api
python -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Endpoints mirror the Worker: `/v1/health`, `/v1/sources`, `/v1/live/{train}`,
`/v1/board/{station}`, `POST /v1/pnr`. With no `PROVIDER_KEY` set, data endpoints
return `503 provider_not_configured` in the same envelope, so the app behaves
identically against either backend.
