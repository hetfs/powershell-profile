# =======================================================
# PowerShell fzf Setup
# Author: Fredaw Lomdo (Adapted for fzf)
# Repository: https://github.com/hetfs/powershell-profile
# =======================================================

$ErrorActionPreference = 'Stop'

# -------------------------------------------------------
# Configuration Paths
# -------------------------------------------------------

$fzfConfigDirectory = Join-Path $HOME '.config/fzf'
$fzfConfigFile = Join-Path $fzfConfigDirectory 'fzf-options.conf'

# -------------------------------------------------------
# Helper Functions
# -------------------------------------------------------

function Write-Status {
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [string]$Color = 'White'
    )

    Write-Host $Message -ForegroundColor $Color
}

function Test-Command {
    param(
        [Parameter(Mandatory)]
        [string]$CommandName
    )

    return [bool](
        Get-Command -Name $CommandName -ErrorAction SilentlyContinue
    )
}

function Update-ProcessPath {
    if (-not $IsWindows -or -not $env:LOCALAPPDATA) {
        return
    }

    $wingetLinksPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links'

    if (
        (Test-Path -LiteralPath $wingetLinksPath -PathType Container) -and
        (($env:PATH -split [regex]::Escape([string][IO.Path]::PathSeparator)) -notcontains $wingetLinksPath)
    ) {
        $env:PATH = "$wingetLinksPath$([IO.Path]::PathSeparator)$env:PATH"
    }
}

function Add-ExecutableDirectory {
    param(
        [Parameter(Mandatory)]
        [string]$ExecutablePath
    )

    $directory = Split-Path -Parent $ExecutablePath

    if (
        (Test-Path -LiteralPath $ExecutablePath -PathType Leaf) -and
        (($env:PATH -split [regex]::Escape([string][IO.Path]::PathSeparator)) -notcontains $directory)
    ) {
        $env:PATH = "$directory$([IO.Path]::PathSeparator)$env:PATH"
    }
}

# -------------------------------------------------------
# Check Existing fzf Installation
# -------------------------------------------------------

Write-Status "`nChecking fzf installation..." Cyan

Update-ProcessPath

$fzfPaths = @(
    "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\junegunn.fzf_Microsoft.Winget.Source_8wekyb3d8bbwe\fzf.exe"
    "$env:ProgramFiles\WinGet\Packages\junegunn.fzf_Microsoft.Winget.Source_8wekyb3d8bbwe\fzf.exe"
    "$env:USERPROFILE\scoop\shims\fzf.exe"
    "$env:ProgramData\scoop\shims\fzf.exe"
    "$env:ChocolateyInstall\bin\fzf.exe"
    "$env:USERPROFILE\.fzf\bin\fzf.exe"
)

$fzfExecutable = Get-Command fzf -CommandType Application -ErrorAction SilentlyContinue

if ($fzfExecutable) {
    Write-Status "fzf found in PATH: $($fzfExecutable.Source)" Green
}
else {
    foreach ($path in $fzfPaths) {
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            Add-ExecutableDirectory -ExecutablePath $path

            Write-Status "Found fzf at: $path" Green
            break
        }
    }
}

# -------------------------------------------------------
# Tools Installation
# -------------------------------------------------------

$Tools = [ordered]@{
    fzf = 'junegunn.fzf'
    bat = 'sharkdp.bat'
    fd  = 'sharkdp.fd'
    rg  = 'BurntSushi.ripgrep.MSVC'
}

Write-Status "`nChecking required tools..." Cyan

$wingetAvailable = Test-Command winget

