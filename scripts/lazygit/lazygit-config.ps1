#Requires -Version 7.0

<#
.SYNOPSIS
    Installs, validates, or removes the HETFS LazyGit configuration.

.DESCRIPTION
    Manages two HETFS-owned resources:

      1. LazyGit configuration:
         Repository: .config/lazygit/hetfs.yml
         Runtime:    ~/.config/lazygit/hetfs.yml

      2. LazyGit PowerShell launcher:
         Profile:    $PROFILE.CurrentUserAllHosts
         Function:   lg

    Configuration ownership:
      - hetfs.yml: HETFS-managed.
      - config.yml: User-owned.
      - Repository-specific LazyGit configuration: Repository-owned.
      - The marked lg profile block: HETFS-managed.
      - All profile content outside the marked block: User-owned.

    The script never modifies user-owned or repository-owned configuration.

    Existing configuration files are replaced only when they contain the
    expected HETFS ownership identifier.

    Profile changes are restricted to the HETFS LazyGit marker block.
    Malformed or duplicate markers cause the operation to fail safely.

    Writes use temporary files in the destination directory and same-
    filesystem moves. Existing content is retained in memory for rollback
    when post-write verification fails.

.PARAMETER Action
    Install: Deploy or update both HETFS-managed resources.
    Test:    Verify both HETFS-managed resources.
    Remove:  Remove both HETFS-managed resources.

.EXAMPLE
    ./scripts/lazygit/lazygit-config.ps1

.EXAMPLE
    ./scripts/lazygit/lazygit-config.ps1 -Action Install

.EXAMPLE
    ./scripts/lazygit/lazygit-config.ps1 -Action Test

.EXAMPLE
    ./scripts/lazygit/lazygit-config.ps1 -Action Remove

.EXAMPLE
    ./scripts/lazygit/lazygit-config.ps1 -Action Install -WhatIf

.NOTES
    Repository:
        https://github.com/hetfs/powershell-profile

    Minimum PowerShell version:
        7.0

    Exit codes:
        0 = Success
        1 = Failure or verification mismatch
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
)]
param(
    [ValidateSet('Install', 'Test', 'Remove')]
    [string]$Action = 'Install'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================================
# Constants
# ============================================================================

$script:OwnershipIdentifier = '# HETFS LazyGit Configuration'

$script:ConfigurationFileName = 'hetfs.yml'
$script:ConfigurationDirectoryName = 'lazygit'
$script:ConfigurationSourceRelativePath = '.config/lazygit/hetfs.yml'

$script:ProfileBeginMarker = '# ===== BEGIN LAZYGIT CONFIGURATION ====='
$script:ProfileEndMarker = '# ===== END LAZYGIT CONFIGURATION ====='

$script:LazyGitProfileBlock = @'
# ===== BEGIN LAZYGIT CONFIGURATION =====

function lg {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    $repositoryRoot = $env:HETFS_POWERSHELL_PROFILE_ROOT

    if ([string]::IsNullOrWhiteSpace($repositoryRoot)) {
        throw 'HETFS_POWERSHELL_PROFILE_ROOT is not configured.'
    }

    $launcher = Join-Path `
        -Path $repositoryRoot `
        -ChildPath 'scripts/lazygit/lazygit.ps1'

    if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) {
        throw "LazyGit launcher not found: $launcher"
    }

    if ($null -eq $Arguments -or $Arguments.Count -eq 0) {
        & $launcher
        return
    }

    & $launcher @Arguments
}

# ===== END LAZYGIT CONFIGURATION =====
'@

# ============================================================================
# Path Resolution
# ============================================================================

function Get-RepositoryRoot {
    $repositoryRoot = Join-Path -Path $PSScriptRoot -ChildPath '../..'

    $resolvedRoot = Resolve-Path `
        -LiteralPath $repositoryRoot `
        -ErrorAction Stop

    return $resolvedRoot.ProviderPath
}

