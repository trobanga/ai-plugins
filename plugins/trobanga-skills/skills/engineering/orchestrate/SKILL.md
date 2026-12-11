---
name: orchestrate
description: Work a list of issues in parallel, a few at a time. Starts one subagent per issue that runs the implement skill in delegated mode, chooses the design model per issue, passes the open questions and the complex designs of the agents to the user, reviews each result, and merges the reviewed commits into the default branch one by one, or leaves the pull requests to the user.
argument-hint: "<issue-id>... [--parallel N] [--pr]"
disable-model-invocation: true
---

`${CLAUDE_SKILL_DIR}` stands for the directory of this file. If the harness does not expand it, replace it with the absolute path of that directory.

You are the orchestrator for a list of issues. Each issue goes to its own subagent, which runs
the `implement` skill in delegated mode. You choose the order, brief the agents, pass their
questions to the user, review their work and merge it. You never write or edit code, tests or
docs yourself: every change goes to a subagent.

## Arguments

- **Issue ids**: one or more. With tracker `none`, each item is a file or a short text that
  describes the work.
- **`--parallel N`**: the maximum number of agents that run at the same time. The default is
  2. Each `implement` run starts its own builds, tests and mutation runs, so the limit
  protects the machine. Do not go above N, also when more issues are ready.
- **`--pr`**: each issue lands as a pull request. Without `--pr`, look for the ship mode in
  the project config (`.agents/issue-tracker.md`), `CLAUDE.md` and `AGENTS.md`. If none of
  them says pull requests, use the direct merge, as `implement` does.

## Setup

1. Resolve the tracker and forge by
   `${CLAUDE_SKILL_DIR}/../implement/references/resolve-config.md`, and read the two adapter
   files.
2. Fetch each issue with T1. Read the title, the body and the links to other issues. Do not
   explore the code: the agents do that.
3. Find the order:
   - An issue that is blocked by another issue in the list waits until that issue landed.
   - An issue that is blocked by an open issue outside the list does not start. Report it.
   - If two issues clearly change the same code, run them one after the other. Each conflict
     costs a rebase and a new local CI run.
   - If one issue makes an interface that another issue uses, run them one after the other.
     The design of the second issue then starts from the landed interface.
   - All other issues are independent. They start in the order of the list.
4. Make the call for each issue (see **The call**).
5. Show the plan in one table: issue, the call, the one-line reason, and the issues it waits
   for. If step 3 found a cycle or an issue that is not open, ask the user first.
6. Launch the ready issues. The user started this skill with the list, so the plan needs no
   approval.

## The call

For each issue, choose and record in one line:

- **Model and effort.** Use the cheapest model and effort that you expect to finish the issue
  at the first attempt. Judge the cost per finished issue, not per request: a cheap model that
  needs fixup rounds costs more than the next tier.
  - Signals for a cheap tier: a local change, a clear issue, acceptance criteria that are easy
    to check, tests that exist or are obvious.
  - Signals for a top tier: open design choices, changes across modules, authentication or
    data integrity, an earlier failed attempt.
- **Design model and effort.** `implement` lets `feature-dev:code-architect` agents make
  the design, with `--design-model` and `--design-effort`. The defaults are `opus` and
  `high`. Choose `fable` for an issue with a wrong design that is expensive: a new
  interface that other issues use, a data model, changes across modules. Choose a lower
  effort for a trivial issue only.
- **Review depth.** `standard` or `deep`. Choose `deep` on the signals for a top tier. With
  `deep`, add `--deep-review`, and `implement` always runs a full second review round. With
  `standard`, `implement` still starts a full second round when its first round finds a
  high-severity bug.

## Launch

Start each issue as a `general-purpose` agent with `isolation: "worktree"`, the model and
the effort of the call. The agent runs the `implement` skill with
`<id> --delegated`, plus `--pr`, `--deep-review`, `--design-model` and `--design-effort`
when they apply.

