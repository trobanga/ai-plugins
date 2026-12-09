---
name: cut-release
description: Cuts a release — chooses the next semantic version from the commits since the last tag, runs the quality gates, bumps the version, commits, creates an annotated tag and pushes both. Asks only before a major release that the commits imply. Use when the user asks to cut, tag or ship a release.
argument-hint: "[version | major | minor | patch]"
---

`${CLAUDE_SKILL_DIR}` stands for the directory of this file. If the harness does not expand it, replace it with the absolute path of that directory.

# Cut a release

Choose the version, run the gates, bump the version, commit, tag, push. The result is one
release commit and one annotated tag, both on the remote default branch.

`$ARGUMENTS` is optional. It holds an explicit version (`1.4.0`) or a bump level (`major`,
`minor`, `patch`). If it is empty, step 2 calculates the version.

## Rules

- The user's request to cut a release is the authorization for the whole run. Do not ask
  for approval of a patch or a minor version. Ask only in the one case that step 2 names.
- Tag the release commit itself, not the commit after it.
- Never move or delete a tag that is on the remote. If a pushed version is wrong, cut the
  next version.
- Stop at each failed check and report it. A failed gate never becomes a tag.

## Project facts

A project can write its release facts in `.agents/release.local.md` (untracked) or
`.agents/release.md` (tracked). Read the first file that exists. Its statements win over
each detection in the steps below. [`references/release-config.md`](references/release-config.md)
lists what the file can hold and gives an example; read it when you write or extend such a
file.

Where no file answers a fact, detect it as each step says, and state each detected fact in
one line of the report.

## Steps

### 1. Check the preconditions

```bash
git fetch --tags origin
git status -sb
git ls-remote --tags --refs origin
git log -5 --format='%h %s%n%b'
```

Find the default branch with `git symbolic-ref --short refs/remotes/origin/HEAD`. If
`origin/HEAD` is not set, use `git ls-remote --symref origin HEAD`.

Stop and report if one of these is true:

- The current branch is not the default branch.
- A tracked file is modified or staged. Untracked files are correct; leave them alone.
- The branch is behind or ahead of the remote branch. Behind: the release misses commits.
  Ahead: the push sends commits that no CI saw. The user pushes or pulls first.

Find these facts:

- **Tag prefix.** Copy it from the existing tags (`v1.2.0` → `v`; `1.2.0` → none). With no
  tag, use `v`.
- **Base version.** The highest semantic version among the tags on the remote. Use
  `git ls-remote`, not `git describe`: `describe` gives the nearest tag, which is not
  always the highest. With no tag, the version in the version file is the release: skip
  steps 2 and 4, and tag `HEAD` in step 5 with all commits as the range.
- **Version file.** The manifest that holds the version: `mix.exs`, `Cargo.toml`,
  `package.json`, `pyproject.toml`, `gradle.properties`, `*.csproj`, a `VERSION` file, or a
  plugin manifest. Search for the base version to find each file that holds it:
  `rg -n --fixed-strings '<base>' -g '!{deps,node_modules,target,_build,vendor}/**'`.
  Some projects have no version file (Go modules). Then the tag is the only record.
- **Sign-off.** If the recent commits carry `Signed-off-by:`, commit with `--signoff`.

Compare the version file with the base version:

- **File equal to base, or below base.** Normal. Earlier releases did not always bump the
  file. Count from the base.
- **File above base, and no tag has the file version.** A past run bumped the file and
  did not tag it, or a person changed the file. Find the commit that set the file version
  (`git log -S '<file version>' --oneline -- <file>`). Stop and report both versions and that
  commit. Propose the remedy: tag that commit as the file version with step 5, push only the
  tag, then run this skill again for the commits after it.

Done when each stop condition is checked and each fact above has a value.

### 2. Choose the version

If `$ARGUMENTS` names a version or a level, use it. Apply a level to the base version. Do not
ask: the user named the version.

If not, read every commit since the base:

```bash
git log --format='%h %s%n%b' <prefix><base>..HEAD
```

If the range is empty, stop: there is nothing to release.

Give each commit one class. Use the highest class of all commits:

