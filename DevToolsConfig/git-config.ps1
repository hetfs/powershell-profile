#!/usr/bin/env pwsh
# ============================================================
# Git Configuration Bootstrap
# ============================================================
#
# Author: Fredaw Lomdo
# Shared by:
#   https://github.com/hetfs/pwsh-config
#   https://github.com/hetfs/powershell-profile
#
# Description:
# Standalone Git configuration for Windows and PowerShell 7+.
# Configures Git identity, sensible defaults, optional Delta
# integration, and productivity aliases.
#
# Usage:
#   .\git-config.ps1
#   .\git-config.ps1 -CheckOnly
#   .\git-config.ps1 -Reset
#   .\git-config.ps1 -Quiet
#   .\git-config.ps1 -Help
#
# ============================================================

[CmdletBinding()]
param(
    [switch]$Reset,
    [switch]$CheckOnly,
    [switch]$Quiet,
    [switch]$Help
)

$Script:QuietMode = $Quiet

# ============================================================
# Logging
# ============================================================

function Write-GitInfo {
    param([string]$Message)

    if (-not $Script:QuietMode) {
        Write-Host "[INFO] $Message" -ForegroundColor Cyan
    }
}

function Write-GitSuccess {
    param([string]$Message)

    if (-not $Script:QuietMode) {
        Write-Host "[OK]   $Message" -ForegroundColor Green
    }
}