if (-not $wingetAvailable) {
    Write-Status 'WinGet is not available. Skipping automatic tool installation.' Yellow
}
else {
    foreach ($tool in $Tools.GetEnumerator()) {
        if (Test-Command $tool.Key) {
            Write-Status "$($tool.Key) is already installed." Gray
            continue
        }

        Write-Status "Installing $($tool.Key)..." Cyan

        try {
            & winget install `
                --id $tool.Value `
                --exact `
                --silent `
                --accept-package-agreements `
                --accept-source-agreements

            $exitCode = $LASTEXITCODE

            if ($exitCode -eq 0) {
                Write-Status "$($tool.Key) installation completed." Green
            }
            else {
                Write-Status "$($tool.Key) installation failed. WinGet exit code: $exitCode" Red
            }
        }
        catch {
            Write-Status "Failed to install $($tool.Key)." Red
            Write-Status "Error: $($_.Exception.Message)" Red
        }
    }
}

# Refresh command discovery for the current session.
Update-ProcessPath

# -------------------------------------------------------
# Verify fzf Installation
# -------------------------------------------------------

$fzfExecutable = Get-Command fzf -CommandType Application -ErrorAction SilentlyContinue

if (-not $fzfExecutable) {
    foreach ($path in $fzfPaths) {
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            Add-ExecutableDirectory -ExecutablePath $path
            break
        }
    }
}

# -------------------------------------------------------
# Create fzf Configuration Directory
# -------------------------------------------------------

Write-Status "`nPreparing fzf configuration directory..." Cyan

if (-not (Test-Path -LiteralPath $fzfConfigDirectory -PathType Container)) {
    New-Item -ItemType Directory -Path $fzfConfigDirectory -Force |
        Out-Null

    Write-Status "Created: $fzfConfigDirectory" Green
}
else {
    Write-Status "Configuration directory already exists: $fzfConfigDirectory" Gray
}

# -------------------------------------------------------
# Catppuccin Mocha Configuration
# -------------------------------------------------------

$fzfOptions = @'
# Catppuccin Mocha theme
# https://github.com/catppuccin/fzf
# https://github.com/catppuccin/fzf/blob/main/themes/catppuccin-fzf-mocha.ps1

--height=60%
--layout=reverse
--info=inline
--border
--input-label ' Input ' --header-label ' File Type '
--margin=1
--padding=1
--multi
--walker-skip=.git,node_modules,target
--preview="bat --color=always {}"
--preview-window="right:60%:wrap"

--bind="enter:become(nvim {+})"
--bind="ctrl-j:down,ctrl-k:up"
--bind="ctrl-d:preview-page-down,ctrl-u:preview-page-up"
--bind="ctrl-/:toggle-preview"
--bind=focus:transform-header:file

--color=bg+:#313244,bg:#1E1E2E,spinner:#F5E0DC,hl:#F38BA8
--color=fg:#CDD6F4,header:#F38BA8,info:#CBA6F7,pointer:#F5E0DC
--color=marker:#B4BEFE,fg+:#CDD6F4,prompt:#CBA6F7,hl+:#F38BA8
--color=selected-bg:#45475A
--color=border:#6C7086,label:#CDD6F4
--color=preview-border:#9999cc,preview-label:#ccccff
--color=list-border:#669966,list-label:#99cc99
--color=input-border:#996666,input-label:#ffcccc
--color=header-border:#6699cc,header-label:#99ccff
'@

# Write the configuration file.
[System.IO.File]::WriteAllText(
    $fzfConfigFile,
    $fzfOptions.Trim() + [Environment]::NewLine,
    [System.Text.UTF8Encoding]::new($false)
)

Write-Status "fzf options written to: $fzfConfigFile" Green

# -------------------------------------------------------
# Personal All-Hosts Profile Configuration
# -------------------------------------------------------

$FzfConfigBlock = @'
# ===== BEGIN FZF CONFIGURATION =====

if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $env:FZF_DEFAULT_OPTS_FILE = Join-Path $HOME '.config/fzf/fzf-options.conf'
}

# ===== END FZF CONFIGURATION =====
'@

# -------------------------------------------------------
# Create Profile Directory and File
# -------------------------------------------------------

$profilePath = $PROFILE.CurrentUserAllHosts
$profileDirectory = Split-Path -Parent $profilePath

if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {
    New-Item -ItemType Directory -Path $profileDirectory -Force |
        Out-Null
}

if (-not (Test-Path -LiteralPath $profilePath -PathType Leaf)) {
    Write-Status "Creating personal profile: $profilePath" Cyan

    New-Item -ItemType File -Path $profilePath -Force |
        Out-Null
}

# -------------------------------------------------------
# Add or Update the fzf Block in the Personal Profile
# -------------------------------------------------------

$beginMarker = '# ===== BEGIN FZF CONFIGURATION ====='
$endMarker = '# ===== END FZF CONFIGURATION ====='

# ReadAllText returns an empty string for an empty profile.
$profileContent = [System.IO.File]::ReadAllText($profilePath)

$hasBeginMarker = $profileContent.Contains($beginMarker)
$hasEndMarker = $profileContent.Contains($endMarker)

if ($hasBeginMarker -ne $hasEndMarker) {
    throw 'The fzf configuration has an incomplete marker pair. Repair the profile before running this installer again.'
}

if ($hasBeginMarker -and $hasEndMarker) {
    $pattern = '(?ms)^# ===== BEGIN FZF CONFIGURATION =====\r?\n.*?^# ===== END FZF CONFIGURATION =====\r?\n?'

    $markerMatches = [regex]::Matches($profileContent, $pattern)

    if ($markerMatches.Count -ne 1) {
        throw 'The fzf configuration markers are invalid or duplicated. Repair the profile before continuing.'
    }

    $profileContent = [regex]::Replace(
        $profileContent,
        $pattern,
        '',
        [System.Text.RegularExpressions.RegexOptions]::Singleline
    )

    Write-Status 'Existing fzf configuration found. Updating installer-managed block...' Yellow
}
else {
    Write-Status 'Adding fzf configuration to the personal all-hosts profile...' Cyan
}

$updatedProfile = $profileContent.TrimEnd()

if ($updatedProfile.Length -gt 0) {
    $updatedProfile += [Environment]::NewLine * 2
}

$updatedProfile += $FzfConfigBlock.Trim()

# # -------------------------------------------------------
# # Back Up Existing Profile
# # -------------------------------------------------------
#
# $profileBackup = "$profilePath.bak"
#
# if (Test-Path -LiteralPath $profilePath -PathType Leaf) {
#     Copy-Item -LiteralPath $profilePath -Destination $profileBackup -Force
#
#     Write-Status "Profile backup created: $profileBackup" Green
# }

# -------------------------------------------------------
# Write Updated Profile
# -------------------------------------------------------

[System.IO.File]::WriteAllText(
    $profilePath,
    $updatedProfile + [Environment]::NewLine,
    [System.Text.UTF8Encoding]::new($false)
)

Write-Status 'fzf profile configuration updated successfully.' Green

# -------------------------------------------------------
# Installation Verification
# -------------------------------------------------------

Write-Host ''
Write-Status 'FZF SETUP COMPLETE' Green

Update-ProcessPath

foreach ($toolName in $Tools.Keys) {
    if (Test-Command $toolName) {
        Write-Status "$toolName is available." Green
    }
    else {
        Write-Status "$toolName is not currently available in PATH." Yellow
    }
}

if (Test-Path -LiteralPath $fzfConfigFile -PathType Leaf) {
    Write-Status 'fzf configuration file exists.' Green
}
else {
    Write-Status 'fzf configuration file was not created.' Red
}

Write-Host ''
Write-Status 'CONFIGURATION:' Cyan
Write-Status "Directory: $fzfConfigDirectory" White
Write-Status "Options:   $fzfConfigFile" White
Write-Status "Profile:   $profilePath" White

Write-Host ''
Write-Status 'NEXT STEPS:' Cyan
Write-Status '1. Restart PowerShell or reload your profile:' White
Write-Host '   . $PROFILE.CurrentUserAllHosts'

Write-Host ''
Write-Status 'USAGE:' Cyan
Write-Status 'fzf     - Launch the fuzzy finder' White
Write-Status 'Ctrl+R  - Search command history (requires PSReadLine integration)' White

Write-Host ''
