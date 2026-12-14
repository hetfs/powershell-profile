#Requires -Version 7.0

<#
.SYNOPSIS
    Installs and configures fzf for PowerShell 7+.

.DESCRIPTION
    Configures fzf on Windows, Linux, and macOS.

    Responsibilities:
      - Discover fzf and optional supporting tools.
      - Install missing Windows tools through WinGet when requested.
      - Maintain an installer-owned fzf options file.
      - Set FZF_DEFAULT_OPTS_FILE in the current-user all-hosts profile.
      - Maintain one installer-managed profile block.
      - Validate profile markers before changing any files.
      - Verify the resulting installation.

    Configuration ownership:
      - ~/.config/fzf/fzf-options.conf is installer-owned.
      - Only the marked profile block is installer-managed.
      - All profile content outside that block remains user-owned.

    Safety:
      - No automatic backups.
      - No profile-wide rewrites or cleanup.
      - Invalid, duplicated, asymmetric, or malformed markers stop setup.
      - Writes use a temporary file and atomic replacement where supported.
      - Existing files are not rewritten when their content is unchanged.
      - Supports -WhatIf and -Confirm.

    Yazi compatibility:
      - Does not define become() bindings.
      - Does not capture or alter fzf standard output.
      - Does not replace Yazi selection handling.

.PARAMETER SkipToolInstallation
    Skip automatic installation of missing Windows dependencies.

.NOTES
    Requires PowerShell 7.0 or later.

    Configuration:
      ~/.config/fzf/fzf-options.conf

    Environment:
      FZF_DEFAULT_OPTS_FILE

    Profile:
      $PROFILE.CurrentUserAllHosts
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [switch]$SkipToolInstallation
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Configuration
# ============================================================

$script:Config = @{
    Directory = Join-Path $HOME '.config/fzf'
    File      = Join-Path (Join-Path $HOME '.config/fzf') 'fzf-options.conf'
    Profile   = $PROFILE.CurrentUserAllHosts

    Tools     = [ordered]@{
        fzf = @{
            PackageId = 'junegunn.fzf'
            Required  = $true
        }
        bat = @{
            PackageId = 'sharkdp.bat'
            Required  = $false
        }
        fd = @{
            PackageId = 'sharkdp.fd'
            Required  = $false
        }
        rg = @{
            PackageId = 'BurntSushi.ripgrep.MSVC'
            Required  = $false
        }
    }

    BeginMarker = '# ===== BEGIN FZF CONFIGURATION ====='
    EndMarker   = '# ===== END FZF CONFIGURATION ====='
}

$script:Utf8NoBom = [System.Text.UTF8Encoding]::new($false)

# ============================================================
# Logging
# ============================================================

function Write-Status {
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('Gray', 'White', 'Cyan', 'Green', 'Yellow', 'Red')]
        [string]$Color = 'White'
    )

    Write-Host $Message -ForegroundColor $Color
}

function Write-Section {
    param(
        [Parameter(Mandatory)]
        [string]$Title
    )

    Write-Host ''
    Write-Status "=== $Title ===" Cyan
}

# ============================================================
# Executable Discovery
# ============================================================

