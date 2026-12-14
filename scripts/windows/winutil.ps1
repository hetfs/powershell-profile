#Requires -Version 7.0

<#
.SYNOPSIS
    Installs the WinUtil integration into the Windows PowerShell profile.

.DESCRIPTION
    Adds or updates a repository-managed WinUtil configuration section
    in the user's Documents\PowerShell\profile.ps1.

    Managed commands:
      - winutil
      - winutildev
      - windev

    Ownership:
      - Only the marked WinUtil section is managed.
      - All content outside the managed section is preserved.
      - HETFSCustom.ps1 is never modified.
      - Existing profile content is never blindly overwritten.

.NOTES
    PowerShell 7.0+
    Windows only
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Platform Validation
# ============================================================

if (-not $IsWindows) {
    throw 'The WinUtil profile installer supports Windows only.'
}

# ============================================================
# Profile Target
# ============================================================

$profileDirectory = Join-Path $HOME 'Documents\PowerShell'
$profilePath = Join-Path $profileDirectory 'profile.ps1'

$beginMarker = '# ===== BEGIN WINUTIL CONFIGURATION ====='
$endMarker = '# ===== END WINUTIL CONFIGURATION ====='

# ============================================================
# Configuration
# ============================================================

$configuration = @'
# ===== BEGIN WINUTIL CONFIGURATION =====

# WinUtil: https://github.com/ChrisTitusTech/winutil
#
# Commands:
#   winutil     - Launch the official WinUtil endpoint.
#   winutildev  - Launch the development endpoint.
#   windev      - Compile and launch the local WinUtil repository.
#
# Requirements:
#   - PowerShell 7.0+
#   - Windows
#   - Git (windev only)
#
# Design:
#   - Windows-only integration.
#   - No profile-startup network operations.
#   - No automatic repository updates.
#   - No destructive repository operations.
#   - No modification of user-owned configuration.

