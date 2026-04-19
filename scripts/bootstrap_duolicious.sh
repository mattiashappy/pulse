#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   ./scripts/bootstrap_duolicious.sh [target_dir]
# Example:
#   ./scripts/bootstrap_duolicious.sh "$HOME/apps"

TARGET_DIR="${1:-$HOME/apps}"
BACKEND_REPO="https://github.com/duolicious/duolicious-backend.git"
FRONTEND_REPO="https://github.com/duolicious/duolicious-frontend.git"
ORG_META_REPO="https://github.com/duolicious/.github.git"

log() {
  printf '\n[%s] %s\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" "$*"
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Missing required command: $1" >&2
    exit 1
  }
}

clone_or_pull() {
  local repo_url="$1"
  local dir_name="$2"

  if [[ -d "$dir_name/.git" ]]; then
    log "Updating $dir_name"
    git -C "$dir_name" pull --ff-only
  else
    log "Cloning $repo_url into $dir_name"
    git clone "$repo_url" "$dir_name"
  fi
}

log "Checking prerequisites"
require_cmd git
require_cmd docker
require_cmd npm

mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

clone_or_pull "$BACKEND_REPO" "duolicious-backend"
clone_or_pull "$FRONTEND_REPO" "duolicious-frontend"
clone_or_pull "$ORG_META_REPO" "duolicious-github-meta"

log "Starting backend stack"
docker compose -f duolicious-backend/docker-compose.yml up -d

log "Waiting briefly before health check"
sleep 3
if curl -fsS http://localhost:5000/health >/dev/null 2>&1; then
  log "Backend health check passed"
else
  log "Backend health check failed. Check: docker compose -f duolicious-backend/docker-compose.yml logs"
fi

log "Installing frontend dependencies"
cd "$TARGET_DIR/duolicious-frontend"
npm install
npx patch-package

cat <<'ENV_HINT'

Next steps:
1) Set frontend env vars in your shell:
   export DUO_STATUS_URL=http://localhost:8080
   export DUO_API_URL=http://localhost:5000
   export DUO_CHAT_URL=ws://localhost:5443
   export DUO_IMAGES_URL=http://localhost:9090/s3-mock-bucket
   export DUO_AUDIO_URL=http://localhost:9090/s3-mock-audio-bucket

2) Start frontend web app:
   npm run web

3) (Optional) Seed demo users from backend repo:
   cd ~/apps/duolicious-backend
   ./test/util/create-user.sh alice 30 1 true
   ./test/util/create-user.sh bob 35 2
ENV_HINT

log "Bootstrap completed"
