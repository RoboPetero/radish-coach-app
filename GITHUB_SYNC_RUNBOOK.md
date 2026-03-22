# GitHub Sync Runbook (radish-coach-app)

## 1) Repository Identity
- Local path: `D:\cursor1\Radish\Radish\Radish\radish-coach-app`
- GitHub HTTPS: `https://github.com/RoboPetero/radish-coach-app.git`
- GitHub SSH: `git@github.com:RoboPetero/radish-coach-app.git`
- Web URL: `https://github.com/RoboPetero/radish-coach-app`
- Default branch: `master`

## 2) Current Snapshot (2026-03-22)
- Current branch: `master`
- HEAD: `0a62528` (`chore: initialize sanitized repository history`)
- Remote tracking: `master -> origin/master`
- Local backup branch kept for pre-rewrite history:
  - `backup/pre-secret-rewrite` at `daed295`

## 3) One-Command Intent Mapping
If user says only "sync to GitHub" or "\u540c\u6b65\u5230GitHub", agent must execute this full flow:
1. Inspect.
2. Commit pending changes (unless explicitly forbidden by user).
3. Configure/check remote.
4. Push.
5. Handle auth and push-protection failures.
6. Verify remote result.
7. Update this runbook snapshot.

## 4) Standard Workflow
```powershell
cd D:\cursor1\Radish\Radish\Radish\radish-coach-app

git status --short --branch
git remote -v
git branch -vv
git log --oneline -n 5
```

If there are local changes and user did not say "do not commit":
```powershell
git add -A
git commit -m "chore: sync latest local changes"
```

Ensure remote:
```powershell
# if origin missing
git remote add origin git@github.com:RoboPetero/radish-coach-app.git
# or
git remote add origin https://github.com/RoboPetero/radish-coach-app.git
```

Push:
```powershell
git push -u origin master
```

Verify:
```powershell
git status --short --branch
git ls-remote --heads origin master
```

## 5) Failure Playbook

### A) HTTPS push hangs or asks credentials
- Switch to SSH:
```powershell
git remote set-url origin git@github.com:RoboPetero/radish-coach-app.git
git push -u origin master
```

### B) `Host key verification failed`
```powershell
$env:GIT_SSH_COMMAND='ssh -o StrictHostKeyChecking=accept-new'
git push -u origin master
```

### C) `Permission denied (publickey)`
1. Generate SSH key:
```powershell
cmd /c "ssh-keygen -t ed25519 -C RoboPetero@github -f %USERPROFILE%\.ssh\id_ed25519 -N """
```
2. Show public key to user:
```powershell
Get-Content $HOME\.ssh\id_ed25519.pub
```
3. User adds key at: `https://github.com/settings/keys`
4. Retry push.

### D) GH013 / Push Protection (secret detected)
This repo has already encountered this once. Required handling:
1. Remove exposed secrets from current code.
2. Keep a backup branch before rewrite:
```powershell
git branch backup/pre-secret-rewrite
```
3. Rewrite branch as sanitized root snapshot:
```powershell
git checkout --orphan sanitized-master
git add -A
git commit -m "chore: initialize sanitized repository history"
git branch -M master
```
4. Force push sanitized branch:
```powershell
git push -u origin master --force
```

## 6) Sensitive Data Management Policy
- Never commit cloud keys/tokens in source code.
- Runtime secrets must come from server/config center/environment.
- Keep local-only backup records under `local_private/` (gitignored).
- Reference local backup doc:
  - `local_private/SENSITIVE_HISTORY_BACKUP.md`

## 7) Post-Sync Checklist
1. `git status` clean.
2. Local branch tracks `origin/master`.
3. Remote head matches local head.
4. If any secret cleanup was done, update:
   - this runbook snapshot
   - `local_private/SENSITIVE_HISTORY_BACKUP.md` (local only)
