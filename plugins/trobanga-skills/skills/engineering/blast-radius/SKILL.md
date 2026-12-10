---
name: blast-radius
description: Find what a change can break outside its diff, and prove the one fact that makes the change safe with a run against the real code.
argument-hint: "[<base-ref> | <PR number> | <files>...]"
disable-model-invocation: true
license: MIT
metadata:
  credits:
    author: Lauren Tan
    url: "https://github.com/cursor/plugins/blob/main/pstack/skills/blast-radius/SKILL.md"
---

# Blast Radius

Find what a change breaks in other places, before it ships. A list of the callers is not the result: a search gives that in a second. The result is the breakage that a search does not show, and a proof for the fact that makes the change safe.

A blast-radius text that sounds right has no value, because it sounds right whether it is true or not. Thus the result is a **safety fact** and the run that proves it.

## Scope

The scope is the change that the user names: a PR, a commit range, or files. If the user names none, it is the work on the branch, the uncommitted edits included:

```bash
BASE=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
git diff "$(git merge-base HEAD "$BASE")"
git ls-files --others --exclude-standard
```

Do not change files in the work tree. Write each proof script into a fresh folder, `mktemp -d "${TMPDIR:-/tmp}/blast-radius.XXXXXX"`, and run it from the work tree.

## Proof levels

Each fact gets the highest **proof level** that is cheap to reach. Say which level it reached.

| Level | Name | Meaning |
| --- | --- | --- |
| 1 | said | You state it. No value alone. |
| 2 | cited | You point at the line: a real `file:line`, or the source of the library. |
| 3 | traced | You followed the failure step by step, and it cannot reach the bad state. |
| 4 | ran | A script or a test calls the real code and fails loudly if you are wrong. |
| 5 | reproduced | You showed it in the running application. |

Level 4 is usually one small script that imports the library version the application ships and calls the function in question.

## Steps

1. **Read the change.** Read the diff and the symbols it adds, changes and deletes. Write down what the code now does differently. Include the part that the diff does not show, such as a changed default or a call that no longer occurs. Done when you can state the change of behaviour in two sentences.
2. **Find the safety fact.** Most changes that look dangerous are safe because of one fact. Example: "this call removes only cache entries that are already dead, and does nothing else". Find that fact. If it holds, most of the dangerous cases are cleared at one time. Spend the time here, not on a long list of possibilities. Done when the fact is one sentence that a run can refute.
3. **Look where the search stops.** Follow what a symbol search does not find:
   - the source of each library that the change calls, at the version in the lock file, with local patches;
   - the order and the time at which things run: async tasks, teardown, retries, startup;
   - data that leaves the process: the JSON of an API, a database column, a wire format, a file that a different program reads;
   - feature flags and configuration;
   - code three calls downstream.

   Done when each item of this list is checked or named as not applicable.
4. **Judge each risk.** Give each risk a probability and a cost. Keep the risks that you confirmed, and list the risks that you checked and cleared separately. Cite a real `file:line` for each. A search that finds nothing is a result: report it. Never invent a caller or an API. Done when each risk is confirmed or cleared, and each has its `file:line` or the search that found nothing.
5. **Prove the safety fact.** Write the script or the test of level 4, run it, and keep the command and its output. If the run refutes the fact, the change is not safe: report that as the first finding. If level 4 is not possible, say which level the fact reached and why. Done when you have the command and its output, or the reason why no run is possible.

## Report

Use exactly these headings:

- **What it does** — the change, including the part that is not obvious.
- **Safety fact** — the fact, its proof level, the command and its output. Write "unproven" if it is below level 4.
- **Risks** — for each: how it breaks, `file:line`, probability, cost, and how to check it. Add the output of the proof for the risks that matter.
- **Cleared** — what you checked and why it is safe.
- **Before the merge** — the cheapest test or command that catches the real defect, with the full text of the script that you wrote.
