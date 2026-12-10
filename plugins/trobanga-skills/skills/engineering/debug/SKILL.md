---
name: debug
description: Finds the root cause of a defect with evidence from runs - reproduces the failure, eliminates hypotheses by observation, confirms the mechanism, and then fixes the cause test-first. Use when a bug, a crash, a wrong output, or a failing or flaky test has no known cause.
license: MIT
metadata:
  credits:
    author: Lauren Tan
    url: "https://github.com/cursor/plugins/blob/main/pstack/skills/poteto-mode/playbooks/bug-fix.md"
---

# Debug

Each line of the fix must follow from **evidence**: an observation of the running code. A change that "possibly helps" is a hypothesis, not a fix, and it does not ship. Reading the source gives hypotheses; only a run gives evidence.

## Steps

1. **State the symptom.** Write down the expected behaviour, the observed behaviour, and where it was observed: the command, the input, the environment, the version. Done when a second person could recognise the failure from this text.

2. **Reproduce it yourself.** Build a **repro**: one command that goes red on the bug. Use the surface on which the symptom occurred: the CLI, the HTTP endpoint, the UI. Do not use an internal function that you assume is the cause. If the failure does not occur directly:
   - make the trigger artificially: the input, the timing, the load, the data size;
   - make the conditions tighter: a loop of many runs, a smaller timeout, one thread or many;
   - add logging until the failure shows itself.

   Ask the user to reproduce only when you can name what your repro cannot reach, and after you tried the list above. For a flaky failure, write down the failure rate over N runs. Done when one command shows the failure and you have its output.

3. **Eliminate hypotheses.** List the hypotheses: the possible causes. In each pass, choose the observation that refutes the largest part of the remaining hypotheses, and make it. Remove the hypotheses that it refutes.
   - If a good commit is known, use `git bisect run` with the repro.
   - If the state of the program is not clear, add logging or use a debugger and read the state while the code runs. Do not guess.
   - Revert each change that a refuted hypothesis caused. Remove its logging too when you no longer need it.

   Done when one hypothesis remains.

4. **Confirm the mechanism.** From the remaining hypothesis, predict an observation that you did not make yet: a value at a specific line, or a change of the input that makes the failure go away or come back. Make the observation. Done when the prediction is correct. If it is not correct, go back to step 3.

5. **Fix the root cause.** The root cause is the first place where the state of the system became wrong, not the place where the failure became visible. Fix it there. A guard is a fix only when the state that it handles is legitimate.
   - Turn the repro into a failing test first when a test at this level is cheap; then follow the `tdd` skill. If such a test is expensive or needs the full system, keep the repro as a script.
   - Make the smallest change that the evidence justifies.

   Done when the change is in place and each line of it follows from the evidence of steps 3 and 4.

6. **Verify on the same surface.** Run the repro of step 2: it must go green. For a flaky failure with the failure rate p of step 2, run it at least 3/p times: if the bug were still there, that many green runs would occur with a probability of only 5%. Then run the test suite. A unit test shows the behaviour of a branch, not the absence of the bug. "Inconclusive" or a check on a different surface is not a pass: report it as open. Remove the remaining logging. Done when the repro is green, the suite passes, and the diff holds only the fix and its test.

## When two fixes fail

If two fixes or two hypotheses failed and both assume the same thing, suspect the **premise**, not the fixes.

1. Write the premise down: the one sentence that each failed attempt assumed.
2. Find an observation that has a different result if the premise is false, and make it. Look at how the failures are distributed (which inputs, which hosts, which runs), not only at how many there are.
3. If the evidence contradicts the premise, look for what the failures have in common that the premise did not predict.

Do not write the next fix before the premise is tested.

## Report

- **Broken:** the symptom.
- **Root cause:** the mechanism, with `file:line`.
- **Fix:** the change, in one or two sentences.
- **Verified:** the output of the repro before the fix and after it, verbatim, and the result of the suite.
- **Open:** each hypothesis that you could not test, and each check that was inconclusive.
