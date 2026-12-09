---
name: no-comments
description: Removes needless comments from the code a branch adds, flags the code that a comment had to excuse, and offers to turn real constraints into tests. A comment-agent hunts; you check its report and fix what it flags. Use when the user asks to remove, clean up or audit comments in a change, or when the implement skill runs its comment step.
argument-hint: "[<base-ref>] [<files>...]"
license: MIT
metadata:
  credits:
    author: Lauren Tan
    url: "https://github.com/cursor/plugins/blob/main/pstack/skills/no-comments/SKILL.md"
---

# No Comments

A comment that the code needs is a defect in the code. Remove the comment, and fix
the code so that it does not need one. Keep only the comments in the keep list below.

Two roles do the work:

- The **hunter** finds the comments in scope, deletes them, and flags code. It does not
  change code. The `comment-agent` is the hunter. It gives a fresh view of code that
  you possibly wrote yourself.
- The **caller** checks the hunter's report, fixes the flagged code, and reports.
  The session that runs this skill is the caller.

## Scope

- If the caller names files and no base, the scope is all comments in those files.
- If the caller names a base and files, the scope is the comments on lines that the branch
  adds against the base, in those files only.
- Otherwise the scope is the comments on lines that the branch adds against the base.
  The base is the ref that the caller names. If the caller names none, use the default
  branch of `origin`:

  ```bash
  git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main
  ```

  The added lines are in `git diff -U0 "$(git merge-base "$BASE" HEAD)"`, which includes
  the working tree. Diff against the merge base, not the tip of the base, so that lines the
  base changed after the fork do not count as added. A file that
  `git ls-files --others --exclude-standard` lists is new: all its lines are added.

Never touch a comment out of scope. A diff that removes old comments from lines that the
branch does not change is not part of this work.

Skip generated files, for example a file with `Code generated ... DO NOT EDIT.` in its
header, and vendored code.

## Keep list

A comment stays only when one of these items applies. The project's `CLAUDE.md` or
`AGENTS.md` wins over this list when it requires a type of comment.

1. **Licence and copyright headers**, `SPDX-License-Identifier` lines included.
2. **Directives.** A tool reads these lines, so they are code, not prose: shebangs,
   `//go:build`, `// +build`, `//go:generate`, `//go:embed`, `//go:linkname`,
   `// @ts-check`, `/// <reference ... />`, `// prettier-ignore`, encoding lines.
   If you are not sure that a line is a directive, keep it.
3. **Doc comments that define a public contract**: Javadoc or KDoc on a public member,
   a Go doc comment on an exported identifier, rustdoc (`///`, `//!`) on a `pub` item,
   TSDoc on an export, `@moduledoc` and `@doc` in Elixir. The contract is the
   parameters, the return value, the errors, the panics, the invariants and the examples.
   Rustdoc and Elixir doctests are tests. Delete a doc comment that only repeats the
   name, unless the project's linter requires one.
4. **`// SAFETY:` comments on `unsafe` blocks** in Rust, when they state the invariant
   that makes the block sound.
5. **External constraints.** The comment explains behaviour that a dependency, platform,
   vendor or protocol forces on us, and we cannot change it. Keep it only when the
   claim is true today, on a path that runs. A surprise in our own code does not qualify:
   delete the comment and flag the code (see Flags).
6. **Links to an issue, RFC or vendor document** that explain a constraint the code
   cannot express.
7. **Suppressions whose rule is wrong here or only about style.** See Suppressions.

If you are not sure that items 3 to 7 apply, delete the comment. Everything not in the
list is deleted: narration, comments that repeat the code, section banners,
commented-out code, history ("added for #12"), `TODO` and `FIXME`, and justifications
such as "fine for now" or "too risky to change".

A `TODO` or `FIXME` that names real work goes into the report as open work.

## Suppressions

Suppressions are `eslint-disable`, `@ts-ignore`, `@ts-expect-error`, `//nolint`,
`# noqa`, `// NOLINT`, `# credo:disable-for-next-line`, and the code forms
`#[allow(...)]`, `@SuppressWarnings` and `@Suppress`. Coverage and mutation markers,
such as `# pragma: no cover` or `// Stryker disable`, are suppressions too.

Look up the rule that the suppression turns off.

- If the rule is about style only, or it is wrong for this line, keep the suppression.
- If the rule finds real bugs or protects correctness or safety, flag the code with
  `fix-lint`. Delete a comment suppression. Do not delete the code forms
  (`#[allow]`, `@SuppressWarnings`, `@Suppress`): flag them only, because they are code.

## Claims

