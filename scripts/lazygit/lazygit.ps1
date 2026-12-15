#Requires -Version 7.0

<#
.SYNOPSIS
    Launches LazyGit with the HETFS configuration.

.DESCRIPTION
    Starts an existing LazyGit executable using the HETFS-managed
    configuration located at:

        ~/.config/lazygit/hetfs.yml

    Configuration ownership:
      - hetfs.yml: HETFS-managed.
      - config.yml: User-owned.
      - Repository-specific configuration: Repository-owned.

    Configuration loading:
      - Uses LG_BASE_CONFIG_FILE when LazyGit advertises
        --base-config-file support.
      - Falls back to LG_CONFIG_FILE on older versions.
      - Preserves existing user configuration files.
      - Preserves explicit --use-config-file arguments.
      - Loads the default config.yml when no user configuration
        override has been specified.

    Environment variables are changed only in the current process
    and restored after LazyGit exits.

    This launcher does not install, update, or modify LazyGit.

.PARAMETER Arguments
    Arguments passed to LazyGit.

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1 status

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1 --version

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1 --use-config-file=C:\custom\config.yml

.NOTES
    Repository:
        https://github.com/hetfs/powershell-profile

    Minimum PowerShell version:
        7.0
#>

[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Arguments = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================================
# Constants
# ============================================================================

$script:ConfigurationDirectoryName = 'lazygit'
$script:ConfigurationFileName = 'hetfs.yml'
$script:UserConfigurationFileName = 'config.yml'
$script:OwnershipIdentifier = '# HETFS LazyGit Configuration'

# ============================================================================
# Environment Helpers
# ============================================================================

function Get-ProcessEnvironmentVariable {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    [System.Environment]::GetEnvironmentVariable(
        $Name,
        [System.EnvironmentVariableTarget]::Process
    )
}

function Set-ProcessEnvironmentVariable {
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [AllowNull()]
        [string]$Value
    )

    [System.Environment]::SetEnvironmentVariable(
        $Name,
        $Value,
        [System.EnvironmentVariableTarget]::Process
    )
}

# ============================================================================
# Path Validation
# ============================================================================

function Assert-NotReparsePoint {
    param(
        [Parameter(Mandatory)]
        [string]$LiteralPath
    )

    $item = Get-Item -LiteralPath $LiteralPath -Force `
        -ErrorAction Stop

    if (
        $item.Attributes -band
        [System.IO.FileAttributes]::ReparsePoint
    ) {
        throw "Reparse points are not permitted: $LiteralPath"
    }
}

function Get-LazyGitConfigurationPaths {
    if ([string]::IsNullOrWhiteSpace($HOME)) {
        throw 'The user home directory could not be determined.'
    }

    $directory = Join-Path `
        -Path $HOME `
        -ChildPath ".config/$script:ConfigurationDirectoryName"

    $file = Join-Path `
        -Path $directory `
        -ChildPath $script:ConfigurationFileName

    $userFile = Join-Path `
        -Path $directory `
        -ChildPath $script:UserConfigurationFileName

    [PSCustomObject]@{
        Directory     = $directory
        File          = $file
        UserFile      = $userFile
    }
}

function Assert-LazyGitConfiguration {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Paths
    )

    if (
        -not (
            Test-Path `
                -LiteralPath $Paths.Directory `
                -PathType Container
        )
    ) {
        throw "LazyGit configuration directory not found: $($Paths.Directory)"
    }

    Assert-NotReparsePoint -LiteralPath $Paths.Directory

    if (
        -not (
            Test-Path `
                -LiteralPath $Paths.File `
                -PathType Leaf
        )
    ) {
        throw "HETFS LazyGit configuration not found: $($Paths.File)"
    }

    Assert-NotReparsePoint -LiteralPath $Paths.File

    $encoding = [System.Text.UTF8Encoding]::new($false, $true)

    try {
        $content = [System.IO.File]::ReadAllText(
            $Paths.File,
            $encoding
        )
    }
    catch {
        throw "Unable to read HETFS LazyGit configuration: $($_.Exception.Message)"
    }

    if ([string]::IsNullOrWhiteSpace($content)) {
        throw 'HETFS LazyGit configuration is empty.'
    }

    $identifier = [regex]::Escape($script:OwnershipIdentifier)

    if ($content -notmatch "(?m)^\s*$identifier\s*$") {
        throw 'The HETFS configuration ownership identifier is missing.'
    }
}

# ============================================================================
# Executable Resolution
# ============================================================================

function Resolve-LazyGitExecutable {
    $application = Get-Command `
        -Name 'lazygit' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -eq $application) {
        throw (
            'LazyGit executable was not found in PATH. ' +
            'Install LazyGit separately before using this launcher.'
        )
    }

    $executablePath = $application.Source

    if ([string]::IsNullOrWhiteSpace($executablePath)) {
        throw 'LazyGit executable resolution returned an invalid path.'
    }

    if (
        -not (
            Test-Path `
                -LiteralPath $executablePath `
                -PathType Leaf
        )
    ) {
        throw "LazyGit executable does not exist: $executablePath"
    }

    $executablePath
}