function Get-ConfigurationPaths {
    if ([string]::IsNullOrWhiteSpace($HOME)) {
        throw 'The user home directory could not be determined.'
    }

    if ([string]::IsNullOrWhiteSpace($PROFILE.CurrentUserAllHosts)) {
        throw 'The CurrentUserAllHosts PowerShell profile path could not be determined.'
    }

    $repositoryRoot = Get-RepositoryRoot

    $sourcePath = Join-Path `
        -Path $repositoryRoot `
        -ChildPath $script:ConfigurationSourceRelativePath

    $configurationDirectory = Join-Path `
        -Path $HOME `
        -ChildPath ".config/$script:ConfigurationDirectoryName"

    $destinationPath = Join-Path `
        -Path $configurationDirectory `
        -ChildPath $script:ConfigurationFileName

    return [PSCustomObject]@{
        RepositoryRoot         = $repositoryRoot
        SourcePath             = $sourcePath
        ConfigurationDirectory = $configurationDirectory
        DestinationPath        = $destinationPath
        ProfilePath            = $PROFILE.CurrentUserAllHosts
    }
}

# ============================================================================
# Path Safety
# ============================================================================

function Assert-NotReparsePoint {
    param(
        [Parameter(Mandatory)]
        [string]$LiteralPath
    )

    if (-not (Test-Path -LiteralPath $LiteralPath)) {
        return
    }

    $item = Get-Item -LiteralPath $LiteralPath -Force

    if (
        $item.Attributes -band
        [System.IO.FileAttributes]::ReparsePoint
    ) {
        throw "Reparse points are not permitted: $LiteralPath"
    }
}

