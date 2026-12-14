#Requires -Version 7.0

<#
.SYNOPSIS
    Installs and configures eza with the Catppuccin Mocha theme.

.DESCRIPTION
    Installs eza through WinGet when missing, optionally upgrades an
    existing installation, installs the Catppuccin Mocha theme, and
    manages a configuration section in:

        Documents\PowerShell\profile.ps1

    Preserves profile content outside the managed section and protects
    existing user-owned theme files unless -Force is supplied.

.PARAMETER Upgrad
    Explicitly requests a WinGet upgrade when eza is already installed.

.PARAMETER Force
    Allows replacement of an existing theme.yml that differs from the
    repository-managed theme.

.EXAMPLE
    .\eza-config.ps1

.EXAMPLE
    .\eza-config.ps1 -Upgrade

.EXAMPLE
    .\eza-config.ps1 -Force

.EXAMPLE
    .\eza-config.ps1 -WhatIf

.NOTES
    PowerShell 7.0+
    Windows only
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [switch] $Upgrade,
    [switch] $Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# 1. PLATFORM VALIDATION
# ============================================================

if (-not $IsWindows) {
    throw 'This installer currently supports Windows only.'
}

# ============================================================
# 2. CONFIGURATION
# ============================================================

$script:EzaPackageId = 'eza-community.eza'
$script:EzaReleaseUrl = 'https://github.com/eza-community/eza/releases'

$script:EzaConfigDir = Join-Path $HOME '.config\eza'
$script:EzaThemeFile = Join-Path $script:EzaConfigDir 'theme.yml'

$script:ProfileDirectory = Join-Path $HOME 'Documents\PowerShell'
$script:ProfilePath = Join-Path $script:ProfileDirectory 'profile.ps1'

$script:ProfileStartMarker = '# ===== BEGIN EZA CONFIGURATION ====='
$script:ProfileEndMarker = '# ===== END EZA CONFIGURATION ====='

# ============================================================
# 3. STATUS OUTPUT
# ============================================================

function Write-EzaStatus {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Message,

        [ValidateSet('White', 'Cyan', 'Green', 'Yellow', 'Red', 'Magenta')]
        [string] $Color = 'White'
    )

    Write-Host $Message -ForegroundColor $Color
}

# ============================================================
# 4. COMMAND DISCOVERY
# ============================================================