if ($IsWindows) {

    # --------------------------------------------------------
    # Official WinUtil
    # --------------------------------------------------------

    if (-not (Get-Command -Name 'winutil' -CommandType Function -ErrorAction SilentlyContinue)) {

        function winutil {
            [CmdletBinding()]
            param(
                [Parameter(ValueFromRemainingArguments)]
                [object[]] $Arguments
            )

            $uri = 'https://christitus.com/win'

            $scriptContent = Invoke-RestMethod `
                -Uri $uri `
                -ErrorAction Stop

            if ([string]::IsNullOrWhiteSpace([string]$scriptContent)) {
                throw "WinUtil returned an empty script from '$uri'."
            }

            $scriptBlock = [ScriptBlock]::Create([string]$scriptContent)

            & $scriptBlock @Arguments
        }
    }

    # --------------------------------------------------------
    # WinUtil Development Endpoint
    # --------------------------------------------------------

    if (-not (Get-Command -Name 'winutildev' -CommandType Function -ErrorAction SilentlyContinue)) {

        function winutildev {
            [CmdletBinding()]
            param(
                [Parameter(ValueFromRemainingArguments)]
                [object[]] $Arguments
            )

            $override = Get-Command `
                -Name 'WinUtilDev_Override' `
                -ErrorAction SilentlyContinue

            if ($override) {
                & $override @Arguments
                return
            }

            $uri = 'https://christitus.com/windev'

            $scriptContent = Invoke-RestMethod `
                -Uri $uri `
                -ErrorAction Stop

            if ([string]::IsNullOrWhiteSpace([string]$scriptContent)) {
                throw "WinUtil development endpoint returned an empty script from '$uri'."
            }

            $scriptBlock = [ScriptBlock]::Create([string]$scriptContent)

            & $scriptBlock @Arguments
        }
    }

    # --------------------------------------------------------
    # Local WinUtil Development Repository
    # --------------------------------------------------------

    if (-not (Get-Command -Name 'windev' -CommandType Function -ErrorAction SilentlyContinue)) {

        function windev {
            [CmdletBinding()]
            param()

            $repositoryUrl = 'https://github.com/ChrisTitusTech/winutil.git'

            $repositoryParent = Join-Path $HOME 'github'
            $winutilRepo = Join-Path $repositoryParent 'winutil'

            $compileScript = Join-Path $winutilRepo 'Compile.ps1'
            $compiledScript = Join-Path $winutilRepo 'winutil.ps1'

            # Locate Git.

            $git = Get-Command `
                -Name 'git' `
                -CommandType Application `
                -ErrorAction SilentlyContinue

            if (-not $git) {
                throw 'Git is required to use windev. Install Git and try again.'
            }

            # Create repository parent.

            if (-not (Test-Path -LiteralPath $repositoryParent -PathType Container)) {
                New-Item `
                    -ItemType Directory `
                    -Path $repositoryParent `
                    -Force `
                    -ErrorAction Stop |
                    Out-Null
            }

            # Clone repository when missing.

            if (-not (Test-Path -LiteralPath $winutilRepo)) {

                Write-Host 'Cloning the WinUtil repository...' -ForegroundColor Cyan

                & $git.Source clone $repositoryUrl $winutilRepo

                if ($LASTEXITCODE -ne 0) {
                    throw "Git clone failed with exit code $LASTEXITCODE."
                }
            }

            # Validate repository directory.

            if (-not (Test-Path -LiteralPath $winutilRepo -PathType Container)) {
                throw "The WinUtil repository path is not a directory: '$winutilRepo'."
            }

            # Validate Git working tree.

            $gitStatus = & $git.Source -C $winutilRepo rev-parse --is-inside-work-tree 2>$null

            if ($LASTEXITCODE -ne 0 -or $gitStatus -ne 'true') {
                throw "The directory '$winutilRepo' is not a valid Git working tree."
            }

            # Validate repository origin.

            $remoteUrl = & $git.Source -C $winutilRepo remote get-url origin 2>$null

            if ($LASTEXITCODE -ne 0 -or
                [string]::IsNullOrWhiteSpace([string]$remoteUrl)) {
                throw 'Unable to determine the WinUtil repository origin.'
            }

            $allowedRemotes = @(
                'https://github.com/ChrisTitusTech/winutil.git'
                'https://github.com/ChrisTitusTech/winutil'
                'git@github.com:ChrisTitusTech/winutil.git'
                'ssh://git@github.com/ChrisTitusTech/winutil.git'
            )

            if ([string]$remoteUrl -notin $allowedRemotes) {
                throw "Unexpected Git remote '$remoteUrl'. Refusing to compile an unverified repository."
            }

            # Validate compilation script.

            if (-not (Test-Path -LiteralPath $compileScript -PathType Leaf)) {
                throw "WinUtil's Compile.ps1 was not found at '$compileScript'."
            }

            # Locate PowerShell 7.

            $pwsh = Get-Command `
                -Name 'pwsh' `
                -CommandType Application `
                -ErrorAction Stop

            # Compile local repository.

            Write-Host 'Compiling WinUtil...' -ForegroundColor Cyan

            Push-Location -LiteralPath $winutilRepo

            try {
                & $pwsh.Source -NoProfile -File $compileScript

                if ($LASTEXITCODE -ne 0) {
                    throw "WinUtil compilation failed with exit code $LASTEXITCODE."
                }
            }
            finally {
                Pop-Location
            }

            # Validate generated script.

            if (-not (Test-Path -LiteralPath $compiledScript -PathType Leaf)) {
                throw "WinUtil compilation did not produce '$compiledScript'."
            }

            $compiledFile = Get-Item `
                -LiteralPath $compiledScript `
                -ErrorAction Stop

            if ($compiledFile.Length -eq 0) {
                throw "The generated WinUtil script is empty: '$compiledScript'."
            }

            # Launch compiled WinUtil.

            Write-Host 'Launching WinUtil...' -ForegroundColor Green

            $argumentList = '-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $compiledScript

            Start-Process `
                -FilePath $pwsh.Source `
                -WorkingDirectory $winutilRepo `
                -ArgumentList $argumentList `
                -ErrorAction Stop
        }
    }
}

# ===== END WINUTIL CONFIGURATION =====
'@

# ============================================================
# Validate Configuration Markers
# ============================================================

if (-not $configuration.StartsWith($beginMarker, [StringComparison]::Ordinal) -or
    -not $configuration.TrimEnd().EndsWith($endMarker, [StringComparison]::Ordinal)) {
    throw 'The embedded WinUtil configuration has invalid boundary markers.'
}

# ============================================================
# Create Profile Directory
# ============================================================

if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {

    if ($PSCmdlet.ShouldProcess($profileDirectory, 'Create PowerShell profile directory')) {
        New-Item `
            -ItemType Directory `
            -Path $profileDirectory `
            -Force `
            -ErrorAction Stop |
            Out-Null
    }
}

if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {
    throw "Profile directory does not exist: '$profileDirectory'."
}

# ============================================================
# Read Existing Profile
# ============================================================

$existingContent = ''

