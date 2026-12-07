---
name: file-issue
description: Write one issue as a newspaper article and file it on the project's tracker at once, without showing a draft or asking. Use when the user asks to file, open or create an issue, ticket or bug report for one piece of work. To only see the text, use draft-issue.
---

# File an Issue

`${CLAUDE_SKILL_DIR}` stands for the directory of this file. If the harness does not expand it, replace it with the absolute path of that directory.

Do not show a draft and do not ask for approval.

1. Resolve the tracker by reading
   `${CLAUDE_SKILL_DIR}/../implement/references/resolve-config.md`. Its last resort, asking the
   user, is the only question this skill asks.
2. Write the issue and pick its labels by the rules in
   `${CLAUDE_SKILL_DIR}/../draft-issue/SKILL.md`, its Gather, Write and Label sections. Read
   that file first. Skip its Show section.
3. File the issue with operation T6 of
   `${CLAUDE_SKILL_DIR}/../implement/references/trackers/{TRACKER}.md`, with the labels from
   the Label section. T6 creates a label that does not exist. By the Label section, only a
   label that the user named or that the project config requires can be new.
4. Report the issue id or URL and its labels in one line.
