---
name: benchmark-checklist
description: Vets a performance number before you report it or act on it, with seven questions about the limiter, the tuning, hard limits, errors, repeatability, relevance, and whether the work ran. Use when you run a benchmark, when you report a speedup or a regression that you measured, or when another skill needs a measurement vetted.
license: MIT
metadata:
  credits:
    author: Lauren Tan
    url: "https://github.com/cursor/plugins/blob/main/pstack/skills/benchmark-checklist/SKILL.md"
---

# Benchmark Checklist

A performance number is a claim about the work. This checklist tests that claim before you report the number or decide with it. Answer each question with evidence from a run, not with a guess from the code.

## Scope

- **Full check** is the default: all seven questions. A choice between options (a library, a design, a configuration) always gets the full check.
- **Ballpark**: the user asked for a quick estimate. One run is sufficient. Answer questions 4 and 7, and say that the number comes from one run. Do the full check if that run looks wrong.

## Before the run

1. Write the **claim** in the words that you would report, for example "export is 30% faster at p50 on the dataset with 60k rows". The seven questions test this sentence.
2. Read the measurement script. Write down what it times, what it counts, and what it ignores.
3. Run `uptime` and `nproc`. If the load average is not small against the core count, find the process that causes the load. Stop it only if this session started it; if not, ask the user. If the load stays, alternate the two sides so that both get the same noise, and say so in the report.
4. Use the measurement tool of the ecosystem when one exists, because it does the warmup and the statistics: `hyperfine` for commands, `criterion` for Rust, `go test -bench` with `benchstat` for Go, JMH for Java, Benchee for Elixir.

Done when the claim is written down and you know what the script measures.

## The seven questions

1. **Why not double?** Name the **limiter**: the resource or the code path that bounds the number. Find it in a profile or in counters from a run:
   - CPU for each process: `top`, `pidstat`;
   - a profiler: `perf`, `pprof`, JFR, `node --cpu-prof`, `py-spy`;
   - I/O wait and system call counts: `strace -c`.

   Profile in a run that you do not report, because a profiler slows the work. Then find the source line of the hot spot. Look at the load generator too: if it saturates first, the number describes the load generator. If a change did not move the number, the limiter tells you why.
2. **Is each side tuned?** Run each side as production runs it:
   - the release build, with the flags and the environment of production;
   - the batch settings, the transaction settings and the connection pools of production;
   - caches as warm or as cold as in production;
   - the same versions and the same data on each side.

   If one side runs on defaults, the run compares configurations, not implementations. A limiter that is a setting shows that this side is not tuned: a commit for each row, a debug build, a missing index. Tune that side and measure again. If you cannot tune it, the run names no winner.
3. **Does it break a limit?** Do the arithmetic. Compare bytes per second with the bandwidth of the disk and the network. Compare operations per second times the cost of one operation with the cores. Compare the time saved with the time that the changed part took. A part that takes 10% of the run can make the run at most 11% faster. A result beyond a limit measured something other than the work: a cache, an operation that does nothing, or a bug.
4. **Did it fail?** Count the failures and the responses that are not a success. Check that the outputs are correct, not only that they exist. A rejection is frequently fast; a timeout and a retry are slow. If the script does not count errors, add the count.
5. **Does it repeat?** Run each side at least five times and alternate the sides (A, B, A, B). Then warmup, lazy initialisation, caches and drift favour neither side. Report the median and the range. A difference that is smaller than the variation between runs is no measurable difference. When the result is close, use a rank-sum test or the statistics of the measurement tool.
6. **Does it matter?** Measure the full path that a user waits on, with realistic data sizes and realistic concurrency. Report a micro result as a share of that path. A helper that takes 1% of a request can make the request at most 1% faster.
7. **Did the work run?** Confirm that the work ran inside the timed region: the request reached the server, the rows are in the table, and the code used the result. Lazy code and timeouts give numbers for work that did not run: an iterator that nobody consumes, a future that nobody awaits, a result that the optimiser discards.

Done when each question in scope has an answer with its evidence, or is named as open.

## Report

- Start with the verdict: **faster**, **slower**, **no measurable difference**, or **inconclusive**.
- Give the number with its unit, the run count, the range and the limiter. Example: "p50 41 ms → 33 ms, median of 7 runs for each side, range after the change 32 to 35 ms, limited by JSON parsing on one core."
- The verdict is **inconclusive** in three cases: you cannot name the limiter, one side ran untuned, or question 4 or 7 is open. Name what is missing.
- A PR body gets one primary number. The runs, the range and the evidence for the limiter go into a linked file.
