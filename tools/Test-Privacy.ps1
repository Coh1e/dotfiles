#requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Position=0, Mandatory)]
    [ValidateSet('Index','Message','Push','History','File','Worktree')]
    [string]$Mode,
    [Parameter(Position=1)]
    [string]$Path
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$seen = [Collections.Generic.HashSet[string]]::new()
$limit = 1MB
# Audited legacy history (34 commits). Never derive this from a moving ref.
$baseline = 'f45e6ba1032669aca6dc00db473428135f7c90c8'
# Only these snapshots used the previous Emacs filenames. Their blobs are still checked.
$oldEmacsCommits = @(
    '9042c358bf44927f8b7be04989d406d15a73c85c'
    'e8ef36f04a1df9502b4de9218f3c0c043b98bfcf'
    '51ccf7e2ec38e01cc73405c10457ed41c85c373b'
)
# Retired paths are valid only in these snapshots. All blobs still undergo inspection.
$retiredPathCommits = @(
    'e46aaf2e9a7c869f1c232720927909a4b5961f10'
    '308c02dade67cd877084be318a1ffb6f93997b48'
    '3c216eae9621d8b4ff78fbab93c70eca034830a4'
    'e62b3eb0b1cd1c3cc4a1d935123af46cd93ef251'
    '75555a7d16874b91216d527eca8757d199b3cd9c'
    '9c5ee2bb1ca14ecfc887a0c93c2a600ac7f140f3'
    '51ccf7e2ec38e01cc73405c10457ed41c85c373b'
    'e8ef36f04a1df9502b4de9218f3c0c043b98bfcf'
    '9042c358bf44927f8b7be04989d406d15a73c85c'
    'dc63a992adac80fdca046c608f24273fe0b571bc'
    'f9ac0720ed69c8d4ba8cb2a70935af932d5afef6'
    '66691ea332dbb4b1d205bd07705d63ac200f4941'
    '923f0d9d849a7a1429ef96e337bc353f99135302'
    '16216b68a928c6fbbc42dbef86b46352b7283394'
)
$script:location = 'input'
$script:reason = 'incomplete check'

function Deny([string]$Why) {
    $script:reason = $Why
    throw 'blocked'
}

# Keep Git stderr, raw paths and matched text out of public build logs.
function Read-Git {
    $info = [Diagnostics.ProcessStartInfo]::new('git')
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = $utf8
    $info.Environment['GIT_NO_REPLACE_OBJECTS'] = '1'
    foreach ($arg in $args) { $info.ArgumentList.Add($arg) }
    $process = [Diagnostics.Process]::Start($info)
    try {
        $errors = $process.StandardError.ReadToEndAsync()
        $result = $process.StandardOutput.ReadToEnd()
        $process.WaitForExit()
        if ($process.ExitCode -ne 0 -or $errors.Result) { Deny 'git read error' }
        return $result
    } finally { $process.Dispose() }
}

$rules = [ordered]@{
    'private path' = '(?i)(?:\b(?![c]:[\\]tools[\\]fzf\.exe(?:\)\.| or etc\.))[a-z]:[/\\]|[/\\](?:users|home|documents and settings)[/\\]|\\\\[a-z0-9_.-]+\\|file:/{2}|%5c(?:users)%5c)'
    'email' = '(?i)[\w.+%-]+@[\w.-]+\.[a-z]{2,}'
    'network address' = '(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])|(?i)\b(?:[0-9a-f]{2}[:-]){5}[0-9a-f]{2}\b|(?i)\b(?:[0-9a-f]{1,4}:){2,7}:?[0-9a-f]{1,4}\b|(?i)\b[0-9a-f]{1,4}::[0-9a-f:]+\b'
    'device identity' = '(?i)\b(?:DESKTOP|LAPTOP)-[a-z0-9]{5,}\b|\bS-1-5-21-\d+-\d+-\d+'
    'private field' = '(?im)(?:user[_-]?name|computername|hostname|machineguid|device[_-]?id|serialnumber|password|passwd|(?!(?<=__zoxide_old)pwd[ ]= cwd\r?$)pwd|secret|token|api[_-]?key|access[_-]?key|authorization|cookie|用户名|计算机名|设备名称|密码)["''\s]*[:=]\s*["'']?[^\s"'';,]+'
    'credential' = '(?i)-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----|\b(?:gh[pousr]_|github_pat_|sk-|xox[baprs]-)[\w-]{12,}|\b(?:AKIA|ASIA)[A-Z0-9]{16}|\bbearer\s+\S{8,}|://[^/\s]+:[^/\s]+@|\beyJ[\w-]{8,}\.[\w-]+\.[\w-]+'
    'raw export' = '(?i)Windows Registry Editor\s+Version|(?m)^REGEDIT4|<Objs\s+Version=|oid sha256:[a-f0-9]{64}'
    'opaque data' = '[A-Za-z0-9+/=_-]{256,}'
}
if ($IsWindows) {
    foreach ($value in $env:USERNAME, $env:COMPUTERNAME) {
        if ($value -and $value.Length -ge 3) {
            $rules["local identity $($rules.Count)"] = '(?i)(?<![\p{L}\p{N}])' + [regex]::Escape($value) + '(?![\p{L}\p{N}])'
        }
    }
}
function Check-Text([string]$Value) {
    if ($Value -match '[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\ufffd]') { Deny 'binary or invalid text' }
    foreach ($rule in $rules.GetEnumerator()) {
        if ([regex]::IsMatch($Value, $rule.Value, 'None', [timespan]::FromSeconds(2))) {
            Deny $rule.Key
        }
    }
}

