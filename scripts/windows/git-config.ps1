#!/usr/bin/env pwsh
#Requires -Version 7.0

# ============================================================
# HETFS Git Configuration Bootstrap
# ============================================================
#
# Author: Fredaw Lomdo
# Shared by:
#   https://github.com/hetfs/pwsh-config
#   https://github.com/hetfs/powershell-profile
#
# Description:
#   Windows Git configuration for PowerShell 7+.
#   Configures Git identity, core defaults, optional Delta
#   integration, and productivity aliases.
#
# Usage:
#   .\git-config.ps1
#   .\git-config.ps1 -CheckOnly
#   .\git-config.ps1 -Reset
#   .\git-config.ps1 -Quiet
#   .\git-config.ps1 -Help
#
# Ownership:
#   - Updates only the Git settings and aliases declared here.
#   - Preserves unrelated global Git configuration.
#   - Does not directly overwrite or replace .gitconfig.
#   - Does not create or modify PowerShell profile files.
#
# ============================================================

[CmdletBinding()]
param(
    [switch]$Reset,
    [switch]$CheckOnly,
    [switch]$Quiet,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:QuietMode = $Quiet
$script:ResetIdentity = $Reset
$script:CheckOnlyMode = $CheckOnly

# ============================================================
# Platform Validation
# ============================================================

if (-not $IsWindows) {
    throw 'This bootstrap currently supports Windows only.'
}

# ============================================================
# Logging
# ============================================================

function Write-GitInfo {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $script:QuietMode) {
        Write-Host "[INFO] $Message" -ForegroundColor Cyan
    }
}

function Write-GitSuccess {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $script:QuietMode) {
        Write-Host "[OK]   $Message" -ForegroundColor Green
    }
}

function Write-GitWarning {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Write-GitFailure {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

# ============================================================
# Command Detection
# ============================================================

function Get-GitApplication {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    Get-Command -Name $Name `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Test-GitCommand {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    return $null -ne (Get-GitApplication -Name $Name)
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

    $separator = [IO.Path]::PathSeparator
    $separatorPattern = [regex]::Escape([string]$separator)

    $paths = @(
        $machinePath -split $separatorPattern
        $userPath -split $separatorPattern
        $env:Path -split $separatorPattern
    ) |
        Where-Object {
            -not [string]::IsNullOrWhiteSpace($_)
        } |
        ForEach-Object {
            $_.Trim().Trim('"')
        } |
        Select-Object -Unique

    $env:Path = $paths -join $separator
}

# ============================================================
# WinGet Installation
# ============================================================

function Install-WinGetPackage {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$PackageId,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$DisplayName
    )

    $winget = Get-GitApplication -Name 'winget'

    if ($null -eq $winget) {
        Write-GitWarning 'WinGet is unavailable. Install the package manually.'
        return $false
    }

    Write-GitInfo "Installing $DisplayName..."

    & $winget.Source install `
        --id $PackageId `
        --exact `
        --silent `
        --accept-package-agreements `
        --accept-source-agreements

    $exitCode = $LASTEXITCODE

    if ($exitCode -ne 0) {
        Write-GitWarning "WinGet could not install $DisplayName. Exit code: $exitCode"
        return $false
    }

    Update-SessionPath

    Write-GitSuccess "$DisplayName installation completed."
    return $true
}

# ============================================================
# Git Installation
# ============================================================

function Install-GitIfMissing {
    if (Test-GitCommand -Name 'git') {
        Write-GitSuccess 'Git is available.'
        return $true
    }

    Write-GitWarning 'Git was not found.'

    $installed = Install-WinGetPackage `
        -PackageId 'Git.Git' `
        -DisplayName 'Git'

    if (-not $installed) {
        return $false
    }

    Update-SessionPath

    if (Test-GitCommand -Name 'git') {
        Write-GitSuccess 'Git is available.'
        return $true
    }

    Write-GitWarning 'Git was installed, but this session cannot find it.'
    Write-GitWarning 'Restart PowerShell and run this script again.'

    return $false
}

# ============================================================
# Delta Installation
# ============================================================

function Install-DeltaIfMissing {
    $deltaCommand = Get-GitApplication -Name 'delta'

    if ($null -ne $deltaCommand) {
        Write-GitSuccess 'Delta is available.'
        return $true
    }

    Write-GitInfo 'Delta is not installed.'

    $installed = Install-WinGetPackage `
        -PackageId 'dandavison.delta' `
        -DisplayName 'Delta'

    if (-not $installed) {
        Write-GitWarning 'Continuing without Delta.'
        return $false
    }

    Update-SessionPath

    $deltaCommand = Get-GitApplication -Name 'delta'

    if ($null -ne $deltaCommand) {
        Write-GitSuccess 'Delta is available.'
        return $true
    }

    Write-GitWarning 'Delta was installed but is not available in this session.'
    Write-GitWarning 'Restart PowerShell and run this script again.'

    return $false
}

# ============================================================
# Git Configuration Helpers
# ============================================================

function Set-GitConfig {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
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
        [ValidateNotNullOrEmpty()]
        [string]$Key
    )

    $value = & git config --global --get $Key 2>$null
    $exitCode = $LASTEXITCODE

    if ($exitCode -ne 0) {
        return $null
    }

    return ($value | Select-Object -First 1)
}

function Remove-GitConfig {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key
    )

    & git config --global --unset-all $Key 2>$null

    # Git returns a nonzero exit code when the key does not exist.
    # This is acceptable when removing legacy aliases.
    return ($LASTEXITCODE -eq 0)
}