function Get-Application {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Command `
        -Name $Name `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Test-Application {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return $null -ne (Get-Application -Name $Name)
}

function Update-ProcessPath {
    if (-not $IsWindows) {
        return
    }

    $directories = [System.Collections.Generic.List[string]]::new()

    if ($env:LOCALAPPDATA) {
        $directories.Add(
            (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links')
        )
    }

    if ($HOME) {
        $directories.Add((Join-Path $HOME 'scoop\shims'))
        $directories.Add((Join-Path $HOME '.fzf\bin'))
    }

    if ($env:ProgramData) {
        $directories.Add(
            (Join-Path $env:ProgramData 'scoop\shims')
        )
    }

    if ($env:ChocolateyInstall) {
        $directories.Add(
            (Join-Path $env:ChocolateyInstall 'bin')
        )
    }

    $pathEntries = @(
        if ($env:PATH) {
            $env:PATH -split [regex]::Escape(
                [string][IO.Path]::PathSeparator
            )
        }
    )

    foreach ($directory in $directories) {
        if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
            continue
        }

        $normalizedDirectory = $directory.TrimEnd([char[]]@('\', '/'))
        $alreadyPresent = $false

        foreach ($entry in $pathEntries) {
            if ([string]::Equals(
                $entry.TrimEnd([char[]]@('\', '/')),
                $normalizedDirectory,
                [StringComparison]::OrdinalIgnoreCase
            )) {
                $alreadyPresent = $true
                break
            }
        }

        if (-not $alreadyPresent) {
            $env:PATH = if ($env:PATH) {
                "$directory$([IO.Path]::PathSeparator)$env:PATH"
            }
            else {
                $directory
            }

            $pathEntries += $directory
        }
    }
}

# ============================================================
# Profile Validation
# ============================================================

function Get-ProfileNewLine {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    if ([string]::IsNullOrEmpty($Content)) {
        return [Environment]::NewLine
    }

    if ($Content.Contains("`r`n")) {
        return "`r`n"
    }

    if ($Content.Contains("`n")) {
        return "`n"
    }

    if ($Content.Contains("`r")) {
        return "`r"
    }

    return [Environment]::NewLine
}

function Get-FzfProfileState {
    $profilePath = $script:Config.Profile

    if ([string]::IsNullOrWhiteSpace($profilePath)) {
        throw 'The current-user all-hosts profile path is unavailable.'
    }

    $content = ''

    if (Test-Path -LiteralPath $profilePath -PathType Leaf) {
        $content = [IO.File]::ReadAllText($profilePath)
    }
    elseif (Test-Path -LiteralPath $profilePath) {
        throw "The profile path exists but is not a file: $profilePath"
    }

    $beginMarker = $script:Config.BeginMarker
    $endMarker = $script:Config.EndMarker

    $beginCount = [regex]::Matches(
        $content,
        [regex]::Escape($beginMarker)
    ).Count

    $endCount = [regex]::Matches(
        $content,
        [regex]::Escape($endMarker)
    ).Count

    if (
        $beginCount -gt 1 -or
        $endCount -gt 1 -or
        $beginCount -ne $endCount
    ) {
        throw (
            'Invalid, duplicated, or asymmetric fzf profile markers. ' +
            'No files were modified. Repair the markers before continuing.'
        )
    }

    $pattern = '(?ms)^' +
        [regex]::Escape($beginMarker) +
        '\r?\n.*?^' +
        [regex]::Escape($endMarker) +
        '(?:\r?\n|\z)'

    $managedMatches = [regex]::Matches($content, $pattern)

    if ($beginCount -eq 1 -and $managedMatches.Count -ne 1) {
        throw (
            'The existing fzf profile block is malformed. ' +
            'No files were modified. Repair the managed block before continuing.'
        )
    }

    if ($beginCount -eq 0 -and $managedMatches.Count -ne 0) {
        throw 'Unexpected fzf profile block state. No files were modified.'
    }

    return @{
        Path          = $profilePath
        Content       = $content
        NewLine       = Get-ProfileNewLine -Content $content
        BeginCount    = $beginCount
        EndCount      = $endCount
        ManagedMatch  = if ($managedMatches.Count -eq 1) {
            $managedMatches[0]
        }
        else {
            $null
        }
    }
}

# ============================================================
# Safe File Operations
# ============================================================

function Write-AtomicFile {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    $directory = Split-Path -Parent $Path

    if ([string]::IsNullOrWhiteSpace($directory)) {
        throw "Unable to determine the parent directory for: $Path"
    }

    if (
        (Test-Path -LiteralPath $Path) -and
        -not (Test-Path -LiteralPath $Path -PathType Leaf)
    ) {
        throw "The target path exists but is not a file: $Path"
    }

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $existing = [IO.File]::ReadAllText($Path)

        if ($existing -ceq $Content) {
            return $false
        }
    }

    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        if (-not $PSCmdlet.ShouldProcess(
            $directory,
            'Create configuration directory'
        )) {
            return $false
        }

        New-Item `
            -ItemType Directory `
            -Path $directory `
            -Force |
            Out-Null
    }

    if (-not $PSCmdlet.ShouldProcess(
        $Path,
        'Write installer-owned or installer-managed configuration'
    )) {
        return $false
    }

    $temporaryPath = Join-Path $directory (
        ".$([IO.Path]::GetFileName($Path)).$([guid]::NewGuid().ToString('N')).tmp"
    )

    try {
        [IO.File]::WriteAllText(
            $temporaryPath,
            $Content,
            $script:Utf8NoBom
        )

        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            [IO.File]::Move($temporaryPath, $Path, $true)
        }
        else {
            [IO.File]::Move($temporaryPath, $Path)
        }

        return $true
    }
    finally {
        if (Test-Path -LiteralPath $temporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $temporaryPath -Force
        }
    }
}

# ============================================================
# Windows Dependency Installation
# ============================================================

function Install-WindowsTools {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param()

    if (-not $IsWindows) {
        Write-Status 'WinGet installation is only supported on Windows.' Gray
        return
    }

    if ($SkipToolInstallation) {
        Write-Status 'Automatic tool installation was disabled.' Yellow
        return
    }

    $winget = Get-Application -Name 'winget'

    if (-not $winget) {
        Write-Status 'WinGet is unavailable. Skipping installation.' Yellow
        return
    }

    foreach ($entry in $script:Config.Tools.GetEnumerator()) {
        $toolName = $entry.Key
        $package = $entry.Value

        if (Test-Application -Name $toolName) {
            Write-Status "$toolName is already installed." Green
            continue
        }

        if (-not $PSCmdlet.ShouldProcess(
            $package.PackageId,
            "Install $toolName using WinGet"
        )) {
            continue
        }

        Write-Status "Installing $toolName..." Cyan

        try {
            & $winget.Source install `
                --id $package.PackageId `
                --exact `
                --silent `
                --accept-package-agreements `
                --accept-source-agreements

            $exitCode = $LASTEXITCODE

            if ($exitCode -eq 0) {
                Write-Status "$toolName installation completed." Green
            }
            else {
                Write-Status (
                    "$toolName installation failed. Exit code: $exitCode"
                ) Red
            }
        }
        catch {
            Write-Status (
                "Unable to install $toolName`: $($_.Exception.Message)"
            ) Red
        }
    }
}


# ============================================================
# fzf Configuration
# ============================================================

function Get-FzfConfiguration {
    [CmdletBinding()]
    param()

    $options = @'
# ============================================================
# fzf Configuration
# Catppuccin Mocha
# https://github.com/catppuccin/fzf
# ============================================================

# Layout
--height=60%
--layout=reverse
--info=inline
--border=rounded
--margin=1
--padding=1

# Input section
--input-border=rounded
--input-label='Input'

# Header section
--header-border=rounded
--header-label='File Type'

# Selection
--multi

# Directory traversal
--walker-skip=.git,node_modules,target

# Key bindings
--bind=ctrl-j:down,ctrl-k:up
--bind=ctrl-d:preview-page-down,ctrl-u:preview-page-up
--bind=ctrl-/:toggle-preview

# Catppuccin Mocha colors
--color=bg+:#313244,bg:#1E1E2E,spinner:#F5E0DC,hl:#F38BA8
--color=fg:#CDD6F4,header:#F38BA8,info:#CBA6F7,pointer:#F5E0DC
--color=marker:#B4BEFE,fg+:#CDD6F4,prompt:#CBA6F7,hl+:#F38BA8
--color=selected-bg:#45475A

# Border colors
--color=border:#6C7086,label:#CDD6F4
--color=preview-border:#9999cc,preview-label:#ccccff
--color=list-border:#669966,list-label:#99cc99
--color=input-border:#996666,input-label:#ffcccc
--color=header-border:#6699cc,header-label:#99ccff

'@

    # Enable file previews when bat is available.
    if (Test-Application -Name 'bat') {
        $options += @'

# File preview
--preview='bat --color=always --style=numbers -- {}'
--preview-window=right:60%:wrap

'@
    }

    return $options.Trim() + [Environment]::NewLine
}



function Initialize-FzfConfiguration {
    Write-Section 'Preparing fzf configuration'

    $content = Get-FzfConfiguration

    $changed = Write-AtomicFile `
        -Path $script:Config.File `
        -Content $content

    if ($changed) {
        Write-Status 'Installer-owned fzf configuration updated.' Green
    }
    elseif (Test-Path -LiteralPath $script:Config.File -PathType Leaf) {
        Write-Status 'fzf configuration is already current.' Gray
    }
    else {
        Write-Status 'fzf configuration was not written.' Yellow
    }
}

# ============================================================
# Profile Integration
# ============================================================

function Get-FzfProfileBlock {
    return @'
# ===== BEGIN FZF CONFIGURATION =====

# Use the installer-owned options file for fzf and child processes.
# This block performs no installation or file modification.

$fzfOptionsPath = Join-Path $HOME '.config/fzf/fzf-options.conf'

if (Test-Path -LiteralPath $fzfOptionsPath -PathType Leaf) {
    $env:FZF_DEFAULT_OPTS_FILE = $fzfOptionsPath
}

# ===== END FZF CONFIGURATION =====
'@
}

function Update-FzfProfile {
    Write-Section 'Integrating PowerShell profile'

    # Revalidate immediately before calculating and writing the profile.
    $state = Get-FzfProfileState

    $content = $state.Content
    $newline = $state.NewLine
    $profileBlock = (Get-FzfProfileBlock).TrimEnd([char[]]@("`r", "`n"))

    # Normalize only the generated block. Do not normalize user-owned content.
    $profileBlock = $profileBlock.
        Replace("`r`n", "`n").
        Replace("`r", "`n").
        Replace("`n", $newline)

    if ($state.BeginCount -eq 1) {
        $match = $state.ManagedMatch

        # Replace only the exact managed range.
        $updated = $content.Substring(0, $match.Index) +
            $profileBlock + $newline +
            $content.Substring($match.Index + $match.Length)
    }
    elseif ($content.Length -eq 0) {
        $updated = $profileBlock + $newline
    }
    elseif (
        $content.EndsWith("`n", [StringComparison]::Ordinal) -or
        $content.EndsWith("`r", [StringComparison]::Ordinal)
    ) {
        if ($content.EndsWith($newline + $newline, [StringComparison]::Ordinal)) {
            $separator = ''
        }
        else {
            $separator = $newline
        }

        $updated = $content + $separator + $profileBlock + $newline
    }
    else {
        $updated = $content + $newline + $newline +
            $profileBlock + $newline
    }

    $changed = Write-AtomicFile `
        -Path $state.Path `
        -Content $updated

    if ($changed) {
        Write-Status 'Managed fzf profile section updated.' Green
    }
    elseif (Test-Path -LiteralPath $state.Path -PathType Leaf) {
        Write-Status 'PowerShell profile integration is already current.' Gray
    }
    else {
        Write-Status 'PowerShell profile was not written.' Yellow
    }
}

# ============================================================
# Installation Verification
# ============================================================

function Test-FzfInstallation {
    Write-Section 'Installation verification'

    $fzf = Get-Application -Name 'fzf'

    if (-not $fzf) {
        Write-Status 'fzf executable was not found.' Red
        return $false
    }

    Write-Status "fzf executable: $($fzf.Source)" Green

    $versionOutput = & $fzf.Source --version 2>&1
    $versionExitCode = $LASTEXITCODE

    $versionValid = $false

    if ($versionExitCode -ne 0) {
        Write-Status 'Unable to determine fzf version.' Yellow
    }
    else {
        Write-Status "fzf version: $versionOutput" Green

        if ($versionOutput -match '^\s*(\d+)\.(\d+)\.(\d+)') {
            $version = [version]::new(
                [int]$Matches[1],
                [int]$Matches[2],
                [int]$Matches[3]
            )

            $versionValid = $version -ge [version]'0.53.0'

            if (-not $versionValid) {
                Write-Status 'Yazi requires fzf 0.53.0 or later.' Yellow
            }
        }
        else {
            Write-Status 'Unable to parse the fzf version.' Yellow
        }
    }

    foreach ($toolName in $script:Config.Tools.Keys) {
        $application = Get-Application -Name $toolName

        if ($application) {
            Write-Status "$toolName is available: $($application.Source)" Green
        }
        elseif ($toolName -eq 'fzf') {
            Write-Status "$toolName is unavailable." Red
        }
        else {
            Write-Status "$toolName is unavailable (optional)." Yellow
        }
    }

    $configExists = Test-Path `
        -LiteralPath $script:Config.File `
        -PathType Leaf

    $profileValid = $false

    try {
        $profileState = Get-FzfProfileState
        $profileValid = $profileState.BeginCount -eq 1
    }
    catch {
        Write-Status "Profile validation failed: $($_.Exception.Message)" Red
    }

    if ($configExists) {
        Write-Status 'fzf configuration file exists.' Green
    }
    else {
        Write-Status 'fzf configuration file is missing.' Red
    }

    if ($profileValid) {
        Write-Status 'PowerShell profile integration is valid.' Green
    }
    else {
        Write-Status 'PowerShell profile integration is missing or invalid.' Red
    }

    return (
        $null -ne $fzf -and
        $versionValid -and
        $configExists -and
        $profileValid
    )
}

# ============================================================
# Main
# ============================================================

try {
    Write-Host ''
    Write-Status 'PowerShell fzf Setup' Cyan
    Write-Status 'Cross-platform | Yazi-compatible' Gray

    # Validate profile ownership markers before any configuration write.
    # A malformed profile must stop the installer without changing files.
    $null = Get-FzfProfileState

    Update-ProcessPath

    Write-Section 'Discovering existing tools'

    foreach ($toolName in $script:Config.Tools.Keys) {
        if (Test-Application -Name $toolName) {
            Write-Status "$toolName detected." Green
        }
        else {
            Write-Status "$toolName not found." Yellow
        }
    }

    Write-Section 'Installing dependencies'
    Install-WindowsTools

    Update-ProcessPath

    Initialize-FzfConfiguration
    Update-FzfProfile

    Write-Section 'Final configuration'

    Write-Status "Configuration: $($script:Config.Directory)" White
    Write-Status "Options:       $($script:Config.File)" White
    Write-Status "Profile:       $($script:Config.Profile)" White

    $verified = Test-FzfInstallation

    Write-Host ''

    if ($verified) {
        Write-Status 'FZF SETUP COMPLETED.' Green
    }
    else {
        Write-Status (
            'Setup completed with outstanding dependency or verification issues.'
        ) Yellow
    }

    Write-Host ''
    Write-Status 'NEXT STEPS' Cyan

    Write-Host '1. Restart PowerShell or reload the profile:'
    Write-Host '   . $PROFILE.CurrentUserAllHosts'

    Write-Host ''
    Write-Host '2. Test fzf:'
    Write-Host '   fzf'

    Write-Host ''
}
catch {
    Write-Status "SETUP FAILED: $($_.Exception.Message)" Red
    throw
}
