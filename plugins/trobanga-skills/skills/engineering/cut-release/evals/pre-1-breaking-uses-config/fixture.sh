#!/usr/bin/env bash
# An Elixir-like project at 0.7.2 with a breaking commit and an .agents/release.md that fixes the commit message.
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

mkdir -p .agents lib
cat > mix.exs <<'EOF'
defmodule Slides.MixProject do
  use Mix.Project
  def project, do: [app: :slides, version: "0.7.2"]
end
EOF
cat > .agents/release.md <<'EOF'
# Release

The version is in `mix.exs`. Tags are `v<version>`.

The gate is `./check.sh`.

Use the message `chore(release): bump to <version>` exactly, without the tag prefix.
CI runs the browser suite only for a commit whose message starts with
`chore(release): bump to `.
EOF
printf '#!/bin/sh\necho gates ok\n' > check.sh
chmod +x check.sh
echo 'defmodule Slides do def title(d), do: d.title end' > lib/slides.ex
c "chore: initial import"
git tag -a v0.7.2 -m v0.7.2
git commit -q --allow-empty -m "chore(release): v0.7.2 notes"
echo 'defmodule Slides do def heading(d), do: d.heading end' > lib/slides.ex
c "feat(api)!: rename the JSON field title to heading"
git push -q -u origin main --tags
git remote set-head origin main