# ============================================================
# Git Identity
# ============================================================

function Set-GitIdentity {
    $currentName = Get-GitConfig -Key 'user.name'
    $currentEmail = Get-GitConfig -Key 'user.email'

    if (
        $currentName -and
        $currentEmail -and
        -not $script:ResetIdentity
    ) {
        Write-GitInfo 'Current Git identity:'

        Write-Host "  Name:  $currentName"
        Write-Host "  Email: $currentEmail"

        do {
            $choice = Read-Host 'Keep this identity? [Y/n]'

            if (
                [string]::IsNullOrWhiteSpace($choice) -or
                $choice -match '^(y|yes)$'
            ) {
                Write-GitSuccess 'Existing Git identity retained.'
                return
            }

            if ($choice -match '^(n|no)$') {
                break
            }

            Write-GitWarning 'Enter Y or N.'
        } while ($true)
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
        current = 'symbolic-ref --short HEAD'
        default = 'symbolic-ref --short refs/remotes/origin/HEAD'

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
        wip      = 'stash push --include-untracked -m wip'
        unwip    = 'stash pop'
        snapshot = 'stash push -m snapshot'
        stashes  = 'stash list'

        # Undo operations
        uncommit = 'reset --soft HEAD~1'
        unadd    = 'reset HEAD'
        undo     = 'reset --soft HEAD~1'

        # Repository information
        top      = 'rev-parse --show-toplevel'
        chart    = 'shortlog -sn'
        summary  = 'shortlog -sne'
        aliases  = 'config --get-regexp ^alias\.'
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
        graph       = 'log --graph --oneline --decorate --all'
        orphans     = 'fsck --unreachable'
        whatchanged = 'whatchanged'
        whatis      = 'show --name-status'
    }

    foreach ($alias in $aliases.GetEnumerator()) {
        Set-GitConfig `
            -Key "alias.$($alias.Key)" `
            -Value $alias.Value
    }

    # Remove only explicitly listed legacy aliases.
    $legacyAliases = @(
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

    foreach ($alias in $legacyAliases) {
        $null = Remove-GitConfig -Key "alias.$alias"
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
        return $false
    }

    $failed = $false

    # --------------------------------------------------------
    # Git version
    # --------------------------------------------------------

    Write-Host "`nGit version:" -ForegroundColor Cyan

    try {
        $gitVersionOutput = @(& git --version 2>&1)
        $gitVersionExitCode = $LASTEXITCODE

        if ($gitVersionExitCode -ne 0) {
            Write-GitFailure 'Unable to retrieve the Git version.'
            $failed = $true
        }
        elseif ($gitVersionOutput.Count -eq 0) {
            Write-GitWarning 'Git returned no version information.'
            $failed = $true
        }
        else {
            foreach ($line in $gitVersionOutput) {
                Write-Host "  $line"
            }
        }
    }
    catch {
        Write-GitFailure "Git version check failed: $($_.Exception.Message)"
        $failed = $true
    }

    # --------------------------------------------------------
    # Identity
    # --------------------------------------------------------

    Write-Host "`nGit identity:" -ForegroundColor Cyan

    $name = Get-GitConfig -Key 'user.name'
    $email = Get-GitConfig -Key 'user.email'

    Write-Host "  Name:  $(if ($name) { $name } else { '<not configured>' })"
    Write-Host "  Email: $(if ($email) { $email } else { '<not configured>' })"

    if (-not $name -or -not $email) {
        Write-GitFailure 'Git identity is incomplete.'
        $failed = $true
    }

    # --------------------------------------------------------
    # Core configuration
    # --------------------------------------------------------

    Write-Host "`nCore configuration:" -ForegroundColor Cyan

    $requiredSettings = [ordered]@{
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

    foreach ($setting in $requiredSettings.GetEnumerator()) {
        $value = Get-GitConfig -Key $setting.Key

        if ($null -eq $value) {
            Write-Host "  $($setting.Key) = <not configured>" -ForegroundColor Yellow
            $failed = $true
        }
        elseif ($value -ne $setting.Value) {
            Write-Host "  $($setting.Key) = $value (expected: $($setting.Value))" -ForegroundColor Yellow
            $failed = $true
        }
        else {
            Write-Host "  $($setting.Key) = $value"
        }
    }

    # --------------------------------------------------------
    # Git aliases
    # --------------------------------------------------------

    Write-Host "`nGit aliases:" -ForegroundColor Cyan

    # Always initialize the variable before retrieval.
    # Git exits with code 1 when no matching aliases exist.
    $configuredAliases = @()
    $aliasQuerySucceeded = $false

    try {
        $configuredAliases = @(
            & git config --global --name-only --get-regexp '^alias\.' 2>$null
        )

        $aliasExitCode = $LASTEXITCODE

        if ($aliasExitCode -eq 0 -or $aliasExitCode -eq 1) {
            $aliasQuerySucceeded = $true
        }
        else {
            Write-GitFailure "Unable to retrieve Git aliases. Exit code: $aliasExitCode"
            $failed = $true
        }
    }
    catch {
        Write-GitFailure "Git alias retrieval failed: $($_.Exception.Message)"
        $failed = $true
    }

    if ($aliasQuerySucceeded) {
        $configuredAliases = @(
            $configuredAliases |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace([string]$_)
                } |
                Sort-Object -Unique
        )

        Write-Host "  Total aliases: $($configuredAliases.Count)"
    }
    else {
        Write-Host '  Total aliases: <unable to verify>' -ForegroundColor Yellow
    }

    $requiredAliases = @(
        's',
        'aa',
        'co',
        'lg',
        'dc',
        'wip',
        'uncommit',
        'aliases'
    )

    foreach ($alias in $requiredAliases) {
        $value = Get-GitConfig -Key "alias.$alias"

        if ($null -eq $value) {
            Write-Host "  alias.$alias = <not configured>" -ForegroundColor Yellow
            $failed = $true
        }
        else {
            Write-Host "  alias.$alias = $value"
        }
    }

    # --------------------------------------------------------
    # Delta
    # --------------------------------------------------------

    if (Test-GitCommand -Name 'delta') {
        Write-Host "`nDelta:" -ForegroundColor Cyan

        try {
            $deltaVersionOutput = @(& delta --version 2>&1)
            $deltaExitCode = $LASTEXITCODE

            if ($deltaExitCode -ne 0) {
                Write-GitWarning "Delta was detected but its version command failed. Exit code: $deltaExitCode"
            }
            elseif ($deltaVersionOutput.Count -eq 0) {
                Write-GitWarning 'Delta returned no version information.'
            }
            else {
                foreach ($line in $deltaVersionOutput) {
                    Write-Host "  $line"
                }
            }
        }
        catch {
            Write-GitWarning "Delta version check failed: $($_.Exception.Message)"
        }

        $deltaSettings = @(
            'core.pager',
            'delta.navigate',
            'delta.line-numbers',
            'delta.side-by-side',
            'delta.syntax-theme'
        )

        foreach ($key in $deltaSettings) {
            if ($null -eq (Get-GitConfig -Key $key)) {
                Write-GitWarning "Delta setting is missing: $key"
            }
        }
    }
    else {
        Write-Host "`nDelta: Not installed" -ForegroundColor Yellow
    }

    # --------------------------------------------------------
    # Result
    # --------------------------------------------------------

    if ($failed) {
        Write-GitFailure 'Git configuration verification found problems.'
        return $false
    }

    Write-GitSuccess 'Git configuration verification completed.'
    return $true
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
  -CheckOnly   Inspect configuration without making changes.
  -Quiet       Suppress informational output.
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
    if ($script:CheckOnlyMode) {
        Write-GitInfo 'Running read-only Git configuration checks.'

        if (-not (Test-GitCommand -Name 'git')) {
            Write-GitFailure 'Git is not installed or unavailable.'
            return $false
        }

        return (Test-GitConfiguration)
    }

    Write-GitInfo 'Starting Git configuration.'

    if (-not (Install-GitIfMissing)) {
        throw 'Git is unavailable. Git configuration cannot continue.'
    }

    Set-GitIdentity
    Set-GitCoreConfiguration

    # Delta is optional. Git configuration continues if installation
    # is unavailable or Delta cannot be found.
    $null = Install-DeltaIfMissing
    Set-DeltaConfiguration

    Set-GitAliases

    if (-not (Test-GitConfiguration)) {
        throw 'Git configuration completed with verification errors.'
    }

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

    return $true
}

# ============================================================
# Entry Point
# ============================================================

if ($Help) {
    Show-GitUsage
    return
}

try {
    $success = Start-GitConfiguration

    if (-not $success) {
        exit 1
    }

    exit 0
}
catch {
    Write-GitFailure $_.Exception.Message
    exit 1
}