if (Test-Path -LiteralPath $profilePath -PathType Leaf) {
    $existingContent = [System.IO.File]::ReadAllText($profilePath)
}
elseif (Test-Path -LiteralPath $profilePath) {
    throw "Profile path exists but is not a file: '$profilePath'."
}

# ============================================================
# Validate Existing Managed Section
# ============================================================

$beginCount = [regex]::Matches(
    $existingContent,
    [regex]::Escape($beginMarker)
).Count

$endCount = [regex]::Matches(
    $existingContent,
    [regex]::Escape($endMarker)
).Count

if ($beginCount -ne $endCount -or $beginCount -gt 1) {
    throw 'Invalid WinUtil profile markers. No changes were made.'
}

# ============================================================
# Construct Updated Profile
# ============================================================

if ($beginCount -eq 1) {

    $startIndex = $existingContent.IndexOf(
        $beginMarker,
        [StringComparison]::Ordinal
    )

    $endIndex = $existingContent.IndexOf(
        $endMarker,
        $startIndex,
        [StringComparison]::Ordinal
    )

    if ($endIndex -lt $startIndex) {
        throw 'The WinUtil configuration markers are malformed.'
    }

    $endIndex += $endMarker.Length

    $prefix = $existingContent.Substring(0, $startIndex)
    $suffix = $existingContent.Substring($endIndex)

    $updatedContent = $prefix + $configuration + $suffix

    $operation = 'Update existing WinUtil configuration'
}
else {

    $separator = if (
        [string]::IsNullOrEmpty($existingContent) -or
        $existingContent.EndsWith("`n") -or
        $existingContent.EndsWith("`r")
    ) {
        ''
    }
    else {
        [Environment]::NewLine
    }

    $updatedContent = $existingContent + $separator + $configuration

    $operation = 'Append WinUtil configuration'
}

# ============================================================
# Avoid Unnecessary Writes
# ============================================================

if ($updatedContent -ceq $existingContent) {
    Write-Host 'WinUtil configuration is already up to date.' -ForegroundColor Green
    return
}

# ============================================================
# Commit Profile Update
# ============================================================

if (-not $PSCmdlet.ShouldProcess($profilePath, $operation)) {
    return
}

$tempPath = Join-Path $profileDirectory (
    '.profile.ps1.' + [guid]::NewGuid().ToString('N') + '.tmp'
)

try {

    # Preserve the existing encoding when a profile already exists.
    # New profiles use UTF-8 without BOM.

    $encoding = [System.Text.UTF8Encoding]::new($false)

    if (Test-Path -LiteralPath $profilePath -PathType Leaf) {

        $bytes = [System.IO.File]::ReadAllBytes($profilePath)

        if (
            $bytes.Length -ge 3 -and
            $bytes[0] -eq 0xEF -and
            $bytes[1] -eq 0xBB -and
            $bytes[2] -eq 0xBF
        ) {
            $encoding = [System.Text.UTF8Encoding]::new($true)
        }
        elseif (
            $bytes.Length -ge 2 -and
            $bytes[0] -eq 0xFF -and
            $bytes[1] -eq 0xFE
        ) {
            $encoding = [System.Text.UnicodeEncoding]::new($false, $true)
        }
        elseif (
            $bytes.Length -ge 2 -and
            $bytes[0] -eq 0xFE -and
            $bytes[1] -eq 0xFF
        ) {
            $encoding = [System.Text.UnicodeEncoding]::new($true, $true)
        }
    }

    [System.IO.File]::WriteAllText(
        $tempPath,
        $updatedContent,
        $encoding
    )

    # Recheck the target before committing to avoid replacing
    # a profile that changed while this installer was running.

    if (Test-Path -LiteralPath $profilePath -PathType Leaf) {
        $currentContent = [System.IO.File]::ReadAllText(
            $profilePath,
            $encoding
        )

        if ($currentContent -cne $existingContent) {
            throw 'The PowerShell profile changed during installation. No update was committed.'
        }

        [System.IO.File]::Replace(
            $tempPath,
            $profilePath,
            $null
        )
    }
    else {
        [System.IO.File]::Move(
            $tempPath,
            $profilePath
        )
    }

    Write-Host ''
    Write-Host 'WinUtil configuration installed successfully.' -ForegroundColor Green
    Write-Host "Profile: $profilePath" -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'Available commands:' -ForegroundColor Cyan
    Write-Host '  winutil'
    Write-Host '  winutildev'
    Write-Host '  windev'
    Write-Host ''
    Write-Host 'Restart PowerShell or dot-source the profile to load the commands.'

}
finally {
    if (Test-Path -LiteralPath $tempPath) {
        Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
    }
}
