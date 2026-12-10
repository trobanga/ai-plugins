---
name: hillclimb
description: Improve one metric against a target in a loop - one hypothesis, one change, one measurement, keep or revert, one commit for each accepted change.
argument-hint: "<metric> <target> [<workload>]"
disable-model-invocation: true
license: MIT
metadata:
  credits:
    author: Lauren Tan
    url: "https://github.com/cursor/plugins/blob/main/pstack/skills/poteto-mode/playbooks/hillclimb.md"
---

`${CLAUDE_SKILL_DIR}` stands for the directory of this file. If the harness does not expand it, replace it with the absolute path of that directory.

# Hillclimb

Improve one **metric** against a target, with many small experiments. The discipline of each **attempt**: one hypothesis, one change, one measurement, keep or revert. Never put a change on top of a change that is not measured. Never claim an improvement from reading the code.

You own the metric and the integrity of the experiment. For a single fix, measure before and after and vet the numbers with the checklist of step 2; this skill is for the loop.

Arguments: $ARGUMENTS. If that is not expanded, the arguments follow this text. They name the metric, the target, and optionally the workload.

## Steps

1. **Fix the workload, the metric and the stop predicate.**
   - Read the code path that the metric depends on. Name the dimensions of a realistic workload that can move the result: data size, history, state, concurrency.
   - Choose the case that reproduces the complaint of the user. If no case reproduces it, stop and find a repro first.
   - Fix one metric, the direction that is better, and a **stop predicate** that a command can check. The predicate has a target and a minimum number of attempts, so that an early result by chance cannot end the run. Example: "p50 at least 30% below the baseline, and at least 10 attempts".
   - Use the numbers of the user. If the user gave none, ask for them.

   Done when the workload, the metric, the direction and the stop predicate are written down and the user agrees.

2. **Build the harness, prove that it is sensitive, then freeze it.** The **harness** is one command. It prints the metric as the median of N runs, the range, the error count, and a count of the work done.
   - Run it on two workloads that must differ, for example a small case and the target case. If the harness cannot tell them apart, change the workload or the metric.
   - Read `${CLAUDE_SKILL_DIR}/../benchmark-checklist/SKILL.md` and do its full check on the harness.
   - Then freeze the harness: no attempt changes it. If you must change it, measure the baseline again and mark all earlier rows of the log as not comparable.
   - Define the **gate**: the tests that must stay green.

   Done when the harness separates the two workloads, the checklist has no open question, and you have the baseline and a green run of the gate.

3. **Start the log.** Work on a branch, not on the default branch. Create the decision log outside the work tree, at the path that `git rev-parse --git-path hillclimb-<slug>.tsv` prints, where `<slug>` names the metric and the date. If the file exists, it is a different run: choose a new slug. The log has a header row and one row for each attempt, tab-separated, one line for each cell:

   ```
   id	hypothesis	change	before	after	delta	gate	verdict	note
   ```

   `before` and `after` each hold the median and the range. `verdict` is `kept` or `reverted`. Row 0 is the baseline, with the hash of the baseline commit in `note`. Read the log before each attempt. Done when the file has the header and the baseline row.

4. **Run attempts until the stop predicate holds.** For each attempt:
   1. Write a hypothesis that names a mechanism in the code path of step 1: "move X off the startup path, because it blocks the first paint", not "try a cache". For a speed metric, try the cheap kinds first: do not do the work; do it one time only; do less of it; do it later; do it concurrently; do it at lower cost.
   2. Make the one change. You can give it to a subagent with a narrow brief; if several hypotheses are independent, give each subagent its own worktree. You measure and you read the diff.
   3. Measure the last kept state and the change in the same session, with alternate runs (kept, change, kept, change). An older measurement of the kept state does not count, because the machine drifts. Then run the gate.
   4. Keep the change only when the two ranges of these runs do not overlap in the better direction and the gate is green. If not, revert the change fully.
   5. Commit a kept change alone, and stage its files by name. Add the row to the log for a kept change and for a reverted change.

   Correctness and simplicity are more important than the number: revert an improvement that breaks behaviour, and keep a simplification that holds the number.

   Done when the stop predicate holds, or when step 5 ends the run.

5. **Go past the first plateau.** After three reverted attempts in sequence, do not continue with the same kind of hypothesis. Change the category, combine two attempts that almost passed, read the code path again, or profile again to find the new limiter. End the run without the target only when the ideas that remain cost more than they can give. Do not weaken the stop predicate to meet it. If you are stuck, tell the user. Done when the run continues with a new kind of hypothesis, or you have told the user why it ends.

6. **Measure the total.** Measure the baseline commit and the final commit against each other, with alternate runs. Give each commit its own worktree if a build is necessary. The sum of the deltas of the attempts is not the total: each delta only just passed the noise. Done when you have the median and the range of both commits from one session.

7. **Report:**
   - the metric, the target, and whether the stop predicate holds;
   - the baseline and the final value from step 6, with the delta in percent, the run count and the ranges;
   - the number of attempts, kept and reverted;
   - one line for each kept change, with its commit;
   - the path of the log;
   - the best hypothesis that you did not try.
