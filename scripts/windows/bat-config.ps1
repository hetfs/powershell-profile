#Requires -Version 7.0

<#
.SYNOPSIS
    Installs and configures bat with the Catppuccin Mocha theme.

.DESCRIPTION
    Provides PowerShell 7+ bat configuration for Windows, Linux,
    and macOS.

    Responsibilities:
      - Discover bat and batcat executables.
      - Install bat through WinGet on Windows when necessary.
      - Maintain the Catppuccin Mocha theme.
      - Maintain an installer-owned bat configuration file.
      - Configure BAT_THEME in the current user's all-hosts profile.
      - Use Delta as the optional bat pager, with less as fallback.
      - Verify installation and configuration.

    Configuration ownership:
      - bat/config is installer-owned.
      - Catppuccin theme file is installer-owned.
      - The marked PowerShell profile section is installer-managed.
      - All content outside the managed profile section is user-owned.

    Safety and idempotency:
      - Does not create automatic backups.
      - Replaces installer-owned files when their desired content changes.
      - Updates only the managed profile section.
      - Preserves unrelated profile content.
      - Validates profile markers before modifying the profile.
      - Avoids unnecessary writes and cache rebuilds.
      - Uses temporary files and atomic replacement where supported.
      - Supports -WhatIf and -Confirm.

.PARAMETER SkipToolInstallation
    Skip automatic installation of bat through WinGet.

.NOTES
    Requires PowerShell 7.0 or later.

    Supported platforms:
      - Windows
      - Linux
      - macOS

    Configuration:
      ~/.config/bat/config
      ~/.config/bat/themes/Catppuccin Mocha.tmTheme

    Environment:
      BAT_THEME

    Profile:
      $PROFILE.CurrentUserAllHosts

    Optional pager:
      Delta, with less as fallback.
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [switch]$SkipToolInstallation
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# 1. CONFIGURATION
# ============================================================

$script:Config = @{
    PackageId     = 'sharkdp.bat'
    RepositoryUrl = 'https://github.com/sharkdp/bat'
    ReleaseUrl    = 'https://github.com/sharkdp/bat/releases'

    ThemeUrl = (
        'https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Mocha.tmTheme'
    )

    Directory = Join-Path (
        Join-Path $HOME '.config'
    ) 'bat'

    ThemeDirectory = Join-Path (
        Join-Path (
            Join-Path $HOME '.config'
        ) 'bat'
    ) 'themes'

    ConfigFile = Join-Path (
        Join-Path (
            Join-Path $HOME '.config'
        ) 'bat'
    ) 'config'

    ThemeName = 'Catppuccin Mocha'
    Profile   = $PROFILE.CurrentUserAllHosts

    BeginMarker = '# ===== BEGIN BAT_THEME CONFIGURATION ====='
    EndMarker   = '# ===== END BAT_THEME CONFIGURATION ====='
}

$script:Config.ThemeFile = Join-Path `
    $script:Config.ThemeDirectory `
    "$($script:Config.ThemeName).tmTheme"

$script:Utf8NoBom = [System.Text.UTF8Encoding]::new($false)

# ============================================================
# 2. LOGGING
# ============================================================

$script:Colors = @{
    Info    = 'Cyan'
    Success = 'Green'
    Warning = 'Yellow'
    Error   = 'Red'
}

function Write-Status {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('Info', 'Success', 'Warning', 'Error')]
        [string]$Type = 'Info'
    )

    $icons = @{
        Info    = '•'
        Success = '✓'
        Warning = '⚠'
        Error   = '✗'
    }

    Write-Host (
        '{0} {1}' -f $icons[$Type], $Message
    ) -ForegroundColor $script:Colors[$Type]
}

function Write-Section {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Title
    )

    Write-Host ''
    Write-Status "=== $Title ===" -Type Info
}

# ============================================================
# 3. EXECUTABLE DISCOVERY
# ============================================================

function Get-Application {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string[]]$Name
    )

    foreach ($candidate in $Name) {
        $application = Get-Command `
            -Name $candidate `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($application) {
            return $application
        }
    }

    return $null
}