function Write-GitWarning {
    param([string]$Message)

    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Write-GitFailure {
    param([string]$Message)

    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

# ============================================================
# Command Detection
# ============================================================

function Test-GitCommand {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Update-SessionPath {
    $machinePath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::Machine
    )

    $userPath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::User
    )

    $paths = @(
        $machinePath -split ';'
        $userPath -split ';'
        $env:Path -split ';'
    ) | Where-Object { $_ } | Select-Object -Unique

    $env:Path = $paths -join ';'
}

# ============================================================
# WinGet Installation
# ============================================================

function Install-WinGetPackage {
    param(
        [Parameter(Mandatory)]
        [string]$PackageId,

        [Parameter(Mandatory)]
        [string]$DisplayName
    )

    if (-not (Test-GitCommand -Name 'winget')) {
        Write-GitWarning 'WinGet is unavailable. Install the package manually.'
        return $false
    }

    Write-GitInfo "Installing $DisplayName..."

    & winget install `
        --id $PackageId `
        --exact `
        --silent `
        --accept-package-agreements `
        --accept-source-agreements

    if ($LASTEXITCODE -ne 0) {
        Write-GitWarning "WinGet could not install $DisplayName."
        return $false
    }

    Update-SessionPath

    Write-GitSuccess "$DisplayName installation completed."
    return $true
}

function Ensure-Git {
    if (Test-GitCommand -Name 'git') {
        Write-GitSuccess 'Git is available.'
        return $true
    }

    Write-GitWarning 'Git was not found.'

    if (-not (Install-WinGetPackage `
        -PackageId 'Git.Git' `
        -DisplayName 'Git')) {
        return $false
    }

    if (Test-GitCommand -Name 'git') {
        return $true
    }

    Write-GitWarning 'Git was installed, but this session cannot find it.'
    Write-GitWarning 'Restart PowerShell and run this script again.'

    return $false
}

function Ensure-Delta {
    if (Test-GitCommand -Name 'delta') {
        Write-GitSuccess 'Delta is available.'
        return $true
    }

    Write-GitInfo 'Delta is not installed.'

    if (-not (Install-WinGetPackage `
        -PackageId 'dandavison.delta' `
        -DisplayName 'Delta')) {
        Write-GitWarning 'Continuing without Delta.'
        return $false
    }

    if (Test-GitCommand -Name 'delta') {
        return $true
    }

    Write-GitWarning 'Delta was installed but is not available in this session.'
    return $false
}

# ============================================================
# Git Command Helpers
# ============================================================

function Set-GitConfig {
    param(
        [Parameter(Mandatory)]
        [string]$Key,

        [Parameter(Mandatory)]
        [string]$Value
    )

    & git config --global --replace-all $Key $Value

    if ($LASTEXITCODE -ne 0) {
        throw "Failed to configure Git setting: $Key"
    }
}

function Get-GitConfig {
    param(
        [Parameter(Mandatory)]
        [string]$Key
    )

    $value = & git config --global --get $Key 2>$null

    if ($LASTEXITCODE -ne 0) {
        return $null
    }

    return ($value | Select-Object -First 1)
}

# ============================================================
# Git Identity
# ============================================================

function Set-GitIdentity {
    $currentName = Get-GitConfig -Key 'user.name'
    $currentEmail = Get-GitConfig -Key 'user.email'

    if ($currentName -and $currentEmail -and -not $Reset) {
        Write-GitInfo 'Current Git identity:'

        Write-Host "  Name:  $currentName"
        Write-Host "  Email: $currentEmail"

        $choice = Read-Host 'Keep this identity? [Y/n]'

        if ([string]::IsNullOrWhiteSpace($choice) -or
            $choice -match '^(y|yes)$') {
            Write-GitSuccess 'Existing Git identity retained.'
            return
        }
    }

    do {
        $gitName = (Read-Host 'Enter your Git user name').Trim()

        if ([string]::IsNullOrWhiteSpace($gitName)) {
            Write-GitWarning 'Git user name cannot be empty.'
        }
    } while ([string]::IsNullOrWhiteSpace($gitName))

    $emailPattern = '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'

    do {
        $gitEmail = (Read-Host 'Enter your Git email').Trim()

        if ($gitEmail -notmatch $emailPattern) {
            Write-GitWarning 'Enter a valid email address.'
        }
    } while ($gitEmail -notmatch $emailPattern)

    Set-GitConfig -Key 'user.name' -Value $gitName
    Set-GitConfig -Key 'user.email' -Value $gitEmail

    Write-GitSuccess 'Git identity configured.'
}

# ============================================================
# Core Git Configuration
# ============================================================

function Set-GitCoreConfiguration {
    Write-GitInfo 'Applying core Git settings...'

    $settings = [ordered]@{
        'core.editor'          = 'nvim'
        'init.defaultBranch'   = 'main'
        'color.ui'             = 'auto'
        'merge.conflictStyle'  = 'zdiff3'
        'merge.tool'           = 'code'
        'diff.colorMoved'      = 'default'
        'pull.rebase'          = 'true'
        'push.default'         = 'simple'
        'push.autoSetupRemote' = 'true'
        'credential.helper'    = 'manager'
        'feature.manyFiles'    = 'true'
    }

    foreach ($setting in $settings.GetEnumerator()) {
        Set-GitConfig -Key $setting.Key -Value $setting.Value
    }

    Write-GitSuccess 'Core Git settings configured.'
}

# ============================================================
# Delta Configuration
# ============================================================

function Set-DeltaConfiguration {
    if (-not (Test-GitCommand -Name 'delta')) {
        Write-GitWarning 'Delta is unavailable. Skipping Delta configuration.'
        return
    }

    Write-GitInfo 'Configuring Delta...'

    $settings = [ordered]@{
        'core.pager'                                = 'delta'
        'delta.navigate'                            = 'true'
        'delta.line-numbers'                        = 'true'
        'delta.side-by-side'                        = 'true'
        'delta.syntax-theme'                        = 'Monokai Extended'
        'delta.features'                            = 'decorations'
        'pager.log'                                 = 'delta'
        'pager.diff'                                = 'delta'
        'pager.show'                                = 'delta'
        'interactive.diffFilter'                    = 'delta --color-only'
        'delta.decorations.commit-decoration-style' = 'bold yellow box ul'
        'delta.decorations.file-style'              = 'bold yellow'
        'delta.decorations.file-decoration-style'   = 'none'
    }

    foreach ($setting in $settings.GetEnumerator()) {
        Set-GitConfig -Key $setting.Key -Value $setting.Value
    }

    Write-GitSuccess 'Delta configuration applied.'
}

# ============================================================
# Git Aliases
# ============================================================

function Set-GitAliases {
    Write-GitInfo 'Configuring Git aliases...'

    $aliases = [ordered]@{

        # Basic operations
        a       = 'add'
        aa      = 'add --all'
        ap      = 'add --patch'
        au      = 'add --update'
        s       = 'status -sb'
        ss      = 'status --short'
        ssb     = 'status --short --branch'
        st      = 'status'
        c       = 'commit'
        cm      = 'commit --message'

        # Branch operations
        b       = 'branch'
        bv      = 'branch -v'
        bra     = 'branch -a'
        bm      = 'branch --merged'
        bnm     = 'branch --no-merged'
        bed     = 'branch --edit-description'
        bsd     = 'branch --show-current'
        cob     = 'checkout -b'
        current = symbolic-ref --short HEAD
        default = symbolic-ref --short refs/remotes/origin/HEAD

        # Checkout operations
        co      = 'checkout'
        cog     = 'checkout --guess'
        cong    = 'checkout --no-guess'

        # Commit operations
        ca      = 'commit --amend'
        cam     = 'commit --amend --message'
        cane    = 'commit --amend --no-edit'
        caa     = 'commit --amend --all'
        caam    = 'commit --amend --all --message'
        caane   = 'commit --amend --all --no-edit'
        ci      = 'commit --interactive'

        # Cherry-pick operations
        cp      = 'cherry-pick'
        cpa     = 'cherry-pick --abort'
        cpc     = 'cherry-pick --continue'
        cpn     = 'cherry-pick --no-commit'
        cpnx    = 'cherry-pick --no-commit -x'

        # Diff operations
        d       = 'diff'
        dd      = 'diff'
        dc      = 'diff --cached'
        ds      = 'diff --staged'
        dwd     = 'diff --word-diff'

        # Fetch operations
        f       = 'fetch'
        fa      = 'fetch --all'
        fav     = 'fetch --all --verbose'
        fap     = 'fetch --all --prune'

        # Grep operations
        g       = 'grep'
        gg      = 'grep'
        gn      = 'grep -n'

        # Log operations
        l       = 'log'
        lo      = 'log --oneline'
        lor     = 'log --oneline --reverse'
        lp      = 'log --patch'
        lfp     = 'log --first-parent'
        lto     = 'log --topo-order'
        lg      = "log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit"
        ll      = "log --graph --decorate --pretty=format:'%C(yellow)%h%Creset -%C(auto)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset'"
        heads   = 'log --oneline --decorate'

        # File operations
        ls      = 'ls-files'
        lsd     = 'ls-files --debug'
        lsfn    = 'ls-files --full-name'
        lsio    = 'ls-files --ignored --others --exclude-standard'

        # Merge operations
        m       = 'merge'
        ma      = 'merge --abort'
        mc      = 'merge --continue'
        mncnf   = 'merge --no-commit --no-ff'

        # Pull operations
        p       = 'pull'
        pf      = 'pull --ff-only'
        pr      = 'pull --rebase'
        prp     = 'pull --rebase=merges'

        # Push operations
        put     = 'push'
        publish = 'push --set-upstream origin HEAD'

        # Rebase operations
        rb      = 'rebase'
        rba     = 'rebase --abort'
        rbc     = 'rebase --continue'
        rbs     = 'rebase --skip'
        rbi     = 'rebase --interactive'
        rbiu    = 'rebase --interactive @{upstream}'

        # Reflog operations
        rl      = 'reflog'

        # Remote operations
        rr      = 'remote'
        rrs     = 'remote show'
        rru     = 'remote update'
        rrp     = 'remote prune'

        # Revert operations
        rv      = 'revert'
        rvnc    = 'revert --no-commit'

        # Show branch
        sb      = 'show-branch'
        sbdo    = 'show-branch --date-order'
        sbto    = 'show-branch --topo-order'

        # Submodules
        sm      = 'submodule'
        smi     = 'submodule init'
        sma     = 'submodule add'
        sms     = 'submodule sync'
        smu     = 'submodule update'
        smui    = 'submodule update --init'
        smuir   = 'submodule update --init --recursive'

        # Stash operations
        wip     = 'stash push --include-untracked -m wip'
        unwip   = 'stash pop'
        snapshot = 'stash push -m snapshot'
        stashes = 'stash list'

        # Undo operations
        uncommit = 'reset --soft HEAD~1'
        unadd    = 'reset HEAD'
        undo     = 'reset --soft HEAD~1'

        # Repository information
        top      = 'rev-parse --show-toplevel'
        chart    = 'shortlog -sn'
        summary  = 'shortlog -sne'
        aliases  = "config --get-regexp ^alias\."
        tags     = 'tag --list'

        'upstream-branch' = 'rev-parse --abbrev-ref --symbolic-full-name "@{upstream}"'
        'inbound'         = 'log .."@{upstream}"'
        'outbound'        = 'log "@{upstream}"..'
        'last-tag'        = 'describe --tags --abbrev=0'
        'last-tagged'     = 'describe --tags --abbrev=0 --always'
        'refs-by-date'    = 'for-each-ref --sort=-committerdate --format=%(refname:short)'

        # Workflow operations
        get      = 'pull --ff-only'
        fixup    = 'commit --fixup'
        assume   = 'update-index --assume-unchanged'
        unassume = 'update-index --no-assume-unchanged'
        ours     = 'checkout --ours --'
        theirs   = 'checkout --theirs --'

        # Safe cleanup previews
        'clean-preview'         = 'clean --dry-run'
        'clean-ignored-preview' = 'clean --dry-run -X'
        'clean-all-preview'     = 'clean --dry-run -x'

        # Graph and history
        graph    = 'log --graph --oneline --decorate --all'
        orphans  = 'fsck --unreachable'
        whatchanged = 'whatchanged'
        whatis   = 'show --name-status'
    }

    foreach ($alias in $aliases.GetEnumerator()) {
        Set-GitConfig `
            -Key "alias.$($alias.Key)" `
            -Value $alias.Value
    }

    # Remove unsafe aliases from the previous configuration.
    # These include destructive cleanup, history rewriting,
    # and shell commands with platform-specific assumptions.

    $unsafeAliases = @(
        'cleaner',
        'cleanest',
        'cleanout',
        'pruner',
        'optimizer',
        'panic',
        'expunge',
        'reincarnate',
        'unpublish',
        'track-all-remote-branches',
        'commit-is-merge',
        'exec'
    )

    foreach ($alias in $unsafeAliases) {
        & git config --global --unset-all "alias.$alias" 2>$null
    }

    Write-GitSuccess "$($aliases.Count) Git aliases configured."
}

# ============================================================
# Configuration Verification
# ============================================================

function Test-GitConfiguration {
    Write-GitInfo 'Verifying Git configuration...'

    if (-not (Test-GitCommand -Name 'git')) {
        Write-GitFailure 'Git is unavailable.'
        return
    }

    Write-Host "`nGit version:" -ForegroundColor Cyan
    & git --version

    Write-Host "`nGit identity:" -ForegroundColor Cyan

    $name = Get-GitConfig -Key 'user.name'
    $email = Get-GitConfig -Key 'user.email'

    Write-Host "  Name:  $name"
    Write-Host "  Email: $email"

    Write-Host "`nCore configuration:" -ForegroundColor Cyan

    foreach ($key in @(
        'core.editor',
        'init.defaultBranch',
        'merge.conflictStyle',
        'pull.rebase',
        'push.default',
        'credential.helper'
    )) {
        $value = Get-GitConfig -Key $key
        Write-Host "  $key = $value"
    }

    Write-Host "`nGit aliases:" -ForegroundColor Cyan

    $configuredAliases = @(
        & git config --global --get-regexp '^alias\.' 2>$null
    )

    Write-Host "  Total aliases: $($configuredAliases.Count)"

    if (Test-GitCommand -Name 'delta') {
        Write-Host "`nDelta:" -ForegroundColor Cyan
        & delta --version
    }
    else {
        Write-Host "`nDelta: Not installed" -ForegroundColor Yellow
    }

    Write-GitSuccess 'Git configuration verification completed.'
}

# ============================================================
# Usage
# ============================================================

function Show-GitUsage {
    Write-Host @'

Git Configuration Bootstrap

Usage:
  .\git-config.ps1
  .\git-config.ps1 -CheckOnly
  .\git-config.ps1 -Reset
  .\git-config.ps1 -Quiet
  .\git-config.ps1 -Help

Parameters:
  -Reset       Reconfigure Git identity.
  -CheckOnly   Inspect existing configuration without changes.
  -Quiet       Reduce informational output.
  -Help        Display this help information.

Examples:
  git s                         Compact repository status
  git lg                        Graph log
  git dc                        Staged changes
  git co -b feature/new-feature Create a branch
  git ca                        Amend the previous commit
  git wip                       Stash current work
  git uncommit                  Undo the last commit, keeping changes
  git aa                        Stage all changes
  git cp <commit>               Cherry-pick a commit
  git rbi                       Interactive rebase
  git aliases                   List configured aliases

Configuration:
  Git global configuration: ~/.gitconfig
  Git identity:             user.name / user.email

'@ -ForegroundColor Cyan
}

# ============================================================
# Main
# ============================================================

function Start-GitConfiguration {
    Write-GitInfo 'Starting Git configuration.'

    if ($CheckOnly) {
        if (-not (Test-GitCommand -Name 'git')) {
            Write-GitFailure 'Git is not installed or unavailable.'
            return
        }

        Test-GitConfiguration
        return
    }

    if (-not (Ensure-Git)) {
        throw 'Git is required. Install Git and restart PowerShell.'
    }

    Set-GitIdentity
    Set-GitCoreConfiguration

    $null = Ensure-Delta
    Set-DeltaConfiguration

    Set-GitAliases

    Test-GitConfiguration

    Write-Host ''
    Write-GitSuccess 'Git configuration completed.'

    Write-Host ''
    Write-GitInfo 'Useful commands:'

    Write-Host '  git s          Compact status'
    Write-Host '  git lg         Graph log'
    Write-Host '  git dc         Staged changes'
    Write-Host '  git co -b      Create a branch'
    Write-Host '  git ca         Amend previous commit'
    Write-Host '  git wip        Stash current work'
    Write-Host '  git uncommit   Undo previous commit'
    Write-Host '  git aa         Stage all changes'
    Write-Host '  git aliases    List configured aliases'
}

# ============================================================
# Entry Point
# ============================================================

if ($Help) {
    Show-GitUsage
}
elseif ($MyInvocation.InvocationName -ne '.') {
    try {
        Start-GitConfiguration
    }
    catch {
        Write-GitFailure $_.Exception.Message
        exit 1
    }
}