function Check-Name([string]$Name, [bool]$OldEmacsSnapshot = $false, [bool]$RetiredPaths = $false) {
    Check-Text $Name
    if ($Name -match '[\r\n\t\\]|(?:^|/)(?:\.env|\.local|\.ssh|\.aws|\.vscode|\.idea|logs?|backups?|reports?|diagnostics?|private|runtime|snapshots?|temp|secrets?|credentials?|exports?|screenshots?|dumps?)(?:[./_-]|$)|\.(?:local|log|reg|bak|dmp|pem|key|pfx|zip|csv|tsv|db|png|jpe?g|pdf)\.|(?:^|/)(?:id_rsa|id_ed25519|known_hosts|authorized_keys)\b') {
        Deny 'private filename'
    }
    if ($RetiredPaths -and $Name -cin 'dotfiles/vscode/CHEATSHEET.html', 'dotfiles/local/src/im-select/im-select.c') {
        return
    }
    if ($OldEmacsSnapshot -and $Name -cmatch '^(?:dotfiles/emacs/lisp/ws-(?:appearance|core|edit|input|navigation|review)\.el|tests/emacs/ws-(?:config|input|review)-tests\.el)$') {
        return
    }
    if ($Name -cnotmatch '^(?:\.gitignore|\.gitattributes|\.agents/skills/win-manage-pkg/shim\.c|tests/emacs/my-[a-z-]+-tests\.el|dotfiles/(?:emacs/CHEATSHEET\.html|emacs/(?:(?:early-)?init|lisp/my-[a-z-]+)\.el|clink/(?:clink_settings|start\.cmd|scripts/[^/]+\.lua)|fastfetch/config\.jsonc|local/(?:bin/[^/]+\.cmd|src/(?:emacs-ime/emacs-ime|emacs-frame/emacs-frame|emacs-launch/emacs-launch)\.c))|\.githooks/(?:pre-commit|pre-merge-commit|commit-msg|pre-push)|LICENSE|.+\.(?:md|ps1|psm1|psd1|yml|yaml|json|sh|txt))$') {
        Deny 'unreviewed file type'
    }
}

function Check-Local([string]$File) {
    $item = Get-Item -Force -LiteralPath $File
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { Deny 'link' }
    if ($item.Length -gt $limit) { Deny 'oversized file' }
    Check-Text ($utf8.GetString([IO.File]::ReadAllBytes($item.FullName)))
}

function Check-Entries([string]$Entries, [string]$Label, [bool]$OldEmacsSnapshot = $false, [bool]$RetiredPaths = $false) {
    $i = 0
    foreach ($row in $Entries.Split([char]0, [StringSplitOptions]::RemoveEmptyEntries)) {
        $i++
        $script:location = "$Label entry $i"
        if ($row -cnotmatch '^100(?:644|755) (?:blob )?([0-9a-f]{40,64})(?: 0)?\t([\s\S]+)$') {
            Deny 'link, submodule or unresolved entry'
        }
        $id, $name = $Matches[1], $Matches[2]
        Check-Name $name $OldEmacsSnapshot $RetiredPaths
        if ($seen.Add($id)) {
            if ([long](Read-Git cat-file -s $id) -gt $limit) { Deny 'oversized blob' }
            Check-Text (Read-Git cat-file blob $id)
        }
    }
}