function Test-Application {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string[]]$Name
    )

    return $null -ne (Get-Application -Name $Name)
}

function Find-BatExecutable {
    [CmdletBinding()]
    param()

    $application = Get-Application -Name @(
        'bat'
        'bat.exe'
        'batcat'
        'batcat.exe'
    )

    if ($application) {
        return $application
    }

    if ($IsWindows -and $env:LOCALAPPDATA) {
        $defaultPath = Join-Path `
            $env:LOCALAPPDATA `
            'Microsoft\WindowsApps\bat.exe'

        if (Test-Path -LiteralPath $defaultPath -PathType Leaf) {
            return [pscustomobject]@{
                Name   = 'bat'
                Source = $defaultPath
            }
        }
    }

    return $null
}

function Update-ProcessPath {
    [CmdletBinding()]
    param()

    if (-not $IsWindows) {
        return
    }

    $directories = [System.Collections.Generic.List[string]]::new()

    if ($env:LOCALAPPDATA) {
        $directories.Add(
            (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps')
        )

        $directories.Add(
            (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links')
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
            if (
                [string]::Equals(
                    $entry.TrimEnd([char[]]@('\', '/')),
                    $normalizedDirectory,
                    [StringComparison]::OrdinalIgnoreCase
                )
            ) {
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
# 4. SAFE FILE OPERATIONS
# ============================================================

function Write-AtomicTextFile {
    [CmdletBinding()]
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
        throw "The target exists but is not a file: $Path"
    }

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $existing = [IO.File]::ReadAllText($Path)

        if ($existing -ceq $Content) {
            return $false
        }
    }

    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        New-Item `
            -ItemType Directory `
            -Path $directory `
            -Force |
            Out-Null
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

function Install-AtomicDownload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [uri]$Uri,

        [Parameter(Mandatory)]
        [string]$Destination
    )

    $directory = Split-Path -Parent $Destination

    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        New-Item `
            -ItemType Directory `
            -Path $directory `
            -Force |
            Out-Null
    }

    $temporaryPath = Join-Path $directory (
        ".$([IO.Path]::GetFileName($Destination)).$([guid]::NewGuid().ToString('N')).tmp"
    )

    try {
        Invoke-WebRequest `
            -Uri $Uri `
            -OutFile $temporaryPath `
            -ErrorAction Stop

        if (
            -not (Test-Path -LiteralPath $temporaryPath -PathType Leaf) -or
            (Get-Item -LiteralPath $temporaryPath).Length -eq 0
        ) {
            throw 'The downloaded file is missing or empty.'
        }

        $themeContent = [IO.File]::ReadAllText($temporaryPath)

        try {
            [xml]$null = $themeContent
        }
        catch {
            throw 'The downloaded theme is not valid XML.'
        }

        $newHash = (
            Get-FileHash -LiteralPath $temporaryPath -Algorithm SHA256
        ).Hash

        if (Test-Path -LiteralPath $Destination -PathType Leaf) {
            $existingHash = (
                Get-FileHash -LiteralPath $Destination -Algorithm SHA256
            ).Hash

            if ($existingHash -eq $newHash) {
                return $false
            }

            [IO.File]::Move($temporaryPath, $Destination, $true)
        }
        else {
            [IO.File]::Move($temporaryPath, $Destination)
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
# 5. BAT INSTALLATION
# ============================================================

function Install-Bat {
    [CmdletBinding()]
    param()

    if (-not $IsWindows) {
        throw @"
bat is not installed.

Install bat using your platform's package manager or download a release:
$($script:Config.ReleaseUrl)
"@
    }

    $winget = Get-Application -Name @('winget', 'winget.exe')

    if (-not $winget) {
        throw @"
WinGet is unavailable.

Install bat manually:
$($script:Config.ReleaseUrl)
"@
    }

    Write-Status 'Installing bat through WinGet...' -Type Info

    & $winget.Source install `
        --id $script:Config.PackageId `
        --exact `
        --source winget `
        --accept-package-agreements `
        --accept-source-agreements `
        --silent

    if ($LASTEXITCODE -ne 0) {
        throw "WinGet installation failed with exit code $LASTEXITCODE."
    }

    Update-ProcessPath

    if (-not (Find-BatExecutable)) {
        throw (
            'bat installation completed, but its executable could not be located. ' +
            'Restart PowerShell and run the setup again.'
        )
    }

    Write-Status 'bat installation completed.' -Type Success
}

# ============================================================
# 6. CATPPUCCIN MOCHA THEME
# ============================================================

function Install-CatppuccinTheme {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BatCommand
    )

    Write-Section 'Catppuccin Mocha theme'

    Write-Status 'Checking Catppuccin Mocha theme...' -Type Info

    $themeChanged = Install-AtomicDownload `
        -Uri $script:Config.ThemeUrl `
        -Destination $script:Config.ThemeFile

    if ($themeChanged) {
        Write-Status 'Catppuccin Mocha theme updated.' -Type Success

        Write-Status 'Building bat theme cache...' -Type Info

        & $BatCommand cache --build

        if ($LASTEXITCODE -ne 0) {
            throw "bat theme cache generation failed with exit code $LASTEXITCODE."
        }

        Write-Status 'bat theme cache built successfully.' -Type Success
    }
    else {
        Write-Status 'Catppuccin Mocha theme is already current.' -Type Info
    }

    return $themeChanged
}

# ============================================================
# 7. BAT CONFIGURATION
# ============================================================

function Get-BatConfiguration {
    [CmdletBinding()]
    param()

    $pager = $null

    if (Test-Application -Name @('delta', 'delta.exe')) {
        $pager = 'delta'
        Write-Status 'Delta detected. Using Delta as the bat pager.' -Type Success
    }
    elseif (Test-Application -Name @('less', 'less.exe')) {
        $pager = 'less'
        Write-Status 'Delta not found. Using less as the bat pager.' -Type Warning
    }
    else {
        Write-Status (
            'Neither Delta nor less was found. Using bat default pager behavior.'
        ) -Type Warning
    }

    $configuration = @'
# ============================================================
# bat configuration
# https://github.com/sharkdp/bat
# Theme: Catppuccin Mocha
# ============================================================

# Core behavior
--paging=auto
--color=auto
--strip-ansi=auto
--show-all

# Git integration
--diff-context=3

# Display style
--style=numbers,changes,header,grid
--wrap=auto

# Syntax mapping
--map-syntax ".ignore:Git Ignore"
--map-syntax "*.conf:INI"
--map-syntax "*.env:INI"
--map-syntax "Dockerfile*:Dockerfile"
--map-syntax "Jenkinsfile*:Groovy"
--map-syntax "Makefile:Makefile"
--map-syntax "*.mk:Makefile"
'@

    if ($pager) {
        $configuration += "`n--pager=$pager"
    }

    return $configuration.TrimEnd() + [Environment]::NewLine
}

function Configure-Bat {
    [CmdletBinding()]
    param()

    Write-Section 'bat configuration'

    $configuration = Get-BatConfiguration

    $changed = Write-AtomicTextFile `
        -Path $script:Config.ConfigFile `
        -Content $configuration

    if ($changed) {
        Write-Status 'Installer-owned bat configuration updated.' -Type Success
    }
    else {
        Write-Status 'bat configuration is already current.' -Type Info
    }
}

# ============================================================
# 8. POWERSHELL PROFILE INTEGRATION
# ============================================================

function Get-BatProfileBlock {
    [CmdletBinding()]
    param()

    return @'
# ===== BEGIN BAT_THEME CONFIGURATION =====

# Configure the Catppuccin Mocha theme for bat.
# Preserve existing PowerShell commands and aliases.

$env:BAT_THEME = 'Catppuccin Mocha'

# ===== END BAT_THEME CONFIGURATION =====
'@
}

function Get-ProfileNewLine {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    if ($Content.Contains("`r`n")) {
        return "`r`n"
    }

    return "`n"
}

function Update-BatProfile {
    [CmdletBinding()]
    param()

    Write-Section 'PowerShell profile integration'

    $profilePath = $script:Config.Profile

    if ([string]::IsNullOrWhiteSpace($profilePath)) {
        throw 'The current-user all-hosts profile path is unavailable.'
    }

    if (
        (Test-Path -LiteralPath $profilePath) -and
        -not (Test-Path -LiteralPath $profilePath -PathType Leaf)
    ) {
        throw "The profile path exists but is not a file: $profilePath"
    }

    $content = ''

    if (Test-Path -LiteralPath $profilePath -PathType Leaf) {
        $content = [IO.File]::ReadAllText($profilePath)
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

    # Reject missing, duplicated, or asymmetric markers.
    if (
        $beginCount -gt 1 -or
        $endCount -gt 1 -or
        $beginCount -ne $endCount
    ) {
        throw (
            'Invalid or duplicated bat profile markers. ' +
            'The profile was not modified. Repair the markers before continuing.'
        )
    }

    $pattern = '(?ms)^' +
        [regex]::Escape($beginMarker) +
        '\r?\n.*?^' +
        [regex]::Escape($endMarker) +
        '(?:\r?\n|$)'

    # Empty profile content is valid when the profile does not exist.
    $newline = Get-ProfileNewLine -Content $content

    $profileBlock = (Get-BatProfileBlock).Replace("`n", $newline)

    if ($beginCount -eq 1) {
        $matches = [regex]::Matches($content, $pattern)

        if ($matches.Count -ne 1) {
            throw (
                'The existing bat profile block is malformed. ' +
                'The profile was not modified.'
            )
        }

        $match = $matches[0]

        $updated = $content.Substring(0, $match.Index) +
            $profileBlock + $newline +
            $content.Substring($match.Index + $match.Length)
    }
    else {
        # Append the managed block without normalizing existing content.
        if ($content.Length -eq 0) {
            $updated = $profileBlock + $newline
        }
        elseif ($content.EndsWith("`n", [StringComparison]::Ordinal)) {
            if (
                $content.EndsWith(
                    $newline + $newline,
                    [StringComparison]::Ordinal
                )
            ) {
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
    }

    if ([string]::IsNullOrEmpty($updated)) {
        throw 'Generated PowerShell profile content is unexpectedly empty.'
    }

    $changed = Write-AtomicTextFile `
        -Path $profilePath `
        -Content $updated

    if ($changed) {
        Write-Status 'Managed bat profile section updated.' -Type Success
    }
    else {
        Write-Status 'PowerShell profile integration is already current.' -Type Info
    }
}

# ============================================================
# 9. INSTALLATION VERIFICATION
# ============================================================

function Test-BatInstallation {
    [CmdletBinding()]
    param()

    Write-Section 'Installation verification'

    $bat = Find-BatExecutable

    if (-not $bat) {
        Write-Status 'bat executable was not found.' -Type Error
        return $false
    }

    Write-Status "bat executable: $($bat.Source)" -Type Success

    $versionOutput = & $bat.Source --version 2>&1
    $versionExitCode = $LASTEXITCODE

    if ($versionExitCode -eq 0) {
        Write-Status "bat version: $versionOutput" -Type Success
    }
    else {
        Write-Status 'Unable to determine bat version.' -Type Warning
    }

    $configExists = Test-Path `
        -LiteralPath $script:Config.ConfigFile `
        -PathType Leaf

    $themeExists = Test-Path `
        -LiteralPath $script:Config.ThemeFile `
        -PathType Leaf

    $profileExists = Test-Path `
        -LiteralPath $script:Config.Profile `
        -PathType Leaf

    $profileValid = $false

    if ($profileExists) {
        $profileContent = [IO.File]::ReadAllText(
            $script:Config.Profile
        )

        $beginCount = [regex]::Matches(
            $profileContent,
            [regex]::Escape($script:Config.BeginMarker)
        ).Count

        $endCount = [regex]::Matches(
            $profileContent,
            [regex]::Escape($script:Config.EndMarker)
        ).Count

        $pattern = '(?ms)^' +
            [regex]::Escape($script:Config.BeginMarker) +
            '\r?\n.*?^' +
            [regex]::Escape($script:Config.EndMarker) +
            '(?:\r?\n|$)'

        $profileValid = (
            $beginCount -eq 1 -and
            $endCount -eq 1 -and
            [regex]::Matches($profileContent, $pattern).Count -eq 1
        )
    }

    if ($configExists) {
        Write-Status 'bat configuration file exists.' -Type Success
    }
    else {
        Write-Status 'bat configuration file is missing.' -Type Error
    }

    if ($themeExists) {
        Write-Status 'Catppuccin Mocha theme exists.' -Type Success
    }
    else {
        Write-Status 'Catppuccin Mocha theme is missing.' -Type Error
    }

    if ($profileValid) {
        Write-Status 'PowerShell profile integration is valid.' -Type Success
    }
    elseif ($profileExists) {
        Write-Status 'PowerShell profile integration is invalid.' -Type Error
    }
    else {
        Write-Status 'PowerShell profile is missing.' -Type Error
    }

    return (
        $null -ne $bat -and
        $configExists -and
        $themeExists -and
        $profileValid
    )
}

# ============================================================
# 10. MAIN
# ============================================================

try {
    Write-Host ''
    Write-Status 'Bat + Catppuccin Setup' -Type Info
    Write-Status 'PowerShell 7+ | Cross-platform | Idempotent' -Type Info

    Update-ProcessPath

    Write-Section 'Discovering existing tools'

    $bat = Find-BatExecutable

    if ($bat) {
        Write-Status "bat detected: $($bat.Source)" -Type Success
    }
    else {
        Write-Status 'bat was not found.' -Type Warning

        if ($SkipToolInstallation) {
            throw (
                'bat is unavailable and tool installation was skipped. ' +
                "Install it manually: $($script:Config.ReleaseUrl)"
            )
        }

        if ($PSCmdlet.ShouldProcess(
            $script:Config.PackageId,
            'Install bat'
        )) {
            Install-Bat
        }
        else {
            Write-Status 'bat installation was skipped.' -Type Warning
        }
    }

    Update-ProcessPath

    $bat = Find-BatExecutable

    if (-not $bat) {
        throw 'Unable to locate the bat executable.'
    }

    Write-Status "Using bat executable: $($bat.Source)" -Type Info

    # --------------------------------------------------------
    # Theme
    # --------------------------------------------------------

    if ($PSCmdlet.ShouldProcess(
        $script:Config.ThemeFile,
        'Download and update Catppuccin Mocha theme'
    )) {
        $themeChanged = Install-CatppuccinTheme `
            -BatCommand $bat.Source
    }
    else {
        $themeChanged = $false
    }

    # --------------------------------------------------------
    # Configuration
    # --------------------------------------------------------

    if ($PSCmdlet.ShouldProcess(
        $script:Config.ConfigFile,
        'Update installer-owned bat configuration'
    )) {
        Configure-Bat
    }

    # --------------------------------------------------------
    # Profile
    # --------------------------------------------------------

    if ($PSCmdlet.ShouldProcess(
        $script:Config.Profile,
        'Update installer-managed bat profile section'
    )) {
        Update-BatProfile
    }

    # --------------------------------------------------------
    # Verification
    # --------------------------------------------------------

    if ($WhatIfPreference) {
        Write-Status (
            'Preview completed. No configuration changes were requested.'
        ) -Type Warning
    }
    else {
        $verified = Test-BatInstallation

        Write-Host ''

        if ($verified) {
            Write-Status 'BAT SETUP COMPLETED.' -Type Success
        }
        else {
            Write-Status (
                'Setup completed with outstanding verification issues.'
            ) -Type Warning
        }
    }

    Write-Host ''
    Write-Status 'NEXT STEPS' -Type Info

    Write-Host '1. Reload the current-user all-hosts profile:'
    Write-Host '   . $PROFILE.CurrentUserAllHosts'

    Write-Host ''
    Write-Host '2. Test bat:'
    Write-Host '   bat --version'

    Write-Host ''
    Write-Host '3. Test the theme:'
    Write-Host '   bat --list-themes | Select-String "Catppuccin"'

    Write-Host ''
}
catch {
    Write-Status "SETUP FAILED: $($_.Exception.Message)" -Type Error
    throw
}