# ============================================================================
# LazyGit Capability Detection
# ============================================================================

function Test-LazyGitBaseConfigurationSupport {
    param(
        [Parameter(Mandatory)]
        [string]$Executable
    )

    $helpOutput = & $Executable --help 2>&1 | Out-String

    return $helpOutput -match '(?m)--base-config-file\b'
}

# ============================================================================
# Configuration List Composition
# ============================================================================

function Get-CombinedConfigurationList {
    param(
        [Parameter(Mandatory)]
        [string]$HetfsConfigurationPath,

        [AllowNull()]
        [string]$ExistingConfiguration
    )

    if ($HetfsConfigurationPath.Contains(',')) {
        throw 'The HETFS configuration path contains a comma.'
    }

    $files = [System.Collections.Generic.List[string]]::new()
    $files.Add($HetfsConfigurationPath)

    if (-not [string]::IsNullOrWhiteSpace($ExistingConfiguration)) {
        $existingFiles = $ExistingConfiguration.Split(
            ',',
            [System.StringSplitOptions]::None
        )

        foreach ($file in $existingFiles) {
            $file = $file.Trim()

            if ([string]::IsNullOrWhiteSpace($file)) {
                throw 'A configuration list contains an empty path.'
            }

            $comparison = if ($IsWindows) {
                [System.StringComparison]::OrdinalIgnoreCase
            }
            else {
                [System.StringComparison]::Ordinal
            }

            $isDuplicate = $false

            try {
                $normalizedExisting = [System.IO.Path]::GetFullPath($file)

                $normalizedHetfs = [System.IO.Path]::GetFullPath(
                    $HetfsConfigurationPath
                )

                $isDuplicate = [string]::Equals(
                    $normalizedExisting,
                    $normalizedHetfs,
                    $comparison
                )
            }
            catch {
                # Keep paths that cannot be normalized.
            }

            if (-not $isDuplicate) {
                $files.Add($file)
            }
        }
    }

    $files -join ','
}

# ============================================================================
# Explicit Configuration Argument Handling
# ============================================================================

function Add-HetfsConfigurationToArguments {
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$InputArguments,

        [Parameter(Mandatory)]
        [string]$HetfsConfigurationPath
    )

    $result = [System.Collections.Generic.List[string]]::new()
    $configurationArgumentFound = $false

    for ($index = 0; $index -lt $InputArguments.Count; $index++) {
        $argument = $InputArguments[$index]

        if ($argument -match '^(--use-config-file|-ucf)=(.*)$') {
            if ($configurationArgumentFound) {
                throw 'Multiple --use-config-file arguments are not supported.'
            }

            $configurationArgumentFound = $true
            $optionName = $Matches[1]
            $existingConfiguration = $Matches[2]

            if ([string]::IsNullOrWhiteSpace($existingConfiguration)) {
                throw "$optionName requires a configuration path."
            }

            $combined = Get-CombinedConfigurationList `
                -HetfsConfigurationPath $HetfsConfigurationPath `
                -ExistingConfiguration $existingConfiguration

            $result.Add("$optionName=$combined")
            continue
        }

        if ($argument -in @('--use-config-file', '-ucf')) {
            if ($configurationArgumentFound) {
                throw 'Multiple --use-config-file arguments are not supported.'
            }

            if (($index + 1) -ge $InputArguments.Count) {
                throw "$argument requires a configuration path."
            }

            $configurationArgumentFound = $true
            $optionName = $argument
            $index++

            $existingConfiguration = $InputArguments[$index]

            if ([string]::IsNullOrWhiteSpace($existingConfiguration)) {
                throw "$optionName requires a configuration path."
            }

            $combined = Get-CombinedConfigurationList `
                -HetfsConfigurationPath $HetfsConfigurationPath `
                -ExistingConfiguration $existingConfiguration

            $result.Add($optionName)
            $result.Add($combined)
            continue
        }

        $result.Add($argument)
    }

    [PSCustomObject]@{
        Arguments = [string[]]$result.ToArray()
        Found     = $configurationArgumentFound
    }
}

# ============================================================================
# Main
# ============================================================================

$originalConfigDirectory = $null
$originalBaseConfiguration = $null
$originalUserConfiguration = $null
$originalNativePreference = $null

$configDirectoryChanged = $false
$baseConfigurationChanged = $false
$userConfigurationChanged = $false
$nativePreferenceChanged = $false

$exitCode = 1

