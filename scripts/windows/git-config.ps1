
#!/usr/bin/env pwsh
#Requires -Version 7.0

<#
.SYNOPSIS
    Bootstraps and configures Git for PowerShell 7+ on Windows.

.DESCRIPTION
    Installs Git through WinGet when Git is unavailable, configures Git
    identity, applies general global Git settings, manages productivity
    aliases, and verifies the resulting configuration.

    Delta integration is managed separately by delta-config.ps1.

    This script does not configure Git pagers, Delta settings, or
    repository-local Git configuration.

.PARAMETER Reset
    Prompts for Git identity again instead of retaining the existing identity.

.PARAMETER CheckOnly
    Performs read-only checks without installing or modifying Git settings.

.PARAMETER Quiet
    Suppresses informational and success messages.

.PARAMETER Help
    Displays usage information.

.EXAMPLE
    .\git-config.ps1

.EXAMPLE
    .\git-config.ps1 -CheckOnly

.EXAMPLE
    .\git-config.ps1 -Reset

.EXAMPLE
    .\git-config.ps1 -Help

.NOTES
    Author: Fredaw Lomdo
    Repository: https://github.com/hetfs/powershell-profile
    Platform: Windows
    PowerShell: 7.0+

    Git: https://git-scm.com/
    WinGet: https://learn.microsoft.com/windows/package-manager/winget/
#>

[CmdletBinding()]
param(
    [switch]$Reset,
    [switch]$CheckOnly,
    [switch]$Quiet,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:QuietMode = $Quiet.IsPresent
$script:ResetIdentity = $Reset.IsPresent
$script:CheckOnlyMode = $CheckOnly.IsPresent
$script:GitCommand = $null

# ============================================================
# Parameter Validation
# ============================================================

if ($Reset -and $CheckOnly) {
    throw 'The -Reset and -CheckOnly parameters cannot be used together.'
}

# ============================================================
# Platform Validation
# ============================================================

if (-not $IsWindows -and -not $Help) {
    throw 'This bootstrap currently supports Windows only.'
}

# ============================================================
# Logging
# ============================================================

function Write-GitInfo {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $script:QuietMode) {
        Write-Host "[INFO] $Message" -ForegroundColor Cyan
    }
}

function Write-GitSuccess {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $script:QuietMode) {
        Write-Host "[OK]   $Message" -ForegroundColor Green
    }
}

function Write-GitWarning {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Write-GitFailure {
    [CmdletBinding()]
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
    [CmdletBinding()]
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
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    return $null -ne (Get-GitApplication -Name $Name)
}

function Update-SessionPath {
    [CmdletBinding()]
    param()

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
    [CmdletBinding()]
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
        Write-GitWarning "$DisplayName installation failed. WinGet exit code: $exitCode"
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
    [CmdletBinding()]
    param()

    $script:GitCommand = Get-GitApplication -Name 'git'

    if ($null -ne $script:GitCommand) {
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

    $script:GitCommand = Get-GitApplication -Name 'git'

    if ($null -ne $script:GitCommand) {
        Write-GitSuccess 'Git is available.'
        return $true
    }

    Write-GitWarning 'Git was installed, but this session cannot find it.'
    Write-GitWarning 'Restart PowerShell and run this script again.'

    return $false
}

# ============================================================
# Git Configuration Helpers
# ============================================================

function Set-GitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Value
    )

    & $script:GitCommand.Source config `
        --global `
        --replace-all `
        $Key `
        $Value

    $exitCode = $LASTEXITCODE

    if ($exitCode -ne 0) {
        throw "Failed to configure Git setting '$Key'. Exit code: $exitCode"
    }
}

function Get-GitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key
    )

    $value = @(
        & $script:GitCommand.Source config `
            --global `
            --get $Key 2>$null
    )

    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 1) {
        return $null
    }

    if ($exitCode -ne 0) {
        throw "Unable to read Git setting '$Key'. Exit code: $exitCode"
    }

    if ($value.Count -eq 0) {
        return $null
    }

    return [string]$value[0]
}

function Remove-GitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key
    )

    & $script:GitCommand.Source config `
        --global `
        --unset-all $Key 2>$null

    $exitCode = $LASTEXITCODE

    # Git returns exit code 5 when a key does not exist.
    if ($exitCode -eq 5) {
        return $false
    }

    if ($exitCode -ne 0) {
        throw "Failed to remove Git setting '$Key'. Exit code: $exitCode"
    }

    return $true
}

# ============================================================
# Git Identity
# ============================================================

