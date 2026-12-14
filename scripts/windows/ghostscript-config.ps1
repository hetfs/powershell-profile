#Requires -Version 7.0

<#
.SYNOPSIS
    Configures Ghostscript integration in the PowerShell profile.

.DESCRIPTION
    Adds or updates a repository-managed Ghostscript configuration
    section in the user's Documents\PowerShell\profile.ps1.

    Managed command:
      - ghostscript

    Ownership:
      - Only the marked Ghostscript section is managed.
      - All content outside the managed section is preserved.
      - HETFSCustom.ps1 is never modified.
      - Existing commands are not overwritten.
      - Ghostscript is never installed or updated by this script.

.NOTES
    PowerShell 7.0+
    Windows only
    Ghostscript must already be installed.
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Platform Validation
# ============================================================

if (-not $IsWindows) {
    throw 'Ghostscript configuration supports Windows only.'
}

# ============================================================
# Profile Target
# ============================================================

$profileDirectory = Join-Path $HOME 'Documents\PowerShell'
$profilePath = Join-Path $profileDirectory 'profile.ps1'

$beginMarker = '# ===== BEGIN GHOSTSCRIPT CONFIGURATION ====='
$endMarker = '# ===== END GHOSTSCRIPT CONFIGURATION ====='

# ============================================================
# Configuration
# ============================================================

$configuration = @'
# ===== BEGIN GHOSTSCRIPT CONFIGURATION =====

# Ghostscript command-line integration.
#
# Commands:
#   ghostscript --version
#   ghostscript -h
#   ghostscript input.pdf -sDEVICE=png16m -o output.png
#
# Requirements:
#   - Windows
#   - PowerShell 7.0+
#   - Ghostscript (gswin64c.exe)
#
# Design:
#   - No profile-startup installation or network operations.
#   - No hardcoded Ghostscript installation version.
#   - Existing commands are preserved.

if ($IsWindows -and
    -not (Get-Command -Name 'ghostscript' -ErrorAction SilentlyContinue)) {

    function ghostscript {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [string[]]$Arguments
        )

        $command = Get-Command `
            -Name 'gswin64c.exe' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $command) {
            throw 'Ghostscript is not installed or gswin64c.exe is not available through PATH.'
        }

        & $command.Source @Arguments
    }
}

# ===== END GHOSTSCRIPT CONFIGURATION =====
'@

# ============================================================
# Validate Embedded Configuration
# ============================================================

if (
    -not $configuration.StartsWith(
        $beginMarker,
        [StringComparison]::Ordinal
    ) -or
    -not $configuration.TrimEnd().EndsWith(
        $endMarker,
        [StringComparison]::Ordinal
    )
) {
    throw 'The embedded Ghostscript configuration has invalid boundary markers.'
}

# ============================================================
# Create Profile Directory
# ============================================================

if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {

    if (-not $PSCmdlet.ShouldProcess(
        $profileDirectory,
        'Create PowerShell profile directory'
    )) {
        return
    }

    New-Item `
        -ItemType Directory `
        -Path $profileDirectory `
        -Force `
        -ErrorAction Stop |
        Out-Null
}

if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {
    throw "Profile directory does not exist: '$profileDirectory'."
}

# ============================================================
# Detect Existing Profile Encoding
# ============================================================

$encoding = [System.Text.UTF8Encoding]::new($false)
$existingContent = ''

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

    $existingContent = [System.IO.File]::ReadAllText(
        $profilePath,
        $encoding
    )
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
    throw 'Invalid Ghostscript profile markers. No changes were made.'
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
        throw 'The Ghostscript configuration markers are malformed.'
    }

    $endIndex += $endMarker.Length

    $prefix = $existingContent.Substring(0, $startIndex)
    $suffix = $existingContent.Substring($endIndex)

    $updatedContent = $prefix + $configuration + $suffix

    $operation = 'Update existing Ghostscript configuration'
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

    $operation = 'Append Ghostscript configuration'
}

# ============================================================
# Avoid Unnecessary Writes
# ============================================================

if ($updatedContent -ceq $existingContent) {
    Write-Host 'Ghostscript configuration is already up to date.' -ForegroundColor Green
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

    # Write the complete updated profile to a temporary file.

    [System.IO.File]::WriteAllText(
        $tempPath,
        $updatedContent,
        $encoding
    )

    # Recheck the target before committing.

    if (Test-Path -LiteralPath $profilePath -PathType Leaf) {

        $currentContent = [System.IO.File]::ReadAllText(
            $profilePath,
            $encoding
        )

        if ($currentContent -cne $existingContent) {
            throw 'The PowerShell profile changed during installation. No update was committed.'
        }

        # Replace the existing profile.
        # The temporary file is in the same directory.

        [System.IO.File]::Move(
            $tempPath,
            $profilePath,
            $true
        )
    }
    else {

        # Create the profile without overwriting a newly created file.

        [System.IO.File]::Move(
            $tempPath,
            $profilePath
        )
    }

    Write-Host ''
    Write-Host 'Ghostscript configuration installed successfully.' -ForegroundColor Green
    Write-Host "Profile: $profilePath" -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'Available command:' -ForegroundColor Cyan
    Write-Host '  ghostscript'
    Write-Host ''
    Write-Host 'Restart PowerShell or dot-source the profile to load the command.'

}
finally {

    if (Test-Path -LiteralPath $tempPath) {
        Remove-Item `
            -LiteralPath $tempPath `
            -Force `
            -ErrorAction SilentlyContinue
    }
}

