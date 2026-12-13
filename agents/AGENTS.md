# Global DSH conventions

## Windows ACL recovery

- Every ACL-recovery artifact lives under `%USERPROFILE%\.dsh\acl-recovery`. Never create a `*-acl-recovery` directory beside a workspace.
- Run repairs through `%USERPROFILE%\.dsh\skills\diagnose-windows-sandbox-acl\scripts\dsh-acl-recovery.ps1` with `-Path` and `-AllowRoot`; it owns the layout and records each run. Inspect, trim, or roll back with `-List`, `-Prune`, and `-Restore` instead of editing that tree by hand.

## Windows sandbox: Low integrity

- Workspace trees the sandbox grants write access to are labeled Low integrity; binaries built there inherit the label and run at Low even when launched from Explorer. Low processes cannot reach the Medium shell, so tray icons (`Shell_NotifyIcon`), COM and drag/drop fail with `ERROR_ACCESS_DENIED` (5); the same no-write-up blocks `%TEMP%` when the sandbox is not granting it, so scratch files belong in the workspace. Check `icacls <file>` for `Mandatory Label\Low`, not just `whoami /groups`: a different launcher cannot outrun a file label. Mechanism, boundary and workarounds: `%USERPROFILE%\.dsh\skills\diagnose-windows-sandbox-acl\SKILL.md`, section "Low integrity labels".

## Approvals and process launches

- A task that will need more than a couple of out-of-workspace writes or non-sandboxed launches: ask once to switch the session to full access instead of escalating command by command. Reads outside the workspace are allowed under workspace-write, so they do not need the switch.
- Launch a windowed program with `-RedirectStandardOutput` and `-RedirectStandardError`; otherwise the tool call holds the inherited pipe and blocks until timeout.

## PowerShell and native command output

- `git` / `gh` write progress and success messages to stderr. PowerShell wraps stderr from native commands in red `NativeCommandError` text even when the command succeeded, so judge success by `$LASTEXITCODE`, not by colour (`gh issue close`, `git bundle verify` and `git push` all exit 0 while looking failed).

## CI logs (GitHub CLI)

- `gh run view --log-failed` downloads into `%USERPROFILE%\.cache\gh`, which the sandbox denies. Set `$env:XDG_CACHE_HOME` to a writable path in the workspace (for example `build\gh-cache`) before reading a run's log.

## Environment problems

- When an environment state blocks the task, name the component that sets it (sandbox, scheduled task, service, GPO) and what changing it would break; do not stop at a workaround.

## Session logs and DSH sources

- Transcripts: `%USERPROFILE%\.dsh\sessions\<workspace>\<session-id>\session.v4.jsonl.zstd`; `7z x` extracts them (7-Zip 26+). Grep `app.asar` instead of reading it: it is one 209 MB file and `read` refuses it.

## Probing Windows UI

- Use the bundled Python (`load_workspace_dependencies`) with `ctypes` and `Pillow` for Win32 UI and registry probes. `Add-Type` compiles with csc through pipes and hangs under the sandbox; `Get-CimInstance` is denied. Registry reads still work (for example `HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0`).
- Put scratch files under the workspace's ignored `build/`: repo checks that walk the tree (UTF-8, dead API) also see untracked files.
- For native chrome the app's own `--shot` cannot render (menus, dialogs, IME candidate), use the `visual-probe` skill.