1. **Breaking.** A `!` after the type or the scope (`feat(api)!:`), a `BREAKING CHANGE:`
   footer, or a change that makes a user or a client of the project change their code,
   their data or their configuration: a removed or renamed public function, endpoint, field,
   option or file format.
2. **Feature.** New behaviour, or an additive change to a public interface: a new endpoint,
   a new field, a new option, a new command.
3. **Fix.** All other commits: fixes, tests, refactorings, docs, chores, build and deploy
   changes.

If a commit message does not settle the class, read its diff. If you hesitate between two
classes, use the higher class.

Map the class to the bump:

| Highest class | Base `≥ 1.0.0` | Base `0.y.z` |
|---|---|---|
| Breaking | **major** — ask first | minor |
| Feature | minor | minor |
| Fix | patch | patch |

The pre-1.0 column follows the usual practice for `0.y.z`: the minor number carries
breaking changes. Version `1.0.0` comes only from an explicit `$ARGUMENTS`.

**The one question.** If the table gives a major bump, ask the user with `AskUserQuestion`
before you change a file. Name each breaking commit and the reason it breaks. Offer the major
version (recommended) and the minor version. For each other result, continue without a
question.

Done when the version is set, and you have the reason in one line: the commit that decided
the class.

### 3. Run the quality gates

Use the gate command of the project facts. Else, use the first source that names a gate:

1. `AGENTS.md` or `CLAUDE.md` — a precommit or check command (`mix precommit`, `just check`).
2. A `justfile` or `Makefile` target named `check`, `ci`, `precommit` or `test`.
3. The CI workflow that runs on a push to the default branch. Run the commands of its
   build, lint and test jobs locally.

Run every gate. If a gate fails, report the failure and stop.

If the cause is the local setup and not the tree (an outdated dependency lock, a missing
package install), repair it, run the gate again, and name the repair in the report. If a
gate fails because the sandbox blocks a port or a host, run it again with the sandbox off.

Done when each gate passed on the current `HEAD`.

### 4. Bump the version

Change the version in each file that step 1 found. Use the tool of the ecosystem where it
also updates the lock file (`npm version <v> --no-git-tag-version`, `cargo update -p <crate>
--offline` after the edit of `Cargo.toml`). Else, use the Edit tool.

If the project keeps a changelog (`CHANGELOG.md`), add the section for the new version in
its existing format, with the entries of step 5.

Commit only these files. The commit message:

1. The message of the project facts, exactly.
2. Else, the pattern of the previous release commit (`git log --oneline -20`, look for the
   commit that changed the version file).
3. Else, `chore(release): <prefix><version>`.

Done when `git show --stat HEAD` shows only the version files, the lock files and the
changelog.

### 5. Create the annotated tag

Tag the release commit. Write the message from the commits in the range, in groups by kind.
Keep each entry to one line. Name the issue where a commit names one.

```bash
git tag -a <prefix><version> -m "$(cat <<'EOF'
<prefix><version>

Breaking changes
- <scope>: <what a user must change>.

Features
- <scope>: <what a reader of the changelog must know> (<issue>).

Fixes
- <scope>: <what was defective and what now operates>.

Operations
- <deploy, secrets and infrastructure changes>.
EOF
)"
```

Remove each group that has no entry. Leave out tests, refactorings and chores that do not
change behaviour.

### 6. Push

Push the commit and the tag in one atomic push:

```bash
git push --atomic origin HEAD:<default branch> <prefix><version>
git status -sb
```

`--atomic` makes the remote accept both refs or none. Then the remote never has the
release commit without its tag.

Do the post-push steps of the project facts. Else, if the forge is GitHub, find the CI run
of the release commit (`gh run list --commit <sha> -L 5`) and give its link. Do not wait for
it to finish.

Done when `git ls-remote --tags origin <prefix><version>` shows the tag and the branch is
even with the remote.

### 7. Report

Give the user:

- the SHA of the release commit and the name of the tag,
- the version and its one-line reason from step 2,
- each fact that you detected because no project file stated it,
- each repair of the local setup, and each warning that a gate showed without a failure,
- the link of the CI run, and each fact that the project facts tell you to report.

If the project has no `.agents/release.md`, and you detected a fact with doubt, offer to
write the file from [`references/release-config.md`](references/release-config.md).