function Get-EzaApplication {
    [CmdletBinding()]
    param()

    Get-Command -Name 'eza.exe' -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Get-WinGetApplication {
    [CmdletBinding()]
    param()

    Get-Command -Name 'winget.exe' -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

# ============================================================
# 5. PROFILE PREFLIGHT
# ============================================================

function Test-EzaProfileState {
    [CmdletBinding()]
    param()

    if (Test-Path -LiteralPath $script:ProfileDirectory -PathType Leaf) {
        throw "Profile directory path is a file: '$script:ProfileDirectory'."
    }

    if (Test-Path -LiteralPath $script:ProfilePath -PathType Container) {
        throw "Profile path is a directory: '$script:ProfilePath'."
    }

    if (-not (Test-Path -LiteralPath $script:ProfilePath -PathType Leaf)) {
        return
    }

    $content = [System.IO.File]::ReadAllText($script:ProfilePath)

    $beginCount = [regex]::Matches(
        $content,
        [regex]::Escape($script:ProfileStartMarker)
    ).Count

    $endCount = [regex]::Matches(
        $content,
        [regex]::Escape($script:ProfileEndMarker)
    ).Count

    if ($beginCount -ne $endCount -or $beginCount -gt 1) {
        throw 'Invalid eza profile markers. No installation changes were made.'
    }

    if ($beginCount -eq 1) {
        $startIndex = $content.IndexOf(
            $script:ProfileStartMarker,
            [StringComparison]::Ordinal
        )

        $endIndex = $content.IndexOf(
            $script:ProfileEndMarker,
            [StringComparison]::Ordinal
        )

        if ($endIndex -lt $startIndex) {
            throw 'The eza profile markers are incorrectly ordered.'
        }
    }
}

# ============================================================
# 6. INSTALL / UPGRADE EZA
# ============================================================

function Install-Eza {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-EzaStatus 'Checking eza installation...' Cyan

    $eza = Get-EzaApplication

    if (-not $eza) {
        $winget = Get-WinGetApplication

        if (-not $winget) {
            throw @"
WinGet was not found.

Install eza manually:
$script:EzaReleaseUrl
"@
        }

        if ($PSCmdlet.ShouldProcess(
            $script:EzaPackageId,
            'Install eza through WinGet'
        )) {
            Write-EzaStatus 'Installing eza through WinGet...' Cyan

            & $winget.Source install `
                --id $script:EzaPackageId `
                --exact `
                --source winget `
                --silent `
                --accept-package-agreements `
                --accept-source-agreements

            if ($LASTEXITCODE -ne 0) {
                throw "eza installation failed with exit code $LASTEXITCODE."
            }

            Write-EzaStatus 'eza installation completed.' Green
        }
        else {
            Write-EzaStatus 'eza installation was not performed.' Yellow
        }

        return
    }

    Write-EzaStatus "eza is installed: $($eza.Source)" Green

    if (-not $Upgrade) {
        Write-EzaStatus 'Skipping upgrade. Use -Upgrade to request one.' Cyan
        return
    }

    $winget = Get-WinGetApplication

    if (-not $winget) {
        throw 'WinGet is required to upgrade eza.'
    }

    if ($PSCmdlet.ShouldProcess(
        $script:EzaPackageId,
        'Upgrade eza through WinGet'
    )) {
        Write-EzaStatus 'Requesting eza upgrade...' Cyan

        & $winget.Source upgrade `
            --id $script:EzaPackageId `
            --exact `
            --source winget `
            --silent `
            --accept-package-agreements `
            --accept-source-agreements

        if ($LASTEXITCODE -ne 0) {
            throw "eza upgrade failed. WinGet exit code: $LASTEXITCODE."
        }

        Write-EzaStatus 'eza upgrade operation completed.' Green
    }
}

# ============================================================
# 7. LOCATE EZA
# ============================================================

function Find-EzaExecutable {
    [CmdletBinding()]
    param()

    $eza = Get-EzaApplication

    if ($eza) {
        return $eza.Source
    }

    throw @"
eza.exe could not be located in the current PATH.

If eza was just installed, restart PowerShell to refresh PATH.

Otherwise install eza manually:
$script:EzaReleaseUrl
"@
}

# ============================================================
# 8. CONFIGURATION DIRECTORY
# ============================================================

function Initialize-EzaConfigDirectory {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (Test-Path -LiteralPath $script:EzaConfigDir -PathType Container) {
        Write-EzaStatus "Configuration directory exists: $script:EzaConfigDir" Cyan
        return $true
    }

    if (Test-Path -LiteralPath $script:EzaConfigDir) {
        throw "The eza configuration path exists but is not a directory: '$script:EzaConfigDir'."
    }

    if (-not $PSCmdlet.ShouldProcess(
        $script:EzaConfigDir,
        'Create eza configuration directory'
    )) {
        return $false
    }

    New-Item -ItemType Directory -Path $script:EzaConfigDir `
        -Force -ErrorAction Stop | Out-Null

    Write-EzaStatus "Created configuration directory: $script:EzaConfigDir" Green

    return $true
}

# ============================================================
# 9. CATPPUCCIN MOCHA THEME
# ============================================================

function Get-EzaThemeContent {
    [CmdletBinding()]
    param()

    @'
colourful: true

filekinds:
  normal: {foreground: "#cdd6f4"}
  directory: {foreground: "#89b4fa"}
  symlink: {foreground: "#89b4fa"}
  pipe: {foreground: "#bac2de"}
  block_device: {foreground: "#eba0ac"}
  char_device: {foreground: "#eba0ac"}
  socket: {foreground: "#bac2de"}
  special: {foreground: "#cba6f7"}
  executable: {foreground: "#a6e3a1"}
  mount_point: {foreground: "#94e2d5"}

perms:
  user_read: {foreground: "#f38ba8", is_bold: true}
  user_write: {foreground: "#f9e2af", is_bold: true}
  user_execute_file: {foreground: "#a6e3a1", is_bold: true}
  user_execute_other: {foreground: "#a6e3a1", is_bold: true}
  group_read: {foreground: "#f38ba8"}
  group_write: {foreground: "#f9e2af"}
  group_execute: {foreground: "#a6e3a1"}
  other_read: {foreground: "#f38ba8"}
  other_write: {foreground: "#f9e2af"}
  other_execute: {foreground: "#a6e3a1"}
  special_user_file: {foreground: "#cba6f7"}
  special_other: {foreground: "#7f849c"}
  attribute: {foreground: "#9399b2"}

size:
  major: {foreground: "#a6adc8"}
  minor: {foreground: "#89dceb"}
  number_byte: {foreground: "#bac2de"}
  number_kilo: {foreground: "#a6adc8"}
  number_mega: {foreground: "#89b4fa"}
  number_giga: {foreground: "#cba6f7"}
  number_huge: {foreground: "#cba6f7"}
  unit_byte: {foreground: "#a6adc8"}
  unit_kilo: {foreground: "#89dceb"}
  unit_mega: {foreground: "#cba6f7"}
  unit_giga: {foreground: "#cba6f7"}
  unit_huge: {foreground: "#94e2d5"}

users:
  user_you: {foreground: "#cdd6f4"}
  user_root: {foreground: "#f38ba8"}
  user_other: {foreground: "#eba0ac"}
  group_yours: {foreground: "#a6adc8"}
  group_other: {foreground: "#9399b2"}
  group_root: {foreground: "#f38ba8"}

links:
  normal: {foreground: "#89b4fa"}
  multi_link_file: {foreground: "#89b4fa"}

git:
  new: {foreground: "#a6e3a1"}
  modified: {foreground: "#f9e2af"}
  deleted: {foreground: "#eba0ac"}
  renamed: {foreground: "#94e2d5"}
  typechange: {foreground: "#f5c2e7"}
  ignored: {foreground: "#7f849c"}
  conflicted: {foreground: "#fab387"}

git_repo:
  branch_main: {foreground: "#a6adc8"}
  branch_other: {foreground: "#cba6f7"}
  git_clean: {foreground: "#a6e3a1"}
  git_dirty: {foreground: "#eba0ac"}

security_context:
  colon: {foreground: "#6c7086"}
  user: {foreground: "#7f849c"}
  role: {foreground: "#cba6f7"}
  typ: {foreground: "#585b70"}
  range: {foreground: "#cba6f7"}

file_type:
  image: {foreground: "#f9e2af"}
  video: {foreground: "#f38ba8"}
  music: {foreground: "#a6e3a1"}
  lossless: {foreground: "#94e2d5"}
  crypto: {foreground: "#7f849c"}
  document: {foreground: "#cdd6f4"}
  compressed: {foreground: "#f5c2e7"}
  temp: {foreground: "#eba0ac"}
  compiled: {foreground: "#74c7ec"}
  source: {foreground: "#89b4fa"}

punctuation: {foreground: "#6c7086"}
date: {foreground: "#f9e2af"}
inode: {foreground: "#a6adc8"}
blocks: {foreground: "#6c7086"}
header: {foreground: "#cdd6f4"}
octal: {foreground: "#94e2d5"}
flags: {foreground: "#cba6f7"}

symlink_path: {foreground: "#89dceb"}
control_char: {foreground: "#74c7ec"}
broken_symlink: {foreground: "#f38ba8"}
broken_path_overlay: {foreground: "#585b70"}
'@
}

function Install-EzaTheme {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    $themeContent = Get-EzaThemeContent

    if (Test-Path -LiteralPath $script:EzaThemeFile -PathType Leaf) {
        $existingTheme = [System.IO.File]::ReadAllText(
            $script:EzaThemeFile
        )

        if ($existingTheme.TrimEnd() -ceq $themeContent.TrimEnd()) {
            Write-EzaStatus 'Catppuccin Mocha theme is already up to date.' Green
            return
        }

        if (-not $Force) {
            Write-EzaStatus @"
An existing eza theme was found and differs from the repository theme.

It has been preserved:
$script:EzaThemeFile

Use -Force to replace it.
"@ Yellow
            return
        }
    }
    elseif (Test-Path -LiteralPath $script:EzaThemeFile) {
        throw "The theme path exists but is not a file: '$script:EzaThemeFile'."
    }

    if (-not $PSCmdlet.ShouldProcess(
        $script:EzaThemeFile,
        'Install Catppuccin Mocha eza theme'
    )) {
        return
    }

    $tempPath = Join-Path $script:EzaConfigDir (
        '.theme.' + [guid]::NewGuid().ToString('N') + '.tmp'
    )

    try {
        $encoding = [System.Text.UTF8Encoding]::new($false)

        [System.IO.File]::WriteAllText(
            $tempPath,
            $themeContent + [Environment]::NewLine,
            $encoding
        )

        if (Test-Path -LiteralPath $script:EzaThemeFile -PathType Leaf) {
            # Same-directory overwrite avoids File.Replace backup-path issues.
            [System.IO.File]::Move(
                $tempPath,
                $script:EzaThemeFile,
                $true
            )
        }
        else {
            [System.IO.File]::Move(
                $tempPath,
                $script:EzaThemeFile
            )
        }

        Write-EzaStatus "Catppuccin Mocha theme installed: $script:EzaThemeFile" Green
    }
    finally {
        if (Test-Path -LiteralPath $tempPath) {
            Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================
# 10. PROFILE CONFIGURATION
# ============================================================

function Get-EzaProfileBlock {
    [CmdletBinding()]
    param()

    @'
# ===== BEGIN EZA CONFIGURATION =====

# eza configuration
# https://github.com/eza-community/eza

$env:EZA_CONFIG_DIR = Join-Path $HOME '.config\eza'

# Resolve eza once during profile initialization.
# Do not define shortcuts when the executable is unavailable.

$script:EzaExecutable = (
    Get-Command -Name 'eza.exe' -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
).Source

if ($script:EzaExecutable) {

    # Preserve existing user-defined commands and aliases.
    # The native PowerShell ls alias is intentionally not replaced.

    if (-not (Get-Command -Name 'eza-ls' -ErrorAction SilentlyContinue)) {
        function eza-ls {
            & $script:EzaExecutable --icons @args
        }
    }

    if (-not (Get-Command -Name 'll' -ErrorAction SilentlyContinue)) {
        function ll {
            & $script:EzaExecutable -lh --git --icons @args
        }
    }

    if (-not (Get-Command -Name 'la' -ErrorAction SilentlyContinue)) {
        function la {
            & $script:EzaExecutable -lah --git --icons @args
        }
    }

    if (-not (Get-Command -Name 'lt' -ErrorAction SilentlyContinue)) {
        function lt {
            & $script:EzaExecutable --tree --level=2 --icons @args
        }
    }

    if (-not (Get-Command -Name 'treeg' -ErrorAction SilentlyContinue)) {
        function treeg {
            & $script:EzaExecutable --tree --git --icons @args
        }
    }

    if (-not (Get-Command -Name 'llt' -ErrorAction SilentlyContinue)) {
        function llt {
            & $script:EzaExecutable -lh --git --icons --sort=modified @args
        }
    }

    if (-not (Get-Command -Name 'lls' -ErrorAction SilentlyContinue)) {
        function lls {
            & $script:EzaExecutable -lh --git --icons --sort=size @args
        }
    }

    if (-not (Get-Command -Name 'lsd' -ErrorAction SilentlyContinue)) {
        function lsd {
            & $script:EzaExecutable -D --icons @args
        }
    }

    if (-not (Get-Command -Name 'eza-info' -ErrorAction SilentlyContinue)) {
        function eza-info {
            [CmdletBinding()]
            param()

            Write-Host "Executable: $script:EzaExecutable"
            Write-Host "Version:    $(& $script:EzaExecutable --version)"
            Write-Host "Config:     $env:EZA_CONFIG_DIR"
            Write-Host "Theme:      $(Join-Path $env:EZA_CONFIG_DIR 'theme.yml')"

            $themePath = Join-Path $env:EZA_CONFIG_DIR 'theme.yml'

            if (Test-Path -LiteralPath $themePath -PathType Leaf) {
                Write-Host 'Theme status: Available' -ForegroundColor Green
            }
            else {
                Write-Host 'Theme status: Missing' -ForegroundColor Yellow
            }
        }
    }

    if (-not (Get-Command -Name 'eza-test' -ErrorAction SilentlyContinue)) {
        function eza-test {
            & $script:EzaExecutable --icons --git --header @args
        }
    }
}

# ===== END EZA CONFIGURATION =====
'@
}

function Update-EzaProfile {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-EzaStatus 'Configuring PowerShell profile...' Cyan

    $configuration = Get-EzaProfileBlock
    $beginMarker = $script:ProfileStartMarker
    $endMarker = $script:ProfileEndMarker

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
        throw 'The embedded eza profile configuration has invalid markers.'
    }

    $existingContent = ''

    $profileExists = Test-Path -LiteralPath $script:ProfilePath -PathType Leaf

    if ($profileExists) {
        $existingContent = [System.IO.File]::ReadAllText(
            $script:ProfilePath
        )
    }

    $beginCount = [regex]::Matches(
        $existingContent,
        [regex]::Escape($beginMarker)
    ).Count

    $endCount = [regex]::Matches(
        $existingContent,
        [regex]::Escape($endMarker)
    ).Count

    if ($beginCount -ne $endCount -or $beginCount -gt 1) {
        throw 'Invalid eza profile markers. No profile changes were made.'
    }

    # Preserve the existing file's newline convention.
    $newline = [Environment]::NewLine

    if ($existingContent.Contains("`r`n")) {
        $newline = "`r`n"
    }
    elseif ($existingContent.Contains("`n")) {
        $newline = "`n"
    }
    elseif ($existingContent.Contains("`r")) {
        $newline = "`r"
    }

    $configuration = [regex]::Replace(
        $configuration,
        "`r`n|`n|`r",
        [System.Text.RegularExpressions.MatchEvaluator] {
            param($match)
            $newline
        }
    )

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
            throw 'The eza profile markers are incorrectly ordered.'
        }

        $endIndex += $endMarker.Length

        $prefix = $existingContent.Substring(0, $startIndex)
        $suffix = $existingContent.Substring($endIndex)

        $updatedContent = $prefix + $configuration + $suffix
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
            $newline
        }

        $updatedContent = $existingContent + $separator + $configuration
    }

    if ($updatedContent -ceq $existingContent) {
        Write-EzaStatus 'eza profile configuration is already up to date.' Green
        return
    }

    $operation = if ($beginCount -eq 1) {
        'Update managed eza profile configuration'
    }
    else {
        'Append managed eza profile configuration'
    }

    if (-not $PSCmdlet.ShouldProcess($script:ProfilePath, $operation)) {
        return
    }

    if (-not (Test-Path -LiteralPath $script:ProfileDirectory -PathType Container)) {
        if (-not $PSCmdlet.ShouldProcess(
            $script:ProfileDirectory,
            'Create PowerShell profile directory'
        )) {
            return
        }

        New-Item -ItemType Directory -Path $script:ProfileDirectory `
            -Force -ErrorAction Stop | Out-Null
    }

    # Detect the original encoding and BOM.
    $encoding = [System.Text.UTF8Encoding]::new($false)

    if ($profileExists) {
        $bytes = [System.IO.File]::ReadAllBytes($script:ProfilePath)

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

    $tempPath = Join-Path $script:ProfileDirectory (
        '.profile.ps1.' + [guid]::NewGuid().ToString('N') + '.tmp'
    )

    try {
        [System.IO.File]::WriteAllText(
            $tempPath,
            $updatedContent,
            $encoding
        )

        # Detect concurrent modifications before committing.
        if (Test-Path -LiteralPath $script:ProfilePath -PathType Leaf) {
            $currentContent = [System.IO.File]::ReadAllText(
                $script:ProfilePath
            )

            if ($currentContent -cne $existingContent) {
                throw 'The PowerShell profile changed during installation. No update was committed.'
            }

            # Replace atomically on the same volume without a backup path.
            [System.IO.File]::Move(
                $tempPath,
                $script:ProfilePath,
                $true
            )
        }
        else {
            [System.IO.File]::Move(
                $tempPath,
                $script:ProfilePath
            )
        }

        Write-EzaStatus 'PowerShell profile updated successfully.' Green
    }
    finally {
        if (Test-Path -LiteralPath $tempPath) {
            Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================
# 11. VERIFICATION
# ============================================================

function Test-EzaInstallation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Executable
    )

    Write-EzaStatus 'Verifying eza executable...' Cyan

    & $Executable --version

    if ($LASTEXITCODE -ne 0) {
        throw "eza verification failed with exit code $LASTEXITCODE."
    }

    Write-EzaStatus 'eza executable is operational.' Green

    if (Test-Path -LiteralPath $script:EzaThemeFile -PathType Leaf) {
        Write-EzaStatus 'eza theme file is available.' Green
    }
    else {
        Write-EzaStatus 'eza theme file was not installed.' Yellow
    }

    if (Test-Path -LiteralPath $script:ProfilePath -PathType Leaf) {
        Write-EzaStatus 'PowerShell profile file is available.' Green
    }
}

# ============================================================
# 12. EXECUTION
# ============================================================

Write-Host ''
Write-Host '==================================================' -ForegroundColor Cyan
Write-Host ' PowerShell eza Setup' -ForegroundColor Cyan
Write-Host '==================================================' -ForegroundColor Cyan
Write-Host ''

try {
    # Validate profile ownership markers before making changes.
    Test-EzaProfileState

    # Install eza or perform an explicitly requested upgrade.
    Install-Eza

    $ezaExecutable = Get-EzaApplication

    # A dry run must not fail because eza would only be installed
    # after ShouldProcess approves the installation.
    if (-not $ezaExecutable -and $WhatIfPreference) {
        Write-EzaStatus 'Dry run complete. eza-dependent verification was skipped.' Yellow
        return
    }

    if (-not $ezaExecutable) {
        $ezaExecutable = Find-EzaExecutable
    }
    else {
        $ezaExecutable = $ezaExecutable.Source
    }

    Write-EzaStatus "Using eza: $ezaExecutable" Cyan

    $configDirectoryReady = Initialize-EzaConfigDirectory

    if ($configDirectoryReady) {
        Install-EzaTheme
    }
    else {
        Write-EzaStatus 'Theme installation skipped because the directory was not created.' Yellow
    }

    Update-EzaProfile

    if (-not $WhatIfPreference) {
        Test-EzaInstallation -Executable $ezaExecutable
    }

    Write-Host ''
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-EzaStatus 'EZA SETUP COMPLETE' Green
    Write-Host '==================================================' -ForegroundColor Cyan

    Write-Host ''
    Write-EzaStatus 'Available eza commands:' Magenta

    Write-Host '  eza-ls, ll, la, lt, treeg'
    Write-Host '  llt, lls, lsd, eza-info, eza-test'

    Write-Host ''
    Write-Host "Profile: $script:ProfilePath"
    Write-Host "Theme:   $script:EzaThemeFile"

    Write-Host ''
    Write-EzaStatus 'Restart PowerShell or run: . "$HOME\Documents\PowerShell\profile.ps1"' Cyan
}
catch {
    Write-Host ''
    Write-EzaStatus $_.Exception.Message Red
    throw
}
