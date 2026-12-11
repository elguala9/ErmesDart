---
name: implementation_task
description: Implement the active tasks from the task manager one at a time. For each task an agent implements it, runs the local tests, commits and pushes, then runs the NAT GitHub Actions workflows and goes back to the implementation until they pass. Use when the user asks to "implement the tasks", "run implementation" or invokes /implementation_task.
---

# Implementation loop

Invoking this skill means the user has explicitly approved `git commit` and
`git push` for the tasks it handles. That approval does not cover anything else.

## 1. Collect the active tasks

1. Load the task manager tools: `ToolSearch("+task-manager")`.
   If the server is not connected, stop and tell the user. Do not guess the tasks.
2. Call `list_tasks` and keep only the active ones (not done or closed). Sort them
   by group and order. For each one, read `get_task` / `get_task_description`.
3. Show the user the ordered list, then start.

## 2. One agent per task, in sequence

Never run tasks in parallel: they share the branch and the NAT runners.
For each task, start **one** `Agent` (subagent_type `general-purpose`) and wait
until it finishes before starting the next one. Give it the full task text plus
the brief below.

### Agent brief

> Implement task `<id>`: `<title>`
>
> `<description>`
>
> Follow the repo `CLAUDE.md`: interfaces in `packages/iermes`, factories with
> `Input`, DI via `@dependencyInjectable`, no `dynamic` or `as`, files ≤150 lines,
> methods ≤30 lines, tests in `packages/ermes_test` with no mocks.
>
> Loop until green (at most 5 rounds, then stop and report what is blocking):
>
> 1. **Implement** (or fix) the change. Regenerate DI with
>    `melos run singleton_generator` if constructors changed.
> 2. **Local check**: `dart analyze` (0 errors, 0 warnings), then
>    `melos run test --no-select`. If `ermes_signaling_service_test` fails,
>    re-run it once before treating it as a real failure (public relay is flaky).
>    Failure → back to step 1.
> 3. **Commit and push**: `git add` only the files you changed, commit with a
>    technical message describing the change (`<id>: ...`), `git push` on the
>    current branch. Never force-push. Never commit to `main`.
> 4. **NAT tests on GitHub Actions** (`.github/workflows/nat-*.yml`, excluding
>    `docker-publish-nat.yml`). Run each with
>    `gh workflow run <file> --ref <branch> -f side=both`, find the run with
>    `gh run list --workflow <file> --branch <branch> --limit 1`, and wait with
>    `gh run watch <id> --exit-status`.
>    - **Fix rounds**: run only the workflows relevant to the change plus any
>      that failed in the previous round.
>    - **Final gate**: once those are green, run **all** NAT workflows. The task
>      is green only when every one passes.
>    Failure → read `gh run view <id> --log-failed`, go back to step 1 with the
>    diagnosis. A failure caused by the public relay/STUN (timeout with no code
>    path involved) gets one re-run before you count it.
>
> Report: commits pushed (SHA), local test totals, NAT runs (workflow, run id,
> result), and any open problem.

## 3. After each task

- Green: mark the task done in the task manager (`end_task` / `change_status`)
  and append the agent's report to it.
- Stopped after 5 rounds: leave the task open, append the report, and **stop the
  whole loop**. Ask the user how to proceed. Do not start the next task.

## 4. Final summary

Give the user a short table: task, result, commits, NAT runs.
