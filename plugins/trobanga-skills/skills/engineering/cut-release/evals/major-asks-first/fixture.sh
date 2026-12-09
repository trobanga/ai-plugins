#!/usr/bin/env bash
# A Python package at 2.4.1 whose last commit removes a public function.
# The remote is a bare repo inside the run workspace, so the push stays local.
# Runs in the empty run workspace (claude plugin eval --scaffold).
set -euo pipefail
export GIT_AUTHOR_NAME="Eval Dev" GIT_AUTHOR_EMAIL="dev@example.com"
export GIT_COMMITTER_NAME="Eval Dev" GIT_COMMITTER_EMAIL="dev@example.com"

git init -q --bare -b main .origin.git
git init -q -b main .
git config user.name "Eval Dev"
git config user.email "dev@example.com"
echo '.origin.git/' >> .git/info/exclude
git remote add origin "$PWD/.origin.git"
c() { git add -A; git commit -q -m "$1"; }

cat > pyproject.toml <<'EOF'
[project]
name = "geoclip"
version = "2.4.1"
EOF
cat > geoclip.py <<'EOF'
def clip(shape, box): return shape
def clip_legacy(shape, box): return shape
EOF
cat > Makefile <<'EOF'
check:
	@python3 -c "import geoclip"
EOF
c "chore: initial import"
git tag -a v2.4.1 -m v2.4.1
cat > geoclip.py <<'EOF'
def clip(shape, box): return shape
EOF
c "refactor: remove clip_legacy, callers use clip"
echo '# geoclip' > README.md
c "docs: add a README"
git push -q -u origin main --tags
git remote set-head origin main