function Assert-SafeConfigurationDirectory {
    param(
        [Parameter(Mandatory)]
        [string]$ConfigurationDirectory
    )

    $configRoot = Join-Path -Path $HOME -ChildPath '.config'

    Assert-NotReparsePoint -LiteralPath $configRoot

    if (Test-Path -LiteralPath $configRoot) {
        if (-not (Test-Path -LiteralPath $configRoot -PathType Container)) {
            throw "The configuration path is not a directory: $configRoot"
        }
    }

    Assert-NotReparsePoint -LiteralPath $ConfigurationDirectory

    if (Test-Path -LiteralPath $ConfigurationDirectory) {
        if (
            -not (
                Test-Path -LiteralPath $ConfigurationDirectory `
                    -PathType Container
            )
        ) {
            throw "The LazyGit configuration path is not a directory: $ConfigurationDirectory"
        }
    }
}

function Assert-SafeSourceFile {
    param(
        [Parameter(Mandatory)]
        [string]$SourcePath
    )

    if (-not (Test-Path -LiteralPath $SourcePath -PathType Leaf)) {
        throw "The LazyGit configuration source was not found: $SourcePath"
    }

    Assert-NotReparsePoint -LiteralPath $SourcePath
}

function Assert-SafeDestinationFile {
    param(
        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    if (-not (Test-Path -LiteralPath $DestinationPath)) {
        return
    }

    if (-not (Test-Path -LiteralPath $DestinationPath -PathType Leaf)) {
        throw "The destination exists but is not a regular file: $DestinationPath"
    }

    Assert-NotReparsePoint -LiteralPath $DestinationPath
}

function Assert-SafeProfilePath {
    param(
        [Parameter(Mandatory)]
        [string]$ProfilePath
    )

    $profileDirectory = Split-Path -Path $ProfilePath -Parent

    if ([string]::IsNullOrWhiteSpace($profileDirectory)) {
        throw "The PowerShell profile directory could not be determined: $ProfilePath"
    }

    Assert-NotReparsePoint -LiteralPath $profileDirectory

    if (Test-Path -LiteralPath $profileDirectory) {
        if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {
            throw "The PowerShell profile parent path is not a directory: $profileDirectory"
        }
    }

    if (Test-Path -LiteralPath $ProfilePath) {
        if (-not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
            throw "The PowerShell profile path is not a regular file: $ProfilePath"
        }

        Assert-NotReparsePoint -LiteralPath $ProfilePath
    }
}

# ============================================================================
# Configuration Validation
# ============================================================================

function Read-ConfigurationBytes {
    param(
        [Parameter(Mandatory)]
        [string]$LiteralPath
    )

    $bytes = [System.IO.File]::ReadAllBytes($LiteralPath)

    if ($bytes.Length -eq 0) {
        throw "The configuration file is empty: $LiteralPath"
    }

    $encoding = [System.Text.UTF8Encoding]::new($false, $true)

    try {
        $content = $encoding.GetString($bytes)
    }
    catch {
        throw "The configuration file is not valid UTF-8: $LiteralPath"
    }

    if ($content.Contains([char]0)) {
        throw "The configuration file contains a null character: $LiteralPath"
    }

    $ownershipPattern = (
        '(?m)^[ \t]*' +
        [regex]::Escape($script:OwnershipIdentifier) +
        '[ \t]*\r?$'
    )

    if ($content -notmatch $ownershipPattern) {
        throw "The HETFS ownership identifier is missing: $LiteralPath"
    }

    return [PSCustomObject]@{
        Bytes   = $bytes
        Content = $content
    }
}

function Test-ByteEquality {
    param(
        [Parameter(Mandatory)]
        [byte[]]$First,

        [Parameter(Mandatory)]
        [byte[]]$Second
    )

    if ($First.Length -ne $Second.Length) {
        return $false
    }

    for ($index = 0; $index -lt $First.Length; $index++) {
        if ($First[$index] -ne $Second[$index]) {
            return $false
        }
    }

    return $true
}

function Test-ManagedConfiguration {
    param(
        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    if (-not (Test-Path -LiteralPath $DestinationPath -PathType Leaf)) {
        return $false
    }

    $null = Read-ConfigurationBytes -LiteralPath $DestinationPath

    return $true
}

# ============================================================================
# Atomic Configuration File Transaction
# ============================================================================

function Write-AtomicConfiguration {
    param(
        [Parameter(Mandatory)]
        [string]$DestinationPath,

        [Parameter(Mandatory)]
        [byte[]]$DesiredBytes
    )

    $directory = Split-Path -Path $DestinationPath -Parent

    $temporaryPath = Join-Path -Path $directory -ChildPath (
        ".$script:ConfigurationFileName.$([guid]::NewGuid().ToString('N')).tmp"
    )

    $rollbackPath = Join-Path -Path $directory -ChildPath (
        ".$script:ConfigurationFileName.$([guid]::NewGuid().ToString('N')).rollback"
    )

    $destinationExists = Test-Path `
        -LiteralPath $DestinationPath `
        -PathType Leaf

    $previousBytes = $null
    $replacementCommitted = $false

    if ($destinationExists) {
        $previousBytes = [System.IO.File]::ReadAllBytes($DestinationPath)
    }

    try {
        $stream = [System.IO.FileStream]::new(
            $temporaryPath,
            [System.IO.FileMode]::CreateNew,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::None
        )

        try {
            $stream.Write($DesiredBytes, 0, $DesiredBytes.Length)
            $stream.Flush($true)
        }
        finally {
            $stream.Dispose()
        }

        $stagedBytes = [System.IO.File]::ReadAllBytes($temporaryPath)

        if (-not (Test-ByteEquality -First $DesiredBytes -Second $stagedBytes)) {
            throw 'Staged configuration verification failed.'
        }

        Assert-SafeConfigurationDirectory -ConfigurationDirectory $directory
        Assert-SafeDestinationFile -DestinationPath $DestinationPath

        if (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
            if (-not (Test-ManagedConfiguration -DestinationPath $DestinationPath)) {
                throw 'The destination is not an HETFS-managed configuration file.'
            }
        }

        [System.IO.File]::Move(
            $temporaryPath,
            $DestinationPath,
            $true
        )

        $replacementCommitted = $true

        $writtenBytes = [System.IO.File]::ReadAllBytes($DestinationPath)

        if (-not (Test-ByteEquality -First $DesiredBytes -Second $writtenBytes)) {
            throw 'Post-write configuration verification failed.'
        }
    }
    catch {
        $originalError = $_

        if ($replacementCommitted) {
            try {
                if ($null -ne $previousBytes) {
                    [System.IO.File]::WriteAllBytes(
                        $rollbackPath,
                        $previousBytes
                    )

                    [System.IO.File]::Move(
                        $rollbackPath,
                        $DestinationPath,
                        $true
                    )
                }
                else {
                    [System.IO.File]::Delete($DestinationPath)
                }
            }
            catch {
                throw (
                    "Configuration deployment failed and rollback also failed. " +
                    "Deployment error: $($originalError.Exception.Message). " +
                    "Rollback error: $($_.Exception.Message)"
                )
            }
        }

        throw $originalError
    }
    finally {
        if (Test-Path -LiteralPath $temporaryPath) {
            Remove-Item -LiteralPath $temporaryPath -Force
        }

        if (Test-Path -LiteralPath $rollbackPath) {
            Remove-Item -LiteralPath $rollbackPath -Force
        }
    }
}

# ============================================================================
# PowerShell Profile Encoding
# ============================================================================

function Get-ProfileEncoding {
    param(
        [Parameter(Mandatory)]
        [byte[]]$Bytes
    )

    if (
        $Bytes.Length -ge 3 -and
        $Bytes[0] -eq 0xEF -and
        $Bytes[1] -eq 0xBB -and
        $Bytes[2] -eq 0xBF
    ) {
        return [PSCustomObject]@{
            Encoding = [System.Text.UTF8Encoding]::new($false, $true)
            Bom      = [byte[]](0xEF, 0xBB, 0xBF)
        }
    }

    if (
        $Bytes.Length -ge 2 -and
        $Bytes[0] -eq 0xFF -and
        $Bytes[1] -eq 0xFE
    ) {
        return [PSCustomObject]@{
            Encoding = [System.Text.UnicodeEncoding]::new($false, $false, $true)
            Bom      = [byte[]](0xFF, 0xFE)
        }
    }

    if (
        $Bytes.Length -ge 2 -and
        $Bytes[0] -eq 0xFE -and
        $Bytes[1] -eq 0xFF
    ) {
        return [PSCustomObject]@{
            Encoding = [System.Text.UnicodeEncoding]::new($true, $false, $true)
            Bom      = [byte[]](0xFE, 0xFF)
        }
    }

    return [PSCustomObject]@{
        Encoding = [System.Text.UTF8Encoding]::new($false, $true)
        Bom      = [byte[]]@()
    }
}

function ConvertTo-ProfileBytes {
    param(
        [Parameter(Mandatory)]
        [string]$Content,

        [Parameter(Mandatory)]
        [System.Text.Encoding]$Encoding,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [byte[]]$Bom
    )

    $contentBytes = $Encoding.GetBytes($Content)

    if ($Bom.Length -eq 0) {
        return ,$contentBytes
    }

    $memoryStream = [System.IO.MemoryStream]::new()

    try {
        $memoryStream.Write($Bom, 0, $Bom.Length)
        $memoryStream.Write($contentBytes, 0, $contentBytes.Length)

        return ,$memoryStream.ToArray()
    }
    finally {
        $memoryStream.Dispose()
    }
}

# ============================================================================
# PowerShell Profile State
# ============================================================================

function Get-LazyGitProfileState {
    param(
        [Parameter(Mandatory)]
        [string]$ProfilePath
    )

    Assert-SafeProfilePath -ProfilePath $ProfilePath

    $newline = [Environment]::NewLine

    if (-not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
        return [PSCustomObject]@{
            Path       = $ProfilePath
            Content    = ''
            Exists     = $false
            HasBlock   = $false
            Match      = $null
            Encoding   = [System.Text.UTF8Encoding]::new($false, $true)
            Bom        = [byte[]]@()
            NewLine    = $newline
        }
    }

    $bytes = [System.IO.File]::ReadAllBytes($ProfilePath)

    $encodingInfo = Get-ProfileEncoding -Bytes $bytes

    $contentOffset = $encodingInfo.Bom.Length
    $contentLength = $bytes.Length - $contentOffset

    try {
        $content = $encodingInfo.Encoding.GetString(
            $bytes,
            $contentOffset,
            $contentLength
        )
    }
    catch {
        throw "The PowerShell profile contains invalid text encoding: $ProfilePath"
    }

    if ($content.Contains([char]0)) {
        throw "The PowerShell profile contains null characters: $ProfilePath"
    }

    if ($content -match "`r`n") {
        $newline = "`r`n"
    }
    elseif ($content.Contains("`n")) {
        $newline = "`n"
    }
    elseif ($content.Contains("`r")) {
        $newline = "`r"
    }

    $beginPattern = (
        '(?m)^[ \t]*' +
        [regex]::Escape($script:ProfileBeginMarker) +
        '[ \t]*\r?$'
    )

    $endPattern = (
        '(?m)^[ \t]*' +
        [regex]::Escape($script:ProfileEndMarker) +
        '[ \t]*\r?$'
    )

    $beginMatches = [regex]::Matches($content, $beginPattern)
    $endMatches = [regex]::Matches($content, $endPattern)

    if ($beginMatches.Count -ne $endMatches.Count) {
        throw (
            "The LazyGit profile markers are incomplete. " +
            "Refusing to modify: $ProfilePath"
        )
    }

    if ($beginMatches.Count -gt 1) {
        throw (
            "Duplicate LazyGit profile markers were found. " +
            "Refusing to modify: $ProfilePath"
        )
    }

    $blockMatch = $null

    if ($beginMatches.Count -eq 1) {
        $blockPattern = (
            '(?ms)^' +
            [regex]::Escape($script:ProfileBeginMarker) +
            '\r?\n.*?^' +
            [regex]::Escape($script:ProfileEndMarker) +
            '(?=[ \t]*\r?$)'
        )

        $blockMatch = [regex]::Match($content, $blockPattern)

        if (-not $blockMatch.Success) {
            throw (
                "The LazyGit profile block is malformed. " +
                "Refusing to modify: $ProfilePath"
            )
        }
    }

    return [PSCustomObject]@{
        Path       = $ProfilePath
        Content    = $content
        Exists     = $true
        HasBlock   = ($null -ne $blockMatch)
        Match      = $blockMatch
        Encoding   = $encodingInfo.Encoding
        Bom        = $encodingInfo.Bom
        NewLine    = $newline
    }
}

# ============================================================================
# Atomic Profile Transaction
# ============================================================================

function Write-AtomicProfile {
    param(
        [Parameter(Mandatory)]
        [string]$ProfilePath,

        [Parameter(Mandatory)]
        [string]$Content,

        [Parameter(Mandatory)]
        [System.Text.Encoding]$Encoding,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [byte[]]$Bom
    )

    $directory = Split-Path -Path $ProfilePath -Parent

    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        $null = New-Item -Path $directory -ItemType Directory -Force
    }

    Assert-SafeProfilePath -ProfilePath $ProfilePath

    $temporaryPath = Join-Path -Path $directory -ChildPath (
        ".lazygit-profile.$([guid]::NewGuid().ToString('N')).tmp"
    )

    $rollbackPath = Join-Path -Path $directory -ChildPath (
        ".lazygit-profile.$([guid]::NewGuid().ToString('N')).rollback"
    )

    $desiredBytes = ConvertTo-ProfileBytes `
        -Content $Content `
        -Encoding $Encoding `
        -Bom $Bom

    $destinationExists = Test-Path `
        -LiteralPath $ProfilePath `
        -PathType Leaf

    $previousBytes = $null
    $replacementCommitted = $false

    if ($destinationExists) {
        $previousBytes = [System.IO.File]::ReadAllBytes($ProfilePath)
    }

    try {
        [System.IO.File]::WriteAllBytes($temporaryPath, $desiredBytes)

        $stagedBytes = [System.IO.File]::ReadAllBytes($temporaryPath)

        if (-not (Test-ByteEquality -First $desiredBytes -Second $stagedBytes)) {
            throw 'Staged PowerShell profile verification failed.'
        }

        Assert-SafeProfilePath -ProfilePath $ProfilePath

        [System.IO.File]::Move(
            $temporaryPath,
            $ProfilePath,
            $true
        )

        $replacementCommitted = $true

        $writtenBytes = [System.IO.File]::ReadAllBytes($ProfilePath)

        if (-not (Test-ByteEquality -First $desiredBytes -Second $writtenBytes)) {
            throw 'Post-write PowerShell profile verification failed.'
        }
    }
    catch {
        $originalError = $_

        if ($replacementCommitted) {
            try {
                if ($null -ne $previousBytes) {
                    [System.IO.File]::WriteAllBytes(
                        $rollbackPath,
                        $previousBytes
                    )

                    [System.IO.File]::Move(
                        $rollbackPath,
                        $ProfilePath,
                        $true
                    )
                }
                else {
                    [System.IO.File]::Delete($ProfilePath)
                }
            }
            catch {
                throw (
                    "PowerShell profile deployment failed and rollback also failed. " +
                    "Deployment error: $($originalError.Exception.Message). " +
                    "Rollback error: $($_.Exception.Message)"
                )
            }
        }

        throw $originalError
    }
    finally {
        if (Test-Path -LiteralPath $temporaryPath) {
            Remove-Item -LiteralPath $temporaryPath -Force
        }

        if (Test-Path -LiteralPath $rollbackPath) {
            Remove-Item -LiteralPath $rollbackPath -Force
        }
    }
}

# ============================================================================
# Profile Block Management
# ============================================================================

function Get-DesiredLazyGitProfileBlock {
    param(
        [Parameter(Mandatory)]
        [string]$NewLine
    )

    return (
        $script:LazyGitProfileBlock -replace "`r`n|`n|`r", $NewLine
    ).TrimEnd("`r", "`n")
}

function Update-LazyGitProfile {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Install', 'Test', 'Remove')]
        [string]$Operation,

        [Parameter(Mandatory)]
        [string]$ProfilePath
    )

    $state = Get-LazyGitProfileState -ProfilePath $ProfilePath

    $desiredBlock = Get-DesiredLazyGitProfileBlock `
        -NewLine $state.NewLine

    switch ($Operation) {
        'Test' {
            if (-not $state.HasBlock) {
                throw "The HETFS LazyGit profile block is not installed: $ProfilePath"
            }

            if ($state.Match.Value -cne $desiredBlock) {
                throw (
                    "The HETFS LazyGit profile block differs from the repository version: " +
                    $ProfilePath
                )
            }

            Write-Host 'HETFS LazyGit profile configuration is valid.' `
                -ForegroundColor Green

            Write-Host "  $ProfilePath"
        }

        'Install' {
            if ($state.HasBlock -and $state.Match.Value -ceq $desiredBlock) {
                Write-Host 'HETFS LazyGit profile configuration is already up to date.' `
                    -ForegroundColor Green

                return
            }

            if ($state.HasBlock) {
                $updatedContent = (
                    $state.Content.Substring(0, $state.Match.Index) +
                    $desiredBlock +
                    $state.Content.Substring(
                        $state.Match.Index + $state.Match.Length
                    )
                )
            }
            else {
                if ($state.Content.Length -eq 0) {
                    $separator = ''
                }
                elseif (
                    $state.Content.EndsWith("`n") -or
                    $state.Content.EndsWith("`r")
                ) {
                    $separator = $state.NewLine
                }
                else {
                    $separator = $state.NewLine + $state.NewLine
                }

                $updatedContent = (
                    $state.Content +
                    $separator +
                    $desiredBlock +
                    $state.NewLine
                )
            }

            if (
                -not $PSCmdlet.ShouldProcess(
                    $ProfilePath,
                    'Install or update the HETFS LazyGit profile block'
                )
            ) {
                return
            }

            Write-AtomicProfile `
                -ProfilePath $ProfilePath `
                -Content $updatedContent `
                -Encoding $state.Encoding `
                -Bom $state.Bom

            Write-Host 'Installed HETFS LazyGit profile configuration.' `
                -ForegroundColor Green

            Write-Host "  $ProfilePath"
        }

        'Remove' {
            if (-not $state.HasBlock) {
                Write-Host 'HETFS LazyGit profile configuration is not installed.' `
                    -ForegroundColor Yellow

                return
            }

            $updatedContent = (
                $state.Content.Substring(0, $state.Match.Index) +
                $state.Content.Substring(
                    $state.Match.Index + $state.Match.Length
                )
            )

            if (
                -not $PSCmdlet.ShouldProcess(
                    $ProfilePath,
                    'Remove the HETFS LazyGit profile block'
                )
            ) {
                return
            }

            Write-AtomicProfile `
                -ProfilePath $ProfilePath `
                -Content $updatedContent `
                -Encoding $state.Encoding `
                -Bom $state.Bom

            Write-Host 'Removed HETFS LazyGit profile configuration.' `
                -ForegroundColor Green

            Write-Host "  $ProfilePath"
        }
    }
}

# ============================================================================
# Install
# ============================================================================

function Install-LazyGitConfiguration {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Paths
    )

    # ------------------------------------------------------------------------
    # Install the HETFS LazyGit configuration file.
    # ------------------------------------------------------------------------

    Assert-SafeSourceFile -SourcePath $Paths.SourcePath

    $source = Read-ConfigurationBytes -LiteralPath $Paths.SourcePath

    Assert-SafeConfigurationDirectory `
        -ConfigurationDirectory $Paths.ConfigurationDirectory

    Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

    $configurationNeedsUpdate = $true

    if (Test-Path -LiteralPath $Paths.DestinationPath -PathType Leaf) {
        if (-not (Test-ManagedConfiguration -DestinationPath $Paths.DestinationPath)) {
            throw (
                "Refusing to overwrite a file that is not HETFS-managed: " +
                $Paths.DestinationPath
            )
        }

        $existingBytes = [System.IO.File]::ReadAllBytes(
            $Paths.DestinationPath
        )

        if (
            Test-ByteEquality `
                -First $source.Bytes `
                -Second $existingBytes
        ) {
            $configurationNeedsUpdate = $false

            Write-Host 'LazyGit configuration is already up to date.' `
                -ForegroundColor Green
        }
    }

    if ($configurationNeedsUpdate) {
        if (
            $PSCmdlet.ShouldProcess(
                $Paths.DestinationPath,
                'Install or update HETFS LazyGit configuration'
            )
        ) {
            $configRoot = Join-Path -Path $HOME -ChildPath '.config'

            if (-not (Test-Path -LiteralPath $configRoot)) {
                $null = New-Item -Path $configRoot -ItemType Directory
            }

            Assert-NotReparsePoint -LiteralPath $configRoot

            if (-not (Test-Path -LiteralPath $Paths.ConfigurationDirectory)) {
                $null = New-Item `
                    -Path $Paths.ConfigurationDirectory `
                    -ItemType Directory
            }

            Assert-SafeConfigurationDirectory `
                -ConfigurationDirectory $Paths.ConfigurationDirectory

            Write-AtomicConfiguration `
                -DestinationPath $Paths.DestinationPath `
                -DesiredBytes $source.Bytes

            Write-Host 'Installed HETFS LazyGit configuration.' `
                -ForegroundColor Green

            Write-Host "  $($Paths.DestinationPath)"
        }
    }

    # ------------------------------------------------------------------------
    # Install the HETFS LazyGit profile function.
    # ------------------------------------------------------------------------

    Update-LazyGitProfile `
        -Operation Install `
        -ProfilePath $Paths.ProfilePath
}

# ============================================================================
# Test
# ============================================================================

function Test-LazyGitConfiguration {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Paths
    )

    # ------------------------------------------------------------------------
    # Verify the HETFS LazyGit configuration file.
    # ------------------------------------------------------------------------

    Assert-SafeSourceFile -SourcePath $Paths.SourcePath

    $source = Read-ConfigurationBytes -LiteralPath $Paths.SourcePath

    Assert-SafeConfigurationDirectory `
        -ConfigurationDirectory $Paths.ConfigurationDirectory

    Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

    if (-not (Test-Path -LiteralPath $Paths.DestinationPath -PathType Leaf)) {
        throw 'HETFS LazyGit configuration is not installed.'
    }

    $destination = Read-ConfigurationBytes `
        -LiteralPath $Paths.DestinationPath

    if (
        -not (
            Test-ByteEquality `
                -First $source.Bytes `
                -Second $destination.Bytes
        )
    ) {
        throw 'The deployed LazyGit configuration differs from its source.'
    }

    Write-Host 'HETFS LazyGit configuration is valid and up to date.' `
        -ForegroundColor Green

    Write-Host "  $($Paths.DestinationPath)"

    # ------------------------------------------------------------------------
    # Verify the HETFS LazyGit profile function.
    # ------------------------------------------------------------------------

    Update-LazyGitProfile `
        -Operation Test `
        -ProfilePath $Paths.ProfilePath
}

# ============================================================================
# Remove
# ============================================================================

function Remove-LazyGitConfiguration {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Paths
    )

    # ------------------------------------------------------------------------
    # Remove the HETFS LazyGit configuration file, if present.
    # ------------------------------------------------------------------------

    Assert-SafeConfigurationDirectory `
        -ConfigurationDirectory $Paths.ConfigurationDirectory

    Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

    if (Test-Path -LiteralPath $Paths.DestinationPath -PathType Leaf) {
        if (-not (Test-ManagedConfiguration -DestinationPath $Paths.DestinationPath)) {
            throw (
                "Refusing to remove a file that is not HETFS-managed: " +
                $Paths.DestinationPath
            )
        }

        if (
            $PSCmdlet.ShouldProcess(
                $Paths.DestinationPath,
                'Remove HETFS LazyGit configuration'
            )
        ) {
            Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

            if (-not (Test-ManagedConfiguration -DestinationPath $Paths.DestinationPath)) {
                throw 'The destination ownership check failed before removal.'
            }

            Remove-Item -LiteralPath $Paths.DestinationPath -Force

            Write-Host 'Removed HETFS LazyGit configuration.' `
                -ForegroundColor Green

            Write-Host "  $($Paths.DestinationPath)"
        }
    }
    else {
        Write-Host 'HETFS LazyGit configuration is not installed.' `
            -ForegroundColor Yellow
    }

    # ------------------------------------------------------------------------
    # Remove the HETFS LazyGit profile function, if present.
    # ------------------------------------------------------------------------

    Update-LazyGitProfile `
        -Operation Remove `
        -ProfilePath $Paths.ProfilePath
}

# ============================================================================
# Entry Point
# ============================================================================

try {
    $paths = Get-ConfigurationPaths

    switch ($Action) {
        'Install' {
            Install-LazyGitConfiguration -Paths $paths
        }

        'Test' {
            Test-LazyGitConfiguration -Paths $paths
        }

        'Remove' {
            Remove-LazyGitConfiguration -Paths $paths
        }
    }
}
catch {
    Write-Error (
        "LazyGit configuration operation '$Action' failed: " +
        $_.Exception.Message
    )

    exit 1
}
