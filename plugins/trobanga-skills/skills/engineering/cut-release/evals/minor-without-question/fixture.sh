#!/usr/bin/env bash
# A Node package at 1.2.3 with one fix and one feature since the tag v1.2.3.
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

cat > package.json <<'EOF'
{
  "name": "csvtool",
  "version": "1.2.3",
  "private": true,
  "scripts": { "test": "node test.js" }
}
EOF
echo 'console.log("ok")' > test.js
cat > AGENTS.md <<'EOF'
# csvtool
Run `npm test` before each release.
EOF
echo 'module.exports = (s) => s.split(",");' > index.js
c "chore: initial import"
git tag -a v1.2.3 -m v1.2.3
echo 'module.exports = (s) => s.trim().split(",");' > index.js
c "fix(parse): trim the line before the split"
echo 'module.exports.toJson = (rows) => JSON.stringify(rows);' > export.js
c "feat(export): add a JSON export"
git push -q -u origin main --tags
git remote set-head origin main