function Check-Metadata([string]$Text) {
    # Narrow exceptions for public GitHub aliases in Git identity fields only.
    $clean = $Text -replace '(?im)^((?:author|committer|tagger) [^<\r\n]+)<(?:[a-z0-9+._\[\]-]+@users\.noreply\.github\.com|noreply@github\.com)> (?=\d+ [+-]\d{4}\r?$)', '$1'
    Check-Text $clean
}

function Check-History([string]$Tip) {
    if ((Read-Git rev-parse --is-shallow-repository).Trim() -ne 'false') { Deny 'shallow history' }
    if ((Read-Git cat-file -t $Tip).Trim() -eq 'tag') {
        Check-Metadata (Read-Git cat-file tag $Tip)
        if ((Read-Git cat-file -p $Tip) -notmatch '(?m)^type commit$') { Deny 'unsupported tag' }
    }
    $script:location = 'history baseline'
    if ($baseline -cnotmatch '^[a-f0-9]{40}$' -or
        (Read-Git rev-parse --verify "$baseline^{commit}").Trim() -cne $baseline) {
        Deny 'invalid baseline'
    }
    $commit = (Read-Git rev-parse --verify "$Tip^{commit}").Trim()
    if ((Read-Git merge-base $baseline $commit).Trim() -cne $baseline) {
        Deny 'baseline is not an ancestor'
    }
    # Include merged side branches and check each full snapshot, even after a revert.
    $range = Read-Git rev-list "$baseline..$commit"
    foreach ($id in $range.Split([char]10, [StringSplitOptions]::RemoveEmptyEntries)) {
        if (!$seen.Add($id)) { continue }
        $label = $id.Substring(0, 10)
        $script:location = "$label metadata"
        Check-Metadata (Read-Git cat-file commit $id)
        Check-Entries (Read-Git ls-tree -rz $id) $label ($oldEmacsCommits -ccontains $id) ($retiredPathCommits -ccontains $id)
    }
}

try {
    if ($Mode -eq 'File') {
        Check-Name ([IO.Path]::GetFileName($Path))
        Check-Local $Path
    } else {
        $root = (Read-Git rev-parse --show-toplevel).Trim()
        if (!(Test-Path -LiteralPath $root) -or (Get-Item $root).FullName -ne (Get-Location).Path -or
            (Get-Item $root).FullName -ne (Split-Path $PSScriptRoot)) { Deny 'wrong repository' }
        switch ($Mode) {
            Index { Check-Entries (Read-Git ls-files --stage -z) 'index' }
            Message {
                Check-Local $Path
                foreach ($role in 'AUTHOR','COMMITTER') {
                    Check-Metadata ($role.ToLowerInvariant() + ' ' + (Read-Git var "GIT_${role}_IDENT").Trim())
                }
            }
            Worktree {
                $i = 0
                # The index still lists tracked files removed from the working tree.
                $deleted = (Read-Git ls-files -z --deleted).Split([char]0, [StringSplitOptions]::RemoveEmptyEntries)
                foreach ($name in (Read-Git ls-files -z --cached --others --exclude-standard).Split([char]0, [StringSplitOptions]::RemoveEmptyEntries)) {
                    $i++
                    $script:location = "worktree entry $i"
                    if ($deleted -ccontains $name -and !(Test-Path -LiteralPath $name -ErrorAction Stop)) { continue }
                    Check-Name $name
                    Check-Local $name
                }
            }
            History {
                $tip = if ($env:GITHUB_REF -like 'refs/tags/*') { $env:GITHUB_REF } else { 'HEAD' }
                if ($env:GITHUB_REF) { Check-Text $env:GITHUB_REF }
                Check-History $tip
            }
            Push {
                while ($null -ne ($line = [Console]::ReadLine())) {
                    if ($line -cnotmatch '^(\S+) ([a-f0-9]{40,64}) (\S+) [a-f0-9]{40,64}$') { Deny 'invalid push input' }
                    $id, $ref = $Matches[2], $Matches[3]
                    Check-Text $ref
                    if ($id -notmatch '^0+$') { Check-History $id }
                }
            }
        }
    }
    Write-Host "Privacy OK ($Mode)"
} catch {
    [Console]::Error.WriteLine("Privacy blocked ($Mode, $script:location): $script:reason")
    exit 1
}
