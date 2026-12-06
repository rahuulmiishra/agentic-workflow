---
name: bug-buster
description: Fix one reported bug with proof. A fixer agent reproduces, traces, fixes and verifies with logs; a separate verifier compares before and after; a tracker keeps a live checklist page that ends as the proof page. User-invoked only.
disable-model-invocation: true
argument-hint: <bug> done="<done criteria>" [repo=<path>] [url=<local url>] [model=opus|sonnet|haiku] [context=same]
---

# Bug Buster

Fix the bug the user reported, prove it with before and after, and nothing else.

Agents (`~/.claude/agents/`):
- `bug-buster-fixer`: reproduces, traces, fixes, verifies with logs. Model: `model=` from the command, default `opus`.
- `bug-buster-verifier`: compares before and after. Never the fixer. Same model as the fixer.
- `bug-buster-tracker`: keeps the checklist page and turns it into the proof page. Always `haiku`.

With `context=same`, you do the fixer's work yourself in this session, following `~/.claude/agents/bug-buster-fixer.md`. The verifier and tracker are still separate agents.

Run folder: `~/.claude/bug-buster/runs/<bug-slug>/` (short kebab-case slug of the bug). If it already exists, add `-2`, `-3`.

## Steps

1. **Inputs.** You need: the bug, the done criteria, the repo path, the local URL or how to run it, and the repro steps. Check each done criterion is concrete and testable (an observable result, not "works properly"). Anything missing or vague: ask the user in one message, and wait. Never write the done criteria yourself.
2. **Tracker and live progress.** Create the run folder and an empty `<run>/progress.log`. Launch `bug-buster-tracker` in the background with the run folder, the bug and the steps: inputs, reproduce, trace, fix, verify with logs, clean and checks, before/after, look for introduced bugs, proof. Give the user the page link it returns.
   - Every progress line, from you and from the agents, goes into `<run>/progress.log` as `HH:MM:SS | <step> | <todo, in progress, done or failed> | <note under 100 characters>`. Write your own with `echo "$(date +%H:%M:%S) | … " >> <run>/progress.log`.
   - Watch the file with `Monitor` (command `tail -n0 -F <run>/progress.log`, description `bug-buster progress`, timeout 1800000) and re-arm it each time it expires until the run ends. Forward every event to the tracker with SendMessage, the lines exactly as they arrived. The agents can't message the tracker themselves, so this relay is what keeps the page live while they work.
   - Stop the monitor (TaskStop) after the proof page is published.
3. **Fix.** Launch `bug-buster-fixer` with the inputs, the run folder and the progress log path. It returns `FIXED` with its notes, or `BLOCKED: <what>`. On `BLOCKED`, tell the user what is needed and ask; resume the same fixer with the answer.
4. **Before/after.** Launch a fresh `bug-buster-verifier` with the inputs, the run folder, the progress log path and the bugs to check (the reported bug, plus any introduced bugs fixed in this cycle). It returns, per done criterion, before and after evidence, plus any bugs our change introduced and any it found that already existed.
5. **Repeat.** If the bug isn't fixed, or the verifier found bugs our change introduced: write a progress line per bug (step `fix introduced bug <n>`), launch the fixer again with those bugs (marked "introduced by our fix"), then the verifier again. After 3 cycles with bugs still open, stop and ask the user whether to continue.
6. **Proof.** Write the `proof | in progress` line, then send the tracker everything for the proof page: the bug and done criteria; per criterion, before and after evidence and screenshots (`<run>/proof/*.png`, only when it is a UI bug and a screenshot shows it; otherwise the steps and evidence); the change (`swap.sh diff <run> <repo>`); the fixer's decisions and why; concerns it noticed but didn't fix; introduced bugs and how each was fixed; learnings written. Tell the user only: "Building the proof page (about 1–2 minutes). The link will update: <link>". Don't ask anything yet.
   Wait for the tracker's `PROOF READY` reply (keep relaying progress lines meanwhile). Then tell the user: "Proof page ready: <link>", with the result in one line (fixed or not, bugs we introduced and fixed, concerns left). On `PROOF FAILED`, say the page couldn't be published, give the local copy `<run>/page/index.html`, and give the same one-line result.
7. **Close.** Only after `PROOF READY`, ask the user whether the bug is fixed. A new problem they report is fixed through steps 3–6 as a user-reported bug.

Never edit the repo yourself (except with `context=same`, as the fixer). Never fix anything except the reported bug and bugs our change introduced.

The script: `~/.claude/skills/bug-buster/swap.sh` (`track`, `freeze`, `before`, `after`, `diff`). It keeps copies of only the files the fixer touches, so before and after swap exactly our change and leave the user's other edits alone. Tell the user not to edit the repo during a run.

Learnings: `~/.claude/agent-memory/bug-buster/MEMORY.md`, written only when our fix introduced a bug.
