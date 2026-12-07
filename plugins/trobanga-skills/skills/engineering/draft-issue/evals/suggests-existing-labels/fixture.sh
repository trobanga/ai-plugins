#!/usr/bin/env bash
# Tracker `none`: issues are Markdown files under .agents/issues/, and three of
# them already carry labels. Nothing is fetched. Runs in the empty run
# workspace (claude plugin eval --scaffold).
set -euo pipefail
export GIT_AUTHOR_NAME="Eval Dev" GIT_AUTHOR_EMAIL="dev@example.com"
export GIT_COMMITTER_NAME="Eval Dev" GIT_COMMITTER_EMAIL="dev@example.com"

git init -q -b main .
git config user.name "Eval Dev"
git config user.email "dev@example.com"
mkdir -p .agents/issues importer exporter
cat > .agents/issue-tracker.md <<'EOF'
# Issue tracker

Issues live in this repo as Markdown files under `.agents/issues/` (tracker **none**).
There is no forge: plain git.

Branch names are `{id}--{slug}`. No deviations.
EOF
issue() {
  cat > ".agents/issues/$1.md" <<EOF
# ${1%%--*} — $2

**Status:** open
**Labels:** $3
**Parent:** none
**Blocked by:** None — can start immediately

$4
EOF
}
issue 001--export-drops-quoted-cells "Export drops quoted cells" "bug, area:export" "Rows with quoted cells are missing from the export."
issue 002--import-from-xlsx "Import from XLSX" "enhancement, area:import" "Accept .xlsx files in the importer."
issue 003--document-the-import-format "Document the import format" "docs, area:import" "Describe the columns the importer accepts."
echo 'def parse_date(s): return s' > importer/dates.py
echo 'def export_rows(rows): return rows' > exporter/csv_export.py
git add -A
git commit -q -m "Initial commit"
