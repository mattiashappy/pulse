# Self-hosting Duolicious (frontend + backend)

This guide gives you a practical path to run your own instance of Duolicious using:

- `duolicious/duolicious-backend`
- `duolicious/duolicious-frontend`
- `duolicious/.github` (optional; mostly community/profile metadata)

## Fast start (clone + build now)

If you want to start immediately, use the bootstrap script in this repository:

```bash
./scripts/bootstrap_duolicious.sh "$HOME/apps"
```

The script will:

- clone (or pull) backend/frontend/.github repos
- start backend via Docker Compose
- run a backend health check (`http://localhost:5000/health`)
- install frontend dependencies and patches
- print the exact env vars + next commands to run the web app

## 0) Important legal and policy notes

- Both Duolicious repos are licensed under **AGPL-3.0**. If you run a modified network service, AGPL requires making source available to users of that service.
- If you are launching publicly, you should add your own Terms of Service, Privacy Policy, moderation policy, and age-gate compliance.
- Dating apps are high-risk for abuse/spam. Plan moderation and anti-abuse operations before launch.

## 1) Provision infrastructure

Recommended minimum for a small pilot:

- 2 vCPU / 4-8 GB RAM Linux VM
- 80-120 GB SSD
- Domain name + DNS control
- Docker + Docker Compose
- HTTPS reverse proxy (Caddy or Nginx + Let's Encrypt)

## 2) Clone repositories

```bash
mkdir -p ~/apps && cd ~/apps

git clone https://github.com/duolicious/duolicious-backend.git
git clone https://github.com/duolicious/duolicious-frontend.git
git clone https://github.com/duolicious/.github.git duolicious-github-meta
```

Notes:

- The backend repo ships a full local stack via Docker Compose.
- The frontend repo can run as web, iOS, or Android; for self-hosted web start with `npm run web`.

## 3) Bring up backend locally first

From the backend repository:

```bash
cd ~/apps/duolicious-backend

docker compose up -d
curl -sf http://localhost:5000/health && echo "backend healthy"
```

Seed users for testing:

```bash
./test/util/create-user.sh alice 30 1 true
./test/util/create-user.sh bob 35 2
```

## 4) Configure frontend to talk to your backend

From the frontend repository:

```bash
cd ~/apps/duolicious-frontend
npm install
npx patch-package
```

Set frontend runtime env vars (from frontend `DEVELOPER.md`) before starting web:

```bash
export DUO_STATUS_URL=http://localhost:8080
export DUO_API_URL=http://localhost:5000
export DUO_CHAT_URL=ws://localhost:5443
export DUO_IMAGES_URL=http://localhost:9090/s3-mock-bucket
export DUO_AUDIO_URL=http://localhost:9090/s3-mock-audio-bucket
npm run web
```

## 5) Can you host this on Heroku + Postgres?

Short answer: **Yes, but only with caveats and likely code/config changes**.

Why:

- Duolicious backend is designed around multiple services (api/chat/cron/postgres/redis/object storage/smtp) and a Docker Compose local stack.
- The backend docs currently reference a Redis hostname that is hardcoded to `redis://redis:6379`, which does not match Heroku Redis URL injection by default.
- Chat runs over WebSocket ports and may need additional routing/procfile setup on Heroku.

### If you still want Heroku

Start by creating a `Procfile` **inside `duolicious-backend`**. A ready-to-edit template is included in this repo at `Procfile.heroku.example`.

```procfile
web: ./scripts/start-api.sh
chat: ./scripts/start-chat.sh
worker: ./scripts/start-cron.sh
release: ./scripts/migrate.sh
```

Replace those commands with the exact startup commands used by backend `api`, `chat`, and `cron` services in `docker-compose.yml`.

Use this architecture:

- **Heroku app** (container or buildpack) for API
- **Heroku app** for Chat (or second dyno process)
- **Heroku Postgres** addon for DB
- **Heroku Key-Value Store (Redis)** addon for Redis
- External object storage (Cloudflare R2 or S3-compatible)
- External SMTP provider (SES, Postmark, etc.)
- Frontend hosted separately (Vercel/Netlify/Cloudflare Pages) pointing to Heroku API/Chat URLs

Checklist for Heroku viability:

1. Add a `Procfile` (or container process types) for `api`, `chat`, and `cron`.
2. Make Redis URL configurable via env var (not hardcoded service hostname).
3. Ensure all required `DUO_*` env vars are set in Heroku config.
4. Verify WebSocket support end-to-end for chat.
5. Run DB migrations during release phase.
6. Configure persistent object storage; do not rely on dyno filesystem.


Redis note:

- Heroku may not expose the legacy Redis addon in all accounts/regions.
- Any hosted Redis-compatible provider is fine (Upstash, Redis Cloud, Aiven, etc.) as long as you set `REDIS_URL` and the backend reads Redis from env instead of a hardcoded hostname.

If you want the path with least friction, a single Docker VM or Fly.io/Render-like container-native deployment is usually easier than Heroku for this codebase.

## 6) Production hardening checklist

Before public launch, do all of these:

- Run backend behind HTTPS reverse proxy
- Restrict direct DB access to private network only
- Configure SMTP provider and transactional email domain auth (SPF/DKIM/DMARC)
- Set up object storage and backups (profile images/audio)
- Configure rate limits and abuse detection
- Add logging + metrics (e.g., Loki/Prometheus/Grafana or hosted equivalent)
- Add uptime checks for `/health`
- Rotate secrets and use `.env` files outside git

## 7) Deploy pattern options

### Option A: Single VM (fastest)

- Docker Compose for backend services
- Frontend served via Node dev server initially; later migrate to production web build serving behind reverse proxy

### Option B: Split services (better reliability)

- API + workers on one host
- Database managed service
- Frontend on CDN/static host
- Object storage + CDN for media

## 8) Ongoing operations

- Back up DB daily (point-in-time recovery if possible)
- Moderate reports and automate takedown workflows
- Monitor login/signup/error rates
- Run regular dependency + image updates
- Keep AGPL source publication process documented

## 9) Quick command recap

```bash
# Backend
cd ~/apps/duolicious-backend
docker compose up -d
curl -sf http://localhost:5000/health && echo OK
./test/util/create-user.sh alice 30 1 true

# Frontend
cd ~/apps/duolicious-frontend
npm install
npx patch-package
npm run web
```

## Source references

- Backend repo: https://github.com/duolicious/duolicious-backend
- Backend developer docs: https://github.com/duolicious/duolicious-backend/blob/main/DEVELOPER.md
- Frontend repo: https://github.com/duolicious/duolicious-frontend
- Frontend developer docs: https://github.com/duolicious/duolicious-frontend/blob/main/DEVELOPER.md
- Org metadata repo: https://github.com/duolicious/.github
