# Release facts of a project

`cut-release` reads `.agents/release.local.md` (untracked) or `.agents/release.md`
(tracked). Write prose that a human can read. Write only the facts that detection gets
wrong or cannot find. Each fact is optional.

| Fact | What it overrides |
|---|---|
| Version file | The search for the manifest in step 1. Name each file that holds the version. |
| Tag prefix | The prefix copied from the existing tags. |
| Gate command | The search for a gate in step 3. Add the setup that the gate needs (a database, a port, a partition variable) and the known repairs of the local setup. |
| Release commit message | The pattern of the previous release commit. Say if CI depends on it. |
| Changelog | Where the changelog is, or that there is none. |
| Post-push steps | The default CI lookup in step 6, and what the report must tell the user. |
| Push constraint | A condition on the push, for example that the release commit must be the tip. |

## Example

```markdown
# Release

The version is in `mix.exs`, in `project/0`. Tags are `v<version>`. There is no changelog;
the message of the annotated tag is the changelog.

## Gate

Run `mix precommit`. It compiles with warnings as errors, removes unused dependencies from
the lock, checks the format and runs the tests. The tests need Postgres on
`localhost:5432`. If a second session works in another worktree, set
`MIX_TEST_PARTITION=_release`.

Known repairs of the local setup:

- `lock mismatch: the dependency is out of date` → `mix deps.get`.
- `the editor's JS tests need the packages of assets/` → `npm ci --prefix assets`.
- `the Inspect protocol has already been consolidated` → `mix clean && MIX_ENV=test mix clean`.

## Release commit

Use the message `chore(release): bump to <version>` exactly, without the tag prefix.
`.github/workflows/staging-e2e.yml` runs the browser suite only for a commit whose message
starts with `chore(release): bump to `. With another message, the release gets no
`staging-e2e` status, and `promote.yml` refuses it.

The release commit must be the tip of the push: the staging run reads the message of the
last commit only.

## After the push

The push starts **Build image**, then **Staging e2e** on the release commit. Find the run
with `gh run list --workflow staging-e2e.yml -L 1` when the build is done. Do not wait for
it.

Tell the user: promotion waits for the `staging-e2e` status of that run, and a push to
`main` before the run ends makes the run mark the release `failure`. Then the next release
is necessary.
```