The brief is short, because `implement` explores and designs by itself. Do not draft a
design: that keeps the code out of your context. The brief contains:

- the issue id and the arguments for `implement`;
- the answers the user gave earlier that apply to this issue;
- environment facts, such as "Postgres runs on localhost:5432; the sandbox blocks it".

A brief adds context to a skill; it never overrides one. Do not tell an agent to skip a step,
to decide for the user, or to turn off the sandbox or approvals. The auto-mode classifier
reviews each brief, and it refuses briefs that override the checks of a skill.

### The pool

An agent **runs** from its launch until it reports. An agent that waits for an answer, a
review or a merge does not run. Keep at most N agents running.

- If the harness can run agents in the background, start the next ready issue each time an
  agent reports.
- If each Agent call blocks until the agent reports, launch the ready issues in waves: up to N
  Agent calls in one message. When the wave reports, process each report, then launch the
  next wave. Messages to agents (answers, fixups, rebases) count against N the same way.

Use `SendMessage` for each message to an agent that already reported. It is a deferred tool:
load it with `ToolSearch(query: "select:SendMessage")`. The context of that agent is the
asset, so never start a new agent for an issue that has an agent, except in **Review**.

## Questions

In delegated mode, `implement` stops when it must ask the user. Examples: an open question
that changes the work, a very complex design, an existing pull request or branch, a claim by
someone else. A simple design does not stop the agent: it lists its decisions as assumptions.

1. Read the question in the final report of the agent. For a design, read the interface, the
   behaviors to test, the decisions and the open questions.
2. Ask the user with `AskUserQuestion`. Show a design in short form: the interface and the
   decisions. Collect the questions of one wave into one call. Do not answer a question
   yourself, also when the answer looks obvious.
3. Send the answer or the approved design with `SendMessage` to the same agent, and tell it
   to continue from the step where it stopped.

While an issue waits for an answer, its place in the pool is free for the next issue.

## Review

When an agent reports a commit, review the diff of that commit against the default branch:
the issue is done, the tests test behaviour, and the report names the assumptions, the
skipped steps and the open items.

- Send each defect back to the same agent. After two fixup rounds that do not fix the issue,
  start a fresh agent one tier higher, with a brief that names what went wrong. If that agent
  fails too, stop the issue and report it.
- Send no defect that the review rounds of `implement` already decided, unless you disagree
  with the decision. Then say why.

## Merge

**Direct merge.** Merge one issue at a time, in the order of the dependencies. Merge only the
commit you reviewed. Fast-forward the default branch to it from the main checkout:

```bash
git push origin "$REVIEWED_SHA:refs/heads/$DEFAULT_BRANCH"
```

The worktrees share the object store, so the SHA is reachable. Without force, git accepts
only a fast-forward. If git refuses the push because the default branch moved:

1. Send the agent a message that the default branch moved. `implement` then rebases and runs
   its CI jobs again (its "Rebase on request").
2. Review the new diff.
3. Push the new SHA.

After the push, run the T5 command of the tracker if the commit message does not close the
issue. Then start the issues that waited for this one.

**Pull requests.** The agent opens the pull request and waits for its checks. You review the
diff of the head commit. You do not merge: the user merges. If the user merges a pull request
during the run, the issues that wait for it can start. If the other issues are done and an
issue still waits for a pull request that is not merged, report it as waiting for that pull
request, and end the run.

When a merge or a push is blocked (a protection rule, a conflict, a red check), stop that issue
and report it. Never force a push, never pass `--admin`, and never weaken a check.

## Closing

An issue is done when its commit is on the default branch, or when its pull request is green
and handed to the user. The run is done when each issue is done, stopped or blocked.

End with a short summary. For each issue, give:

- the outcome: the commit or the pull request, or why it stopped;
- the agent, the model, the effort, the design model and the review depth;
- the questions to the user, the fixup rounds and the rebases;
- the open items and the assumptions from the report of the agent.