function Set-GitIdentity {
    [CmdletBinding()]
    param()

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
    [CmdletBinding()]
    param()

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
# Git Aliases
# ============================================================

function Get-GitAliasDefinitions {
    [CmdletBinding()]
    param()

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
        gd      = 'diff'
        dd      = 'diff'
        gdc     = 'diff --cached'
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
        gl      = 'log'
        lo      = 'log --oneline'
        lor     = 'log --oneline --reverse'
        lp      = 'log --patch'
        lfp     = 'log --first-parent'
        lto     = 'log --topo-order'
        lg      = "log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit"
        ll      = "log --graph --decorate --pretty=format:'%C(yellow)%h%Creset -%C(auto)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset'"
        gll     = "log --graph --decorate --pretty=format:'%C(yellow)%h%Creset -%C(auto)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset'"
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

    return $aliases
}

function Set-GitAliases {
    [CmdletBinding()]
    param()

    Write-GitInfo 'Configuring Git aliases...'

    $aliases = Get-GitAliasDefinitions

    foreach ($gitAlias in $aliases.GetEnumerator()) {
        Set-GitConfig `
            -Key "alias.$($gitAlias.Key)" `
            -Value $gitAlias.Value
    }

    # Remove only explicitly managed legacy aliases.
    $legacyAliases = @(
        'd',
        'dc',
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

    foreach ($gitAlias in $legacyAliases) {
        $null = Remove-GitConfig -Key "alias.$gitAlias"
    }

    Write-GitSuccess "$($aliases.Count) Git aliases configured."
}

# ============================================================
# Configuration Verification
# ============================================================

function Test-GitConfiguration {
    [CmdletBinding()]
    param()

    Write-GitInfo 'Verifying Git configuration...'

    if ($null -eq $script:GitCommand) {
        Write-GitFailure 'Git is unavailable.'
        return $false
    }

    $failed = $false

    # --------------------------------------------------------
    # Git version
    # --------------------------------------------------------

    Write-Host "`nGit version:" -ForegroundColor Cyan

    $gitVersionOutput = @(
        & $script:GitCommand.Source --version 2>&1
    )

    $gitVersionExitCode = $LASTEXITCODE

    if ($gitVersionExitCode -ne 0 -or $gitVersionOutput.Count -eq 0) {
        Write-GitFailure 'Unable to retrieve the Git version.'
        $failed = $true
    }
    else {
        foreach ($line in $gitVersionOutput) {
            Write-Host "  $line"
        }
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

    $configuredAliases = @(
        & $script:GitCommand.Source config `
            --global `
            --name-only `
            --get-regexp '^alias\.' 2>$null
    )

    $aliasExitCode = $LASTEXITCODE

    if ($aliasExitCode -notin @(0, 1)) {
        Write-GitFailure "Unable to retrieve Git aliases. Exit code: $aliasExitCode"
        $failed = $true
    }
    else {
        $configuredAliases = @(
            $configuredAliases |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace([string]$_)
                } |
                Sort-Object -Unique
        )

        Write-Host "  Total aliases: $($configuredAliases.Count)"
    }

    $expectedAliases = Get-GitAliasDefinitions

    foreach ($gitAlias in $expectedAliases.GetEnumerator()) {
        $actualValue = Get-GitConfig -Key "alias.$($gitAlias.Key)"

        if ($null -eq $actualValue) {
            Write-Host "  alias.$($gitAlias.Key) = <not configured>" -ForegroundColor Yellow
            $failed = $true
        }
        elseif ($actualValue -ne $gitAlias.Value) {
            Write-Host "  alias.$($gitAlias.Key) = $actualValue (expected: $($gitAlias.Value))" -ForegroundColor Yellow
            $failed = $true
        }
        else {
            Write-Host "  alias.$($gitAlias.Key) = $actualValue"
        }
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
    [CmdletBinding()]
    param()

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
  git gd                        Unstaged changes
  git gdc                       Staged changes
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
    [CmdletBinding()]
    param()

    if ($script:CheckOnlyMode) {
        Write-GitInfo 'Running read-only Git configuration checks.'

        $script:GitCommand = Get-GitApplication -Name 'git'

        if ($null -eq $script:GitCommand) {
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
    Set-GitAliases

    if (-not (Test-GitConfiguration)) {
        throw 'Git configuration completed with verification errors.'
    }

    Write-GitSuccess 'Git configuration completed.'
    Write-Host ''

    Write-GitInfo 'Useful commands:'

    Write-Host '  git s          Compact status'
    Write-Host '  git lg         Graph log'
    Write-Host '  git gd         Unstaged changes'
    Write-Host '  git gdc        Staged changes'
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