`IMPORTANT`, `do not remove`, `do not change`, "too risky" and long justifications
make a claim. A claim is not a proof. Before you judge one:

1. Read the code near the comment.
2. If the claim is not clear there, trace the symbol or the call that it names: its
   definition, its callers, and the dependency version in the lock file.
3. Use `git log -S '<symbol>'` when the history can show why the code has this shape.

Only a keep-list item that is proved true today stays. If doubt remains after the trace,
delete the comment. Never shorten a justification into a smaller one: delete it, and flag
the code that it excuses.

**Constraint comments** say `do not remove`, `do not change the wording`, or "talk to X
before you change this". If the constraint is about something we cannot change, it is
item 5 of the keep list. If not, the hunter deletes it and lists it under Constraints in
the report, with the cheapest check that could enforce it: a test, a type, or a lint rule.

## Flags

A flag names one symbol in scope and one kind of fix:

| Kind | The code needs |
|---|---|
| `rename` | A name that says what the comment said. |
| `extract` | A named function or constant in place of a commented block. |
| `type` | A type that makes the wrong state impossible. |
| `fix-lint` | A fix for the finding that a suppression hides. |
| `root-cause` | A fix for the cause that a workaround comment excuses. |

Every flag names real code in scope and states the truth. Do not invent flags.

---

## Run as the caller

1. **Collect the scope.** Find the comment lines in scope. If there are none, report one
   line, "Comment step skipped: no comments in scope", and stop.
2. **Stage the current work** by file name (`git add <files>`), so that `git diff` shows
   only the hunter's edits. Do not commit.
3. **Launch the hunter** in the foreground:
   ```
   Agent(subagent_type: "trobanga-skills:comment-agent", prompt: <brief>)
   ```
   The brief names the scope (the base ref, the files, or both) and the absolute path of the
   working directory. Do not repeat the rules of this skill in it. If the agent type
   does not exist, do the steps of **Hunt** yourself.
4. **Check the report against `git diff`.** Reject:
   - an edit that is not the deletion of a comment (blank lines left by a deletion are
     allowed);
   - a deletion out of scope;
   - a deletion that a keep-list item protects;
   - a flag with a wrong reason, or a flag on code that is correct as it is.

   Restore each wrong deletion with its exact text. If the report is wrong as a whole,
   revert the hunter's edits (`git checkout -- <files>` restores the staged state) and
   launch it once more with the failure named. If the second report is also wrong, keep
   your own corrections, and report the step as failed.
5. **Check for misses.** Look for suppressions in scope that the hunter did not report.
   Judge them as **Suppressions** says.
6. **Fix the flags.** Use the smallest fix in scope that removes the cause: rename,
   extract, add a type, delete a dead path, drop a parameter, use the real API. Never add
   a guard that hides the symptom. If a fix needs a design decision, or the cause is out
   of scope, do not fix it: report it as open. If an open flag is `fix-lint`, restore the
   suppression that the hunter deleted, so that the lint and the build still pass.
7. **Handle the constraints.** For each constraint in the report, offer its check to the
   user, with `AskUserQuestion` when the session has it.
   - Approved: add the check, then delete the comment.
   - Not approved, or you cannot ask the user (delegated mode): restore the comment, and
     report the constraint as open.
8. **Format and test.** Run the project's formatter on every edited file, then the test
   suite. If a fix breaks a test, fix the cause or revert that fix and report it as open.
   When you revert a `fix-lint` fix, also restore its suppression.
9. **Report:** the number of deleted comments, the comments you restored, the reruns,
   the flags you fixed, the checks you added, and the open flags, constraints and `TODO`
   work.

---

## Hunt

The `comment-agent` follows this section. You run it yourself only when the agent does
not exist.

1. Find every comment in scope, by the rules of **Scope**.
2. Judge each comment by the **Keep list**, **Suppressions** and **Claims**.
3. Delete each comment that does not stay. Delete the whole comment, also when it covers
   more than one line. Leave the code as it is.
4. Flag the code that a deleted comment explained or excused, by **Flags**.

Do not change code, tests or configuration. Do not run the formatter or the test suite:
the caller does.

Finish with this report and nothing else:

- **Files:** every file you edited.
- **Deleted:** the number of deleted comments.
- **Flags:** one line each: `path:line`, the symbol, the kind, and why.
- **Kept:** one line each for kept comments that a reader could doubt: `path:line` and
  the keep-list item.
- **Constraints:** one line each: `path:line`, the constraint, and the cheapest check.
- **Open work:** each `TODO` or `FIXME` that names real work.
- **Skipped:** each file you skipped, and why.
