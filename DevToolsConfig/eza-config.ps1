#Requires -Version 7.0

# ============================================================
# PowerShell eza Setup with Catppuccin Mocha Theme
# Author: Fredaw Lomdo
# Repository: https://github.com/hetfs/powershell-profile
# Windows-first, idempotent
# ============================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'


# ------------------------------------------------------------
# 1. CONFIGURATION
# ------------------------------------------------------------

$EzaPackageId = 'eza-community.eza'

$EzaRepositoryUrl = 'https://github.com/eza-community/eza'
$EzaReleaseUrl = 'https://github.com/eza-community/eza/releases'

$EzaConfigDir = Join-Path $HOME '.config\eza'
$ThemeFile = Join-Path $EzaConfigDir 'theme.yml'

$ProfileStartMarker = '# ===== BEGIN EZA CONFIGURATION ====='
$ProfileEndMarker = '# ===== END EZA CONFIGURATION ====='


# ------------------------------------------------------------
# 2. HELPERS
# ------------------------------------------------------------

function Write-Status {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('White', 'Cyan', 'Green', 'Yellow', 'Red', 'Magenta')]
        [string]$Color = 'White'
    )

    Write-Host $Message -ForegroundColor $Color
}


function Test-Command {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return [bool](
        Get-Command $Name -ErrorAction SilentlyContinue
    )
}


function Find-EzaExecutable {
    [CmdletBinding()]
    param()

    $Command = Get-Command `
        'eza.exe' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($Command) {
        return $Command.Source
    }

    # Check the default WindowsApps installation location.
    $DefaultPath = Join-Path `
        $env:LOCALAPPDATA `
        'Microsoft\WindowsApps\eza.exe'

    if (Test-Path -LiteralPath $DefaultPath -PathType Leaf) {
        $WindowsAppsDirectory = Split-Path $DefaultPath -Parent
        $PathEntries = $env:PATH -split ';'

        if ($WindowsAppsDirectory -notin $PathEntries) {
            $env:PATH = "$WindowsAppsDirectory;$env:PATH"
        }

        return $DefaultPath
    }

    throw @"
eza.exe could not be located.

Restart PowerShell to refresh PATH, then run this script again.

If eza is not installed, install it from:
$EzaReleaseUrl
"@
}


# ------------------------------------------------------------
# 3. INSTALL / UPGRADE EZA
# ------------------------------------------------------------

function Install-Eza {
    [CmdletBinding()]
    param()

    Write-Status 'Checking for eza installation...' Cyan

    if (-not (Test-Command 'winget')) {
        throw @"
WinGet was not found.

Install eza manually:
$EzaReleaseUrl
"@
    }

    $EzaCommand = Get-Command `
        'eza.exe' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $EzaCommand) {
        Write-Status 'Installing eza via WinGet...' Cyan

        & winget install `
            --id $EzaPackageId `
            --exact `
            --source winget `
            --silent `
            --accept-package-agreements `
            --accept-source-agreements

        if ($LASTEXITCODE -ne 0) {
            throw "eza installation failed with exit code $LASTEXITCODE."
        }

        Write-Status 'eza installation completed.' Green
    }
    else {
        Write-Status 'eza is already installed.' Green

        Write-Status 'Checking for eza updates...' Cyan

        & winget upgrade `
            --id $EzaPackageId `
            --exact `
            --source winget `
            --silent `
            --accept-package-agreements `
            --accept-source-agreements

        if ($LASTEXITCODE -ne 0) {
            Write-Status (
                "WinGet upgrade returned exit code $LASTEXITCODE. " +
                'The existing eza installation will be retained.'
            ) Yellow
        }
        else {
            Write-Status 'eza upgrade check completed.' Green
        }
    }
}


# ------------------------------------------------------------
# 4. CONFIGURATION DIRECTORY
# ------------------------------------------------------------

