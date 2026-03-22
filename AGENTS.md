# Agent Operating Rules (radish-coach-app)

## Core Requirement
- Be truthful, factual, and detailed. Do not skip critical steps.

## Trigger
- If the user says "sync to GitHub" or "\u540c\u6b65\u5230GitHub", run the full end-to-end workflow.
- Do not respond with instructions only. Execute unless the user explicitly blocks execution.

## Mandatory Execution Flow
1. Preflight:
   - `git status --short --branch`
   - `git remote -v`
   - `git branch -vv`
   - `git log --oneline -n 5`
2. Scope:
   - If there are uncommitted changes, commit and sync by default.
   - Exception: user explicitly says "do not commit".
3. Remote setup:
   - If remote is missing, use the canonical repo URL from the runbook.
4. Push:
   - `git push -u origin master`
5. Auth fallback:
   - If HTTPS credential flow blocks, switch remote to SSH and retry.
   - If SSH returns `Permission denied (publickey)`, generate key, show public key, wait for user to add key in GitHub, retry.
6. Push protection fallback:
   - If GH013 / secret scanning blocks push, run the runbook section for secret cleanup and history sanitization.
   - Keep a pre-rewrite backup branch (example: `backup/pre-secret-rewrite`).
7. Verify:
   - `git status --short --branch`
   - `git ls-remote --heads origin master`
8. Documentation:
   - Update snapshot in [`GITHUB_SYNC_RUNBOOK.md`](/D:/cursor1/Radish/Radish/Radish/radish-coach-app/GITHUB_SYNC_RUNBOOK.md)
   - Update local-only sensitive backup under `local_private/` (must remain untracked).

## Canonical Reference
- Full details: [`GITHUB_SYNC_RUNBOOK.md`](/D:/cursor1/Radish/Radish/Radish/radish-coach-app/GITHUB_SYNC_RUNBOOK.md)
