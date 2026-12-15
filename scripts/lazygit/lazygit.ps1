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
      - Other user configuration files: User-owned.
      - Repository-specific configuration: Repository-owned.

    Configuration loading:
      - Uses LG_BASE_CONFIG_FILE when LazyGit supports
        --base-config-file.
      - Combines explicit --base-config-file arguments with the
        HETFS configuration and existing base configuration.
      - Falls back to LG_CONFIG_FILE on older versions.
      - Preserves existing user configuration files.
      - Preserves explicit --use-config-file arguments.
      - Loads the default config.yml when no user configuration
        override has been specified.

    Configuration paths are validated before LazyGit starts.
    Missing, invalid, or unreadable configuration files are rejected.

    Environment variables are changed only in the current process
    and restored after LazyGit exits.

    This launcher does not install, update, or modify LazyGit.

.PARAMETER Arguments
    Arguments passed to LazyGit.

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1 --version

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1 --use-config-file=C:\custom\config.yml

.EXAMPLE
    ./scripts/lazygit/lazygit.ps1 --base-config-file=C:\custom\base.yml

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

$script:ConfigurationRootName = '.config'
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

    $configurationRoot = Join-Path `
        -Path $HOME `
        -ChildPath $script:ConfigurationRootName

    $directory = Join-Path `
        -Path $configurationRoot `
        -ChildPath $script:ConfigurationDirectoryName

    $file = Join-Path `
        -Path $directory `
        -ChildPath $script:ConfigurationFileName

    $userFile = Join-Path `
        -Path $directory `
        -ChildPath $script:UserConfigurationFileName

    [PSCustomObject]@{
        ConfigurationRoot = $configurationRoot
        Directory         = $directory
        File              = $file
        UserFile           = $userFile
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
                -LiteralPath $Paths.ConfigurationRoot `
                -PathType Container
        )
    ) {
        throw "Configuration root not found: $($Paths.ConfigurationRoot)"
    }

    Assert-NotReparsePoint `
        -LiteralPath $Paths.ConfigurationRoot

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

function Assert-LazyGitConfigurationList {
    param(
        [AllowNull()]
        [string]$ConfigurationList,

        [Parameter(Mandatory)]
        [string]$Source
    )

    if ([string]::IsNullOrWhiteSpace($ConfigurationList)) {
        return
    }

    $files = $ConfigurationList.Split(
        ',',
        [System.StringSplitOptions]::None
    )

    foreach ($file in $files) {
        $file = $file.Trim()

        if ([string]::IsNullOrWhiteSpace($file)) {
            throw "$Source contains an empty configuration path."
        }

        if (
            -not (
                Test-Path `
                    -LiteralPath $file `
                    -PathType Leaf
            )
        ) {
            throw (
                "$Source references a configuration file that does not exist: " +
                $file
            )
        }

        $stream = $null

        try {
            $stream = [System.IO.File]::Open(
                $file,
                [System.IO.FileMode]::Open,
                [System.IO.FileAccess]::Read,
                [System.IO.FileShare]::ReadWrite
            )
        }
        catch {
            throw (
                "$Source references an unreadable configuration file: " +
                "$file. $($_.Exception.Message)"
            )
        }
        finally {
            if ($null -ne $stream) {
                $stream.Dispose()
            }
        }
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
        [string]$HetfsConfigurationPath,

        [AllowNull()]
        [string]$ExistingBaseConfiguration,

        [switch]$SupportsBaseConfiguration,

        [switch]$IncludeHetfs
    )

    $result = [System.Collections.Generic.List[string]]::new()

    $userConfigurationArgumentFound = $false
    $baseConfigurationArgumentFound = $false
    $baseConfiguration = $null

    for ($index = 0; $index -lt $InputArguments.Count; $index++) {
        $argument = $InputArguments[$index]

        # Preserve all arguments after the conventional option terminator.
        if ($argument -eq '--') {
            for (
                $remainingIndex = $index;
                $remainingIndex -lt $InputArguments.Count;
                $remainingIndex++
            ) {
                $result.Add($InputArguments[$remainingIndex])
            }

            break
        }

        # Handle --base-config-file=PATH.
        if ($argument -match '^(--base-config-file)=(.*)$') {
            if (-not $SupportsBaseConfiguration) {
                throw (
                    '--base-config-file is not supported by this LazyGit version.'
                )
            }

            if ($baseConfigurationArgumentFound) {
                throw 'Multiple --base-config-file arguments are not supported.'
            }

            $existingConfiguration = $Matches[2]

            if ([string]::IsNullOrWhiteSpace($existingConfiguration)) {
                throw '--base-config-file requires a configuration path.'
            }

            $baseConfigurationArgumentFound = $true

            $existingBaseFiles = @(
                $ExistingBaseConfiguration
                $existingConfiguration
            ) |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace($_)
                }

            $baseConfiguration = Get-CombinedConfigurationList `
                -HetfsConfigurationPath $HetfsConfigurationPath `
                -ExistingConfiguration ($existingBaseFiles -join ',')

            continue
        }

        # Handle --base-config-file PATH.
        if ($argument -eq '--base-config-file') {
            if (-not $SupportsBaseConfiguration) {
                throw (
                    '--base-config-file is not supported by this LazyGit version.'
                )
            }

            if ($baseConfigurationArgumentFound) {
                throw 'Multiple --base-config-file arguments are not supported.'
            }

            if (($index + 1) -ge $InputArguments.Count) {
                throw '--base-config-file requires a configuration file path.'
            }

            $existingConfiguration = $InputArguments[$index + 1]

            if (
                [string]::IsNullOrWhiteSpace($existingConfiguration) -or
                $existingConfiguration.StartsWith(
                    '-',
                    [System.StringComparison]::Ordinal
                )
            ) {
                throw '--base-config-file requires a configuration file path.'
            }

            $baseConfigurationArgumentFound = $true
            $index++

            $existingBaseFiles = @(
                $ExistingBaseConfiguration
                $existingConfiguration
            ) |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace($_)
                }

            $baseConfiguration = Get-CombinedConfigurationList `
                -HetfsConfigurationPath $HetfsConfigurationPath `
                -ExistingConfiguration ($existingBaseFiles -join ',')

            continue
        }

        # Handle --use-config-file=PATH and -ucf=PATH.
        if ($argument -match '^(--use-config-file|-ucf)=(.*)$') {
            if ($userConfigurationArgumentFound) {
                throw 'Multiple --use-config-file arguments are not supported.'
            }

            $userConfigurationArgumentFound = $true
            $optionName = $Matches[1]
            $existingConfiguration = $Matches[2]

            if ([string]::IsNullOrWhiteSpace($existingConfiguration)) {
                throw "$optionName requires a configuration path."
            }

            if ($IncludeHetfs) {
                $combined = Get-CombinedConfigurationList `
                    -HetfsConfigurationPath $HetfsConfigurationPath `
                    -ExistingConfiguration $existingConfiguration
            }
            else {
                $combined = $existingConfiguration
            }

            Assert-LazyGitConfigurationList `
                -ConfigurationList $combined `
                -Source $optionName

            $result.Add("$optionName=$combined")
            continue
        }

        # Handle --use-config-file PATH and -ucf PATH.
        if ($argument -in @('--use-config-file', '-ucf')) {
            if ($userConfigurationArgumentFound) {
                throw 'Multiple --use-config-file arguments are not supported.'
            }

            $optionName = $argument

            if (($index + 1) -ge $InputArguments.Count) {
                throw "$optionName requires a configuration file path."
            }

            $existingConfiguration = $InputArguments[$index + 1]

            if (
                [string]::IsNullOrWhiteSpace($existingConfiguration) -or
                $existingConfiguration.StartsWith(
                    '-',
                    [System.StringComparison]::Ordinal
                )
            ) {
                throw "$optionName requires a configuration file path."
            }

            $userConfigurationArgumentFound = $true
            $index++

            if ($IncludeHetfs) {
                $combined = Get-CombinedConfigurationList `
                    -HetfsConfigurationPath $HetfsConfigurationPath `
                    -ExistingConfiguration $existingConfiguration
            }
            else {
                $combined = $existingConfiguration
            }

            Assert-LazyGitConfigurationList `
                -ConfigurationList $combined `
                -Source $optionName

            $result.Add($optionName)
            $result.Add($combined)
            continue
        }

        $result.Add($argument)
    }

    # Always compose the HETFS base layer when supported.
    if ($SupportsBaseConfiguration -and -not $baseConfigurationArgumentFound) {
        $baseConfiguration = Get-CombinedConfigurationList `
            -HetfsConfigurationPath $HetfsConfigurationPath `
            -ExistingConfiguration $ExistingBaseConfiguration
    }

    if ($SupportsBaseConfiguration) {
        Assert-LazyGitConfigurationList `
            -ConfigurationList $baseConfiguration `
            -Source 'LG_BASE_CONFIG_FILE'
    }

    [PSCustomObject]@{
        Arguments      = [string[]]$result.ToArray()
        UserConfigFound = $userConfigurationArgumentFound
        BaseConfigFound = $baseConfigurationArgumentFound
        BaseConfiguration = $baseConfiguration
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
        # Modern LazyGit: compose the HETFS and additional base layers.
        $composedArguments = Add-HetfsConfigurationToArguments `
            -InputArguments $Arguments `
            -HetfsConfigurationPath $paths.File `
            -ExistingBaseConfiguration $originalBaseConfiguration `
            -SupportsBaseConfiguration

        $Arguments = $composedArguments.Arguments

        Set-ProcessEnvironmentVariable `
            -Name 'LG_BASE_CONFIG_FILE' `
            -Value $composedArguments.BaseConfiguration

        $baseConfigurationChanged = $true

        # Validate the active user configuration layer.
        if (-not $composedArguments.UserConfigFound) {
            if (-not [string]::IsNullOrWhiteSpace($originalUserConfiguration)) {
                Assert-LazyGitConfigurationList `
                    -ConfigurationList $originalUserConfiguration `
                    -Source 'LG_CONFIG_FILE'
            }
            elseif (
                Test-Path `
                    -LiteralPath $paths.UserFile `
                    -PathType Leaf
            ) {
                Assert-LazyGitConfigurationList `
                    -ConfigurationList $paths.UserFile `
                    -Source 'Default user configuration'
            }
        }
    }
    else {
        # Older LazyGit: compose HETFS into the global configuration layer.
        $composedArguments = Add-HetfsConfigurationToArguments `
            -InputArguments $Arguments `
            -HetfsConfigurationPath $paths.File `
            -IncludeHetfs

        $Arguments = $composedArguments.Arguments

        if (-not $composedArguments.UserConfigFound) {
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

            Assert-LazyGitConfigurationList `
                -ConfigurationList $userConfiguration `
                -Source 'LG_CONFIG_FILE'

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