try {
    # Validate the deployed HETFS configuration.
    $paths = Get-LazyGitConfigurationPaths
    Assert-LazyGitConfiguration -Paths $paths

    # Resolve LazyGit.
    $executable = Resolve-LazyGitExecutable

    # Capture the original process environment.
    $originalConfigDirectory = Get-ProcessEnvironmentVariable `
        -Name 'CONFIG_DIR'

    $originalBaseConfiguration = Get-ProcessEnvironmentVariable `
        -Name 'LG_BASE_CONFIG_FILE'

    $originalUserConfiguration = Get-ProcessEnvironmentVariable `
        -Name 'LG_CONFIG_FILE'

    # Standardize the LazyGit configuration directory.
    Set-ProcessEnvironmentVariable `
        -Name 'CONFIG_DIR' `
        -Value $paths.Directory

    $configDirectoryChanged = $true

    # Detect support using the installed executable's help output.
    $supportsBaseConfiguration = Test-LazyGitBaseConfigurationSupport `
        -Executable $executable

    if ($supportsBaseConfiguration) {
        # Newer LazyGit: use the dedicated base configuration layer.
        $baseConfiguration = Get-CombinedConfigurationList `
            -HetfsConfigurationPath $paths.File `
            -ExistingConfiguration $originalBaseConfiguration

        Set-ProcessEnvironmentVariable `
            -Name 'LG_BASE_CONFIG_FILE' `
            -Value $baseConfiguration

        $baseConfigurationChanged = $true
    }
    else {
        # Older LazyGit: compose the global configuration list.
        $composedArguments = Add-HetfsConfigurationToArguments `
            -InputArguments $Arguments `
            -HetfsConfigurationPath $paths.File

        $Arguments = $composedArguments.Arguments

        if (-not $composedArguments.Found) {
            # Preserve an explicitly configured user configuration list.
            $existingUserConfiguration = $originalUserConfiguration

            # When LG_CONFIG_FILE is unset, preserve the default user
            # configuration file if it exists in CONFIG_DIR.
            if ([string]::IsNullOrWhiteSpace($existingUserConfiguration)) {
                if (
                    Test-Path `
                        -LiteralPath $paths.UserFile `
                        -PathType Leaf
                ) {
                    $existingUserConfiguration = $paths.UserFile
                }
                else {
                    $existingUserConfiguration = $null
                }
            }

            # Older LazyGit versions do not provide a dedicated base layer.
            # Load HETFS first, followed by the user's selected configuration.
            $userConfiguration = Get-CombinedConfigurationList `
                -HetfsConfigurationPath $paths.File `
                -ExistingConfiguration $existingUserConfiguration

            Set-ProcessEnvironmentVariable `
                -Name 'LG_CONFIG_FILE' `
                -Value $userConfiguration

            $userConfigurationChanged = $true
        }
    }

    # Avoid turning a native nonzero exit code into a PowerShell error.
    $nativePreference = Get-Variable `
        -Name 'PSNativeCommandUseErrorActionPreference' `
        -ErrorAction SilentlyContinue

    if ($null -ne $nativePreference) {
        $originalNativePreference = $nativePreference.Value
        $PSNativeCommandUseErrorActionPreference = $false
        $nativePreferenceChanged = $true
    }

    # Execute LazyGit and preserve its exit code.
    & $executable @Arguments

    $exitCode = $LASTEXITCODE
}
catch {
    [Console]::Error.WriteLine(
        "HETFS LazyGit launcher failed: $($_.Exception.Message)"
    )

    $exitCode = 1
}
finally {
    # Restore process environment in reverse order.
    if ($userConfigurationChanged) {
        try {
            Set-ProcessEnvironmentVariable `
                -Name 'LG_CONFIG_FILE' `
                -Value $originalUserConfiguration
        }
        catch {
            [Console]::Error.WriteLine(
                "Warning: Could not restore LG_CONFIG_FILE: $($_.Exception.Message)"
            )
            $exitCode = 1
        }
    }

    if ($baseConfigurationChanged) {
        try {
            Set-ProcessEnvironmentVariable `
                -Name 'LG_BASE_CONFIG_FILE' `
                -Value $originalBaseConfiguration
        }
        catch {
            [Console]::Error.WriteLine(
                "Warning: Could not restore LG_BASE_CONFIG_FILE: $($_.Exception.Message)"
            )
            $exitCode = 1
        }
    }

    if ($configDirectoryChanged) {
        try {
            Set-ProcessEnvironmentVariable `
                -Name 'CONFIG_DIR' `
                -Value $originalConfigDirectory
        }
        catch {
            [Console]::Error.WriteLine(
                "Warning: Could not restore CONFIG_DIR: $($_.Exception.Message)"
            )
            $exitCode = 1
        }
    }

    if ($nativePreferenceChanged) {
        $PSNativeCommandUseErrorActionPreference = $originalNativePreference
    }
}

exit $exitCode
