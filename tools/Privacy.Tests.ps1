#requires -Version 7.2
# Run in a separate pwsh process. All fixtures and commits live in a disposable repository.
$ErrorActionPreference = 'Stop'
$source = Split-Path $PSScriptRoot
$parent = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$dir = Join-Path $parent ('workstation-test-' + [guid]::NewGuid().ToString('N'))
$script:passed = 0

function Run-Git {
    & git @args | Out-Null
    if ($LASTEXITCODE) { throw "fixture git failed: $($args[0])" }
}

function Assert-Gate($Label, $Expected, $Command, $InputText = '') {
    $parameters = $Command[1..($Command.Count-1)]
    $output = ($InputText | & $Command[0] @parameters 2>&1 | Out-String)
    if ($LASTEXITCODE -ne $Expected -or $output -notmatch 'Privacy (OK|blocked)' -or
        $output.Contains($canary)) { throw "Failed: $Label ($LASTEXITCODE)" }
    $script:passed++
}
function Assert-Scan($Label, $Expected) {
    Assert-Gate $Label $Expected (@('pwsh','-NoProfile','-File','tools/Test-Privacy.ps1') + $args)
}

New-Item -ItemType Directory -Path $dir | Out-Null
Push-Location $dir
try {
    foreach ($key in (Get-ChildItem Env: | Where-Object Name -Match '^(GIT_|GITHUB_REF$)')) {
        Remove-Item -LiteralPath "Env:$($key.Name)"
    }
    $env:GIT_CONFIG_NOSYSTEM = '1'
    $env:GIT_CONFIG_GLOBAL = Join-Path $dir 'no-config'
    Run-Git init -q -b main
    if ((Get-Item (git rev-parse --show-toplevel)).FullName -ne $dir) { throw 'wrong fixture root' }
    Run-Git config user.name Fixture
    Run-Git config user.email ('fixture' + '@' + 'users.noreply.github.com')
    Run-Git config core.autocrlf false
    Copy-Item -LiteralPath "$source/tools","$source/.githooks" -Destination . -Recurse
    if (!$IsWindows) { chmod +x .githooks/* }
    Run-Git config core.hooksPath .githooks
    $canary = 'fixture-' + [guid]::NewGuid().ToString('N')
    $address = $canary + '@' + 'example.invalid'
    $good = 'codex://open https://example.org ' + [guid]::NewGuid()
    Set-Content sample.md $good
    Run-Git add sample.md
    Run-Git commit -qm clean
    Assert-Scan 'missing production baseline' 1 History
    # Pin only the disposable copy. The fixture history deliberately has a private legacy blob.
    $root = git rev-parse HEAD
    Set-Content sample.md $address
    Run-Git add sample.md
    $legacy = git commit-tree (git write-tree) -p $root -m legacy
    if ($LASTEXITCODE -or $legacy -notmatch '^[0-9a-f]{40}$') { throw 'fixture baseline failed' }
    Run-Git update-ref HEAD $legacy $root
    $scanner = Get-Content tools/Test-Privacy.ps1 -Raw
    $scanner.Replace('f45e6ba1032669aca6dc00db473428135f7c90c8', $legacy) |
        Set-Content tools/Test-Privacy.ps1 -NoNewline
    Assert-Scan 'baseline only' 0 History
    Assert-Scan 'legacy still blocked in index' 1 Index
    Assert-Scan 'legacy still blocked on disk' 1 Worktree
    $inherited = git commit-tree (git write-tree) -p HEAD -m inherited
    Set-Content sample.md $good
    Run-Git add sample.md
    Run-Git commit -qm cleaned
    Assert-Scan 'clean history' 0 History
    Run-Git tag -a checked -m clean
    Run-Git tag -a flagged -m $address
    $env:GITHUB_REF = 'refs/tags/checked'
    Assert-Scan 'clean tag' 0 History
    $env:GITHUB_REF = 'refs/tags/flagged'
    Assert-Scan 'private tag' 1 History
    Remove-Item Env:GITHUB_REF
    Set-Content .git/shallow $legacy -Encoding ascii -NoNewline
    try { Assert-Scan 'shallow checkout' 1 History }
    finally { Remove-Item -LiteralPath .git/shallow }
    Remove-Item -LiteralPath sample.md
    Assert-Scan 'unstaged deletion' 0 Worktree
    Set-Content sample.md $good
    New-Item -ItemType Directory -Path dotfiles/vscode | Out-Null
    Set-Content dotfiles/vscode/CHEATSHEET.html '<h1>Keys</h1>'
    Assert-Scan 'retired offline reference' 1 Worktree
    Remove-Item -LiteralPath dotfiles/vscode/CHEATSHEET.html
    New-Item -ItemType Directory -Path dotfiles/local/src/im-select | Out-Null
    Set-Content dotfiles/local/src/im-select/im-select.c $good
    Assert-Scan 'retired input helper' 1 Worktree
    Remove-Item -LiteralPath dotfiles/local/src/im-select/im-select.c
    New-Item -ItemType Directory -Path dotfiles/emacs | Out-Null
    Set-Content dotfiles/emacs/CHEATSHEET.html $address
    Assert-Scan 'private offline reference' 1 Worktree
    Remove-Item -LiteralPath dotfiles/emacs/CHEATSHEET.html
    Set-Content other.html $good
    Assert-Scan 'unreviewed HTML' 1 Worktree
    Remove-Item -LiteralPath other.html
    foreach ($subdir in 'dotfiles/emacs/lisp','tests/emacs','dotfiles/local/src/emacs-ime','dotfiles/local/src/emacs-frame',
                         'dotfiles/local/src/emacs-launch') {
        New-Item -ItemType Directory -Path $subdir | Out-Null
    }
    $sources = 'dotfiles/emacs/early-init.el','dotfiles/emacs/init.el','dotfiles/emacs/lisp/my-edit.el',
        'dotfiles/emacs/CHEATSHEET.html','tests/emacs/my-config-tests.el','dotfiles/local/src/emacs-ime/emacs-ime.c',
        'dotfiles/local/src/emacs-frame/emacs-frame.c','dotfiles/local/src/emacs-launch/emacs-launch.c'
    foreach ($file in $sources) { Set-Content -LiteralPath $file -Value $good }
    Assert-Scan 'Emacs sources' 0 Worktree
    Run-Git add @sources
    Assert-Scan 'staged Emacs sources' 0 Index
    Run-Git rm -q --cached @sources
    Set-Content dotfiles/emacs/init.el $address
    Assert-Scan 'private Emacs configuration' 1 Worktree
    foreach ($file in $sources) { Remove-Item -LiteralPath $file }

    # Simulate the filename migration only in the disposable copy.
    $fixtureScanner = Get-Content tools/Test-Privacy.ps1 -Raw
    foreach ($case in @(
        @('dotfiles/emacs/lisp/ws-edit.el', $good, 0),
        @('tests/emacs/ws-config-tests.el', $good, 0),
        @('dotfiles/emacs/lisp/ws-edit.el', $address, 1),
        @('dotfiles/emacs/lisp/ws-unlisted.el', $good, 1)
    )) {
        $file, $content, $expected = $case
        Set-Content -LiteralPath $file -Value $content
        Run-Git add $file
        $tree = git write-tree
        if ($LASTEXITCODE) { throw 'fixture tree failed' }
        $snapshot = git commit-tree $tree -p HEAD -m previous
        if ($LASTEXITCODE -or $snapshot -cnotmatch '^[0-9a-f]{40}$') { throw 'fixture snapshot failed' }
        Run-Git tag "previous-$snapshot" $snapshot
        $env:GITHUB_REF = "refs/tags/previous-$snapshot"
        try {
            if (!$expected) {
                Assert-Scan 'retired name on disk' 1 Worktree
                Assert-Scan 'retired name in index' 1 Index
                Assert-Scan 'retired name outside known snapshots' 1 History
            }
            $fixtureScanner.Replace('9042c358bf44927f8b7be04989d406d15a73c85c', $snapshot) |
                Set-Content tools/Test-Privacy.ps1 -NoNewline
            Assert-Scan 'known snapshot still checks names and contents' $expected History
        } finally {
            Remove-Item Env:GITHUB_REF
            Set-Content tools/Test-Privacy.ps1 $fixtureScanner -NoNewline
        }
        Run-Git rm -q --cached $file
        Remove-Item -LiteralPath $file
    }
    foreach ($file in 'other.el','dotfiles/emacs/custom.el','dotfiles/emacs/lisp/my-test.elc','dotfiles/local/src/emacs-ime/emacs-ime.dll',
                      'dotfiles/local/src/emacs-frame/emacs-frame.dll','dotfiles/local/src/emacs-frame/other.c',
                      'dotfiles/local/src/emacs-launch/emacs.exe','dotfiles/local/src/emacs-launch/emacs.com',
                      'dotfiles/local/src/emacs-launch/other.c') {
        Set-Content -LiteralPath $file -Value $good
        Assert-Scan 'unmanaged Emacs file' 1 Worktree
        Remove-Item -LiteralPath $file
    }
    New-Item -ItemType Directory -Path .agents/skills/win-manage-pkg | Out-Null
    Set-Content .agents/skills/win-manage-pkg/shim.c 'int main(void) { return 0; }'
    Assert-Scan 'shim source' 0 Worktree
    Set-Content .agents/skills/win-manage-pkg/shim.c $address
    Assert-Scan 'private shim source' 1 Worktree
    Remove-Item -LiteralPath .agents/skills/win-manage-pkg/shim.c
    Assert-Gate 'message hook' 1 @('git','commit','--allow-empty','-qm',$address)
    Set-Content sample.md $address
    Run-Git add sample.md
    Set-Content sample.md $good
    Assert-Gate 'staged content despite clean disk' 1 @('git','hook','run','pre-commit')
    Run-Git add sample.md
    Run-Git hook run pre-commit
    Set-Content sample.md @(('    __zoxide_old' + 'pwd' + ' = cwd'), ('For example, c' + ':\tools\fzf.exe or etc.'))
    Assert-Scan 'public Lua examples' 0 File sample.md
    $cases = @(
        ('__zoxide_old' + 'pwd = ' + $canary),
        ('c' + ':\tools\fzf.exe.' + $canary),
        ('C:' + '\' + 'Users\' + $canary),
        ('user' + 'name=' + $canary),
        ('192.0.' + '2.10'),
        ('DESKTOP' + '-ABCDEFG'),
        ('gh' + 'p_' + $canary),
        ('password' + ': ' + $canary),
        ('Windows Registry' + ' Editor Version 5.00'),
        ('abc' + [char]0 + $canary)
    )
    foreach ($value in $cases) {
        Set-Content sample.md $value
        Assert-Scan 'private content' 1 File sample.md
    }
    Set-Content sample.reg $good
    Assert-Scan 'forbidden extension' 1 File sample.reg
    Assert-Scan 'missing input' 1 File absent.md
    Set-Content sample.md ('a' * (1MB + 1))
    Assert-Scan 'size limit' 1 File sample.md
    Set-Content sample.md $good
    Run-Git add -f sample.reg
    Assert-Scan 'forced private extension' 1 Index
    Run-Git rm -q --cached sample.reg
    Run-Git config user.email $address
    Assert-Scan 'private author metadata' 1 Message sample.md
    Run-Git config user.email ('fixture' + '@' + 'users.noreply.github.com')
    if ($IsWindows) {
        $original = $env:COMPUTERNAME
        try {
            Set-Item Env:COMPUTERNAME $canary
            Set-Content sample.md $canary
            Assert-Scan 'local identifier' 1 File sample.md
        } finally { Set-Item Env:COMPUTERNAME $original }
    }
    # Plumbing creates a simulated imported history, without publishing any refs.
    Set-Content sample.md $address
    Run-Git add sample.md
    $bad = git commit-tree (git write-tree) -p HEAD -m imported
    $tip = git commit-tree (git rev-parse 'HEAD^{tree}') -p $bad -m cleaned
    $zero = '0' * 40
    $push = @('git','hook','run','--to-stdin=push.txt','pre-push')
    "refs/heads/main $(git rev-parse HEAD) refs/heads/main $zero" | Set-Content push.txt
    Assert-Gate 'clean push' 0 $push
    "refs/heads/test $tip refs/heads/test $zero" | Add-Content push.txt
    Assert-Gate 'second ref contains deleted private data' 1 $push
    $tree = git rev-parse 'HEAD^{tree}'
    $diverged = git commit-tree $tree -p $root -m diverged
    $unrelated = git commit-tree $tree -m unrelated
    $message = git commit-tree $tree -p HEAD -m $address
    $merged = git commit-tree $tree -p HEAD -p $message -m merge
    foreach ($case in @(
        @('before baseline', $root),
        @('diverged before baseline', $diverged),
        @('unrelated history', $unrelated),
        @('inherited private file', $inherited),
        @('private commit message', $message),
        @('merged private side branch', $merged)
    )) {
        if ($case[1] -notmatch '^[0-9a-f]{40}$') { throw 'invalid fixture commit' }
        "refs/heads/test $($case[1]) refs/heads/test $zero" | Set-Content push.txt
        Assert-Gate $case[0] 1 $push
    }
    Rename-Item tools/Test-Privacy.ps1 unavailable.ps1
    git hook run pre-commit *> $null
    if (!$LASTEXITCODE) { throw 'missing scanner must block commit' }
    $script:passed++
    Write-Host "Passed $script:passed privacy checks"
} finally {
    Pop-Location
    $resolved = (Get-Item -LiteralPath $dir -Force)
    if ($resolved.FullName -eq $dir -and $resolved.Parent.FullName -eq $parent.TrimEnd('\','/') -and
        $resolved.Name -match '^workstation-test-[a-f0-9]{32}$' -and !$resolved.LinkType) {
        Remove-Item -LiteralPath $dir -Recurse -Force
    }
}

# Do not propagate the expected hook failure to the Actions PowerShell wrapper.
exit 0
