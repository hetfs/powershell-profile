#Requires -Version 7.0

<#
.SYNOPSIS
    Installs, validates, or removes the HETFS LazyGit configuration.

.DESCRIPTION
    Deploys the repository-owned LazyGit configuration source:

        .config/lazygit/hetfs.yml

    To the user's configuration directory:

        ~/.config/lazygit/hetfs.yml

    Ownership:
      - hetfs.yml: HETFS-managed.
      - config.yml: User-owned.
      - Repository-specific LazyGit configuration: Repository-owned.

    The script never modifies user-owned or repository-owned configuration.

    Existing destination files are replaced only when they contain the
    expected HETFS ownership identifier.

    Writes are staged in the destination directory and committed through
    a same-filesystem move. Existing content is retained in memory for
    rollback if post-write verification fails.

.PARAMETER Action
    Install: Deploy or update the HETFS configuration.
    Test:    Verify the deployed configuration.
    Remove:  Remove the HETFS-managed configuration.

.EXAMPLE
    pwsh -NoProfile -File ./scripts/lazygit/lazygit-config.ps1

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

    Configuration source:
        .config/lazygit/hetfs.yml

    Runtime destination:
        ~/.config/lazygit/hetfs.yml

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

# ============================================================================
# Path Resolution
# ============================================================================

function Get-RepositoryRoot {
    <#
    .SYNOPSIS
        Resolves the repository root from this script's location.
    #>

    $repositoryRoot = Join-Path -Path $PSScriptRoot -ChildPath '../..'

    $resolvedRoot = Resolve-Path -LiteralPath $repositoryRoot `
        -ErrorAction Stop

    return $resolvedRoot.ProviderPath
}

function Get-ConfigurationPaths {
    <#
    .SYNOPSIS
        Resolves the source and runtime configuration paths.
    #>

    if ([string]::IsNullOrWhiteSpace($HOME)) {
        throw 'The user home directory could not be determined.'
    }

    $repositoryRoot = Get-RepositoryRoot

    $sourcePath = Join-Path -Path $repositoryRoot `
        -ChildPath $script:ConfigurationSourceRelativePath

    $configurationDirectory = Join-Path -Path $HOME `
        -ChildPath ".config/$script:ConfigurationDirectoryName"

    $destinationPath = Join-Path -Path $configurationDirectory `
        -ChildPath $script:ConfigurationFileName

    return [PSCustomObject]@{
        RepositoryRoot        = $repositoryRoot
        SourcePath            = $sourcePath
        ConfigurationDirectory = $configurationDirectory
        DestinationPath       = $destinationPath
    }
}

# ============================================================================
# Path Safety
# ============================================================================

function Assert-NotReparsePoint {
    <#
    .SYNOPSIS
        Rejects symbolic links, junctions, and other reparse points.
    #>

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
    <#
    .SYNOPSIS
        Validates the configuration directory before filesystem changes.
    #>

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
    <#
    .SYNOPSIS
        Validates the repository configuration source.
    #>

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
    <#
    .SYNOPSIS
        Rejects destination directories and reparse-point files.
    #>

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

# ============================================================================
# Configuration Validation
# ============================================================================

function Read-ConfigurationBytes {
    <#
    .SYNOPSIS
        Reads configuration bytes and validates UTF-8 encoding.
    #>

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

    if (
        $content -notmatch
        "(?m)^\s*$([regex]::Escape($script:OwnershipIdentifier))\s*$"
    ) {
        throw "The HETFS ownership identifier is missing: $LiteralPath"
    }

    return [PSCustomObject]@{
        Bytes   = $bytes
        Content = $content
    }
}

function Test-ByteEquality {
    <#
    .SYNOPSIS
        Compares two byte arrays without text normalization.
    #>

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
    <#
    .SYNOPSIS
        Confirms that a destination file belongs to HETFS.
    #>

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
# File Transaction
# ============================================================================

function Write-AtomicConfiguration {
    <#
    .SYNOPSIS
        Stages, replaces, and verifies the managed configuration file.
    #>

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

    $destinationExists = Test-Path -LiteralPath $DestinationPath -PathType Leaf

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

        # Recheck the destination immediately before replacement.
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
            throw 'Post-write verification failed.'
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
# Actions
# ============================================================================

function Install-LazyGitConfiguration {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Paths
    )

    Assert-SafeSourceFile -SourcePath $Paths.SourcePath

    $source = Read-ConfigurationBytes -LiteralPath $Paths.SourcePath

    Assert-SafeConfigurationDirectory `
        -ConfigurationDirectory $Paths.ConfigurationDirectory

    Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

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
            Write-Host 'LazyGit configuration is already up to date.' `
                -ForegroundColor Green

            return
        }
    }

    if (
        -not $PSCmdlet.ShouldProcess(
            $Paths.DestinationPath,
            'Install or update HETFS LazyGit configuration'
        )
    ) {
        return
    }

    # Create only the required configuration directories.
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

    Write-Host "Installed HETFS LazyGit configuration:" `
        -ForegroundColor Green

    Write-Host "  $($Paths.DestinationPath)"
}

function Test-LazyGitConfiguration {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Paths
    )

    Assert-SafeSourceFile -SourcePath $Paths.SourcePath

    $source = Read-ConfigurationBytes -LiteralPath $Paths.SourcePath

    Assert-SafeConfigurationDirectory `
        -ConfigurationDirectory $Paths.ConfigurationDirectory

    Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

    if (-not (Test-Path -LiteralPath $Paths.DestinationPath -PathType Leaf)) {
        Write-Error "HETFS LazyGit configuration is not installed."
        exit 1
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
        Write-Error 'The deployed LazyGit configuration differs from its source.'
        exit 1
    }

    Write-Host 'HETFS LazyGit configuration is valid and up to date.' `
        -ForegroundColor Green

    Write-Host "  $($Paths.DestinationPath)"
}

function Remove-LazyGitConfiguration {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Paths
    )

    Assert-SafeConfigurationDirectory `
        -ConfigurationDirectory $Paths.ConfigurationDirectory

    Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

    if (-not (Test-Path -LiteralPath $Paths.DestinationPath -PathType Leaf)) {
        Write-Host 'HETFS LazyGit configuration is not installed.' `
            -ForegroundColor Yellow

        return
    }

    if (-not (Test-ManagedConfiguration -DestinationPath $Paths.DestinationPath)) {
        throw (
            "Refusing to remove a file that is not HETFS-managed: " +
            $Paths.DestinationPath
        )
    }

    if (
        -not $PSCmdlet.ShouldProcess(
            $Paths.DestinationPath,
            'Remove HETFS LazyGit configuration'
        )
    ) {
        return
    }

    # Revalidate ownership immediately before deletion.
    Assert-SafeDestinationFile -DestinationPath $Paths.DestinationPath

    if (-not (Test-ManagedConfiguration -DestinationPath $Paths.DestinationPath)) {
        throw 'The destination ownership check failed before removal.'
    }

    Remove-Item -LiteralPath $Paths.DestinationPath -Force

    Write-Host 'Removed HETFS LazyGit configuration.' `
        -ForegroundColor Green

    Write-Host "  $($Paths.DestinationPath)"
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