function Initialize-EzaConfigDirectory {
    [CmdletBinding()]
    param()

    if (
        -not (
            Test-Path `
                -LiteralPath $EzaConfigDir `
                -PathType Container
        )
    ) {
        New-Item `
            -ItemType Directory `
            -Path $EzaConfigDir `
            -Force |
            Out-Null

        Write-Status "Created configuration directory: $EzaConfigDir" Green
    }
    else {
        Write-Status "Configuration directory exists: $EzaConfigDir" Cyan
    }
}


# ------------------------------------------------------------
# 5. CATPPUCCIN MOCHA THEME
# ------------------------------------------------------------

function Install-CatppuccinTheme {
    [CmdletBinding()]
    param()

    Write-Status 'Installing Catppuccin Mocha theme...' Cyan

    $ThemeConfiguration = @'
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

    Set-Content `
        -LiteralPath $ThemeFile `
        -Value $ThemeConfiguration `
        -Encoding utf8

    if (
        -not (Test-Path -LiteralPath $ThemeFile -PathType Leaf) -or
        (Get-Item -LiteralPath $ThemeFile).Length -eq 0
    ) {
        throw 'Catppuccin Mocha theme file was not created successfully.'
    }

    Write-Status "Catppuccin Mocha theme saved to: $ThemeFile" Green
}


# ------------------------------------------------------------
# 6. POWERSHELL PROFILE CONFIGURATION
# ------------------------------------------------------------

function Configure-PowerShellProfile {
    [CmdletBinding()]
    param()

    Write-Status 'Configuring PowerShell profile...' Cyan

    $ProfileDirectory = Split-Path $PROFILE -Parent

    if (
        -not (
            Test-Path `
                -LiteralPath $ProfileDirectory `
                -PathType Container
        )
    ) {
        New-Item `
            -ItemType Directory `
            -Path $ProfileDirectory `
            -Force |
            Out-Null
    }

    if (-not (Test-Path -LiteralPath $PROFILE -PathType Leaf)) {
        New-Item `
            -ItemType File `
            -Path $PROFILE `
            -Force |
            Out-Null
    }

    [string]$ProfileContent = Get-Content `
        -LiteralPath $PROFILE `
        -Raw

    $HasStartMarker = $ProfileContent.Contains($ProfileStartMarker)
    $HasEndMarker = $ProfileContent.Contains($ProfileEndMarker)

    if ($HasStartMarker -xor $HasEndMarker) {
        throw @"
The eza configuration in the PowerShell profile has incomplete markers.

Review the profile manually:
$PROFILE
"@
    }

    # Remove the existing managed block before updating it.
    if ($HasStartMarker -and $HasEndMarker) {
        $StartIndex = $ProfileContent.IndexOf($ProfileStartMarker)
        $EndIndex = $ProfileContent.IndexOf($ProfileEndMarker)

        if ($EndIndex -lt $StartIndex) {
            throw 'The eza profile configuration markers are incorrectly ordered.'
        }

        $EndIndex += $ProfileEndMarker.Length

        $BeforeBlock = $ProfileContent.Substring(0, $StartIndex)
        $AfterBlock = $ProfileContent.Substring($EndIndex)

        $ProfileContent = $BeforeBlock + $AfterBlock
    }

    $EzaProfileBlock = @'
# ===== BEGIN EZA CONFIGURATION =====

$env:EZA_CONFIG_DIR = "$env:USERPROFILE\.config\eza"

# Remove conflicting color environment variables.
if (Test-Path Env:LS_COLORS) {
    Remove-Item Env:LS_COLORS
}

if (Test-Path Env:EXA_COLORS) {
    Remove-Item Env:EXA_COLORS
}

if (Get-Command eza -CommandType Application -ErrorAction SilentlyContinue) {

    function ls {
        eza --icons @args
    }

    function ll {
        eza -lh --git --icons @args
    }

    function la {
        eza -lah --git --icons @args
    }

    function lt {
        eza --tree --level=2 --icons @args
    }

    function treeg {
        eza --tree --git --icons @args
    }

    function llt {
        eza -lh --git --icons --sort=modified @args
    }

    function lls {
        eza -lh --git --icons --sort=size @args
    }

    function lsd {
        eza -D --icons @args
    }

    function eza-info {
        eza --version
        Write-Host "Theme: $env:EZA_CONFIG_DIR\theme.yml"
    }

    function eza-test {
        eza --icons --git --header
    }
}

# ===== END EZA CONFIGURATION =====
'@

    $UpdatedProfileContent = (
        $ProfileContent.TrimEnd() +
        "`n`n" +
        $EzaProfileBlock
    )

    Set-Content `
        -LiteralPath $PROFILE `
        -Value $UpdatedProfileContent `
        -Encoding utf8

    Write-Status 'PowerShell profile updated successfully.' Green
}


# ------------------------------------------------------------
# 7. VERIFICATION
# ------------------------------------------------------------

function Test-EzaInstallation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$EzaCmd
    )

    Write-Status 'Verifying eza installation...' Cyan

    & $EzaCmd --version

    if ($LASTEXITCODE -ne 0) {
        throw "eza verification failed with exit code $LASTEXITCODE."
    }

    Write-Status 'eza is operational.' Green

    if (Test-Path -LiteralPath $ThemeFile -PathType Leaf) {
        Write-Status 'Catppuccin Mocha theme file is available.' Green
    }
}


# ------------------------------------------------------------
# 8. EXECUTION
# ------------------------------------------------------------

Write-Host ''
Write-Host '==================================================' -ForegroundColor Cyan
Write-Host ' PowerShell eza Setup' -ForegroundColor Cyan
Write-Host '==================================================' -ForegroundColor Cyan
Write-Host ''

try {
    # Install or upgrade eza.
    Install-Eza

    # Resolve the executable.
    $EzaCmd = Find-EzaExecutable

    Write-Status "Using eza executable: $EzaCmd" Cyan

    # Initialize configuration.
    Initialize-EzaConfigDirectory

    # Install Catppuccin Mocha theme.
    Install-CatppuccinTheme

    # Configure PowerShell profile.
    Configure-PowerShellProfile

    # Verify the installation.
    Test-EzaInstallation -EzaCmd $EzaCmd

    Write-Host ''
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Status 'EZA SETUP COMPLETE' Green
    Write-Host '==================================================' -ForegroundColor Cyan

    Write-Host ''
    Write-Status 'Available commands:' Magenta

    Write-Host '  ls, ll, la, lt, llt, lls, lsd, treeg'
    Write-Host '  eza-info, eza-test'

    Write-Host ''
    Write-Status 'Restart PowerShell or run: . $PROFILE' Cyan
    Write-Status 'Enjoy Catppuccin Mocha with eza.' Magenta
}
catch {
    Write-Host ''
    Write-Status $_.Exception.Message Red

    exit 1
}

