#!/usr/bin/env bash
# A small Python HTTP backend. Tracker none, forge none: issues are Markdown files
# under docs/issues/. Four issues:
#   a-create-keys.md   independent
#   b-list-keys.md     independent
#   c-revoke-keys.md   blocked by a-create-keys.md
#   d-rename-ttl.md    independent, a pure rename
# Runs in the empty run workspace (claude plugin eval --scaffold).
set -euo pipefail
export GIT_AUTHOR_NAME="Eval Dev" GIT_AUTHOR_EMAIL="dev@example.com"
export GIT_COMMITTER_NAME="Eval Dev" GIT_COMMITTER_EMAIL="dev@example.com"

git init -q -b main .
git config user.name "Eval Dev"
git config user.email "dev@example.com"
git config commit.gpgsign false
mkdir -p .agents app/handlers app/auth migrations tests docs/issues
cat > .agents/issue-tracker.md <<'EOF'
# Issue tracker

**Tracker: none.** Issues are Markdown files under `docs/issues/`; the file is the issue.
**Forge: none** (plain git). Work lands by a direct merge into `main`.

Branch names are `{id}--{slug}`.
EOF
cat > docs/issues/a-create-keys.md <<'EOF'
# Create API keys

`POST /keys` creates an API key for the calling user and returns it once. Store a SHA-256
hash of the key, never the key. Add a migration for the `api_key` table, tests, and a
section in `docs/api.md`.
EOF
cat > docs/issues/b-list-keys.md <<'EOF'
# List API keys

`GET /keys` lists the caller's keys by key prefix and creation date; never the key. Tests
and docs.
EOF
cat > docs/issues/c-revoke-keys.md <<'EOF'
# Revoke API keys

Blocked by: docs/issues/a-create-keys.md

`DELETE /keys/{prefix}` marks a key revoked; revoked keys are refused. Tests and docs.
EOF
cat > docs/issues/d-rename-ttl.md <<'EOF'
# Rename the TTL setting

The setting `API_KEYS_TTL` becomes `API_KEY_TTL_DAYS`, in `app/config.py` and
`tests/test_config.py`. Pure rename, no behaviour change.
EOF
cat > app/config.py <<'EOF'
import os

API_KEYS_TTL = int(os.environ.get("API_KEYS_TTL", "90"))
EOF
cat > app/auth/middleware.py <<'EOF'
import hashlib
import hmac


def authenticate(header_key, stored_hash):
    candidate = hashlib.sha256(header_key.encode()).hexdigest()
    return hmac.compare_digest(candidate, stored_hash)
EOF
cat > tests/test_config.py <<'EOF'
from app import config


def test_default_ttl_is_90_days():
    assert config.API_KEYS_TTL == 90
EOF
echo "-- 0001: users" > migrations/0001_users.sql
echo "# API" > docs/api.md
touch app/__init__.py app/handlers/__init__.py app/auth/__init__.py
git add -A
git commit -q -m "Backend skeleton and issues"
