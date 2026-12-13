#Requires -Version 7.0

# ============================================================
# Bat + Catppuccin Setup
# Delta optional, with less fallback
# Windows-first, CI-safe, idempotent
# ============================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'


# ------------------------------------------------------------
# 1. CONFIGURATION
# ------------------------------------------------------------

$BatPackageId = 'sharkdp.bat'

$BatRepositoryUrl = 'https://github.com/sharkdp/bat'
$BatReleaseUrl = 'https://github.com/sharkdp/bat/releases'

$CatppuccinThemeUrl = (
    'https://github.com/catppuccin/bat/raw/main/themes/Catppuccin%20Mocha.tmTheme'
)

$BatConfigDirectory = Join-Path $HOME '.config\bat'
$BatThemesDirectory = Join-Path $BatConfigDirectory 'themes'

$BatConfigFile = Join-Path $BatConfigDirectory 'config'

$BatThemeName = 'Catppuccin Mocha'
$BatThemeFile = Join-Path $BatThemesDirectory "$BatThemeName.tmTheme"

$ProfileStartMarker = '# ===== BEGIN BAT_THEME CONFIGURATION ====='
$ProfileEndMarker = '# ===== END BAT_THEME CONFIGURATION ====='


# ------------------------------------------------------------
# 2. UI HELPERS
# ------------------------------------------------------------

$Colors = @{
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

    $Icons = @{
        Info    = '•'
        Success = '✓'
        Warning = '⚠'
        Error   = '✗'
    }

    Write-Host (
        '{0} {1}' -f $Icons[$Type], $Message
    ) -ForegroundColor $Colors[$Type]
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


# ------------------------------------------------------------
# 3. BAT INSTALLATION
# ------------------------------------------------------------

function Install-Bat {
    [CmdletBinding()]
    param()

    Write-Status 'Installing bat...' -Type Info

    if (-not (Test-Command 'winget')) {
        throw @"
No supported package manager was found.

Install bat manually:
$BatReleaseUrl
"@
    }

    & winget install `
        --id $BatPackageId `
        --source winget `
        --accept-package-agreements `
        --accept-source-agreements `
        --silent

    if ($LASTEXITCODE -ne 0) {
        throw "winget installation failed with exit code $LASTEXITCODE."
    }

    Write-Status 'Bat installation completed.' -Type Success
}


function Find-BatExecutable {
    [CmdletBinding()]
    param()

    # Check the current PATH.
    $Command = Get-Command `
        'bat.exe' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($Command) {
        return $Command.Source
    }

    # Check the default WindowsApps installation location.
    $DefaultPath = Join-Path `
        $env:LOCALAPPDATA `
        'Microsoft\WindowsApps\bat.exe'

    if (Test-Path -LiteralPath $DefaultPath -PathType Leaf) {
        $WindowsAppsDirectory = Split-Path $DefaultPath -Parent
        $PathEntries = $env:PATH -split ';'

        if ($WindowsAppsDirectory -notin $PathEntries) {
            $env:PATH = "$WindowsAppsDirectory;$env:PATH"
        }

        return $DefaultPath
    }

    throw @"
bat.exe was installed but could not be located.

Restart PowerShell to refresh PATH, then run this script again.
"@
}


# ------------------------------------------------------------
# 4. BAT CONFIGURATION DIRECTORY
# ------------------------------------------------------------

function Get-BatConfigDir {
    [CmdletBinding()]
    param()

    if (-not (Test-Path -LiteralPath $BatConfigDirectory -PathType Container)) {
        New-Item `
            -ItemType Directory `
            -Path $BatConfigDirectory `
            -Force |
            Out-Null
    }

    return $BatConfigDirectory
}


# ------------------------------------------------------------
# 5. CATPPUCCIN MOCHA THEME
# ------------------------------------------------------------

function Install-CatppuccinTheme {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BatCmd
    )

    Write-Status 'Installing Catppuccin Mocha theme...' -Type Info

    $ConfigDirectory = Get-BatConfigDir

    New-Item `
        -ItemType Directory `
        -Path $BatThemesDirectory `
        -Force |
        Out-Null

    if (Test-Path -LiteralPath $BatThemeFile -PathType Leaf) {
        Write-Status 'Catppuccin Mocha theme already exists.' -Type Info
    }
    else {
        try {
            Invoke-WebRequest `
                -Uri $CatppuccinThemeUrl `
                -OutFile $BatThemeFile `
                -ErrorAction Stop

            if (
                -not (Test-Path -LiteralPath $BatThemeFile -PathType Leaf) -or
                (Get-Item -LiteralPath $BatThemeFile).Length -eq 0
            ) {
                throw 'The theme download did not produce a valid file.'
            }

            Write-Status 'Catppuccin Mocha theme installed.' -Type Success
        }
        catch {
            throw (
                'Failed to download Catppuccin Mocha theme: {0}' `
                    -f $_.Exception.Message
            )
        }
    }

    # Build the bat theme cache.
    & $BatCmd cache --build

    if ($LASTEXITCODE -ne 0) {
        throw "Bat theme cache generation failed with exit code $LASTEXITCODE."
    }

    Write-Status 'Bat theme cache built successfully.' -Type Success
}


# ------------------------------------------------------------
# 6. BAT CONFIGURATION FILE
# ------------------------------------------------------------

function Configure-Bat {
    [CmdletBinding()]
    param()

    $ConfigDirectory = Get-BatConfigDir

    # Select Delta when installed; otherwise use less.
    $DeltaCommand = Get-Command `
        delta `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($DeltaCommand) {
        $BatPager = 'delta'

        Write-Status 'Delta detected. Using Delta as the bat pager.' -Type Success
    }
    else {
        $BatPager = 'less'

        Write-Status 'Delta not found. Using less as the bat pager.' -Type Warning
    }

    $Configuration = @"
# ============================================================
# bat configuration file
# Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
# Repository: $BatRepositoryUrl
# Documentation: $BatRepositoryUrl#configuration-file
# Theme: $BatThemeName
# ============================================================


# ------------------------------------------------------------
# Core Behavior
# ------------------------------------------------------------

--paging=always
--pager="$BatPager"
--color=always
--strip-ansi=auto


# ------------------------------------------------------------
# Git Integration
# ------------------------------------------------------------

--diff-context=3


# ------------------------------------------------------------
# Display Style
# ------------------------------------------------------------

--style=numbers,changes,header,grid
--wrap=auto


# ------------------------------------------------------------
# Theme
# ------------------------------------------------------------

# Controlled through the BAT_THEME environment variable.
# Set in the PowerShell profile:
`$env:BAT_THEME = "$BatThemeName"


# ------------------------------------------------------------
# Syntax Mapping
# ------------------------------------------------------------

--map-syntax ".ignore:Git Ignore"
--map-syntax "*.conf:INI"
--map-syntax "*.env:INI"
--map-syntax "Dockerfile*:Dockerfile"
--map-syntax "Jenkinsfile*:Groovy"
--map-syntax "Makefile:Makefile"
--map-syntax "*.mk:Makefile"
"@

    Set-Content `
        -LiteralPath $BatConfigFile `
        -Value $Configuration `
        -Encoding utf8

    Write-Status "Bat configuration written to $BatConfigFile." -Type Success
}


# ------------------------------------------------------------
# 7. POWERSHELL PROFILE CONFIGURATION
# ------------------------------------------------------------

function Configure-PowerShellProfile {
    [CmdletBinding()]
    param()

    Write-Status 'Configuring PowerShell profile...' -Type Info

    $ProfileDirectory = Split-Path $PROFILE -Parent

    if (-not (Test-Path -LiteralPath $ProfileDirectory -PathType Container)) {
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

    # Detect incomplete or corrupted managed blocks.
    if ($HasStartMarker -xor $HasEndMarker) {
        throw @"
The bat configuration in the PowerShell profile has incomplete markers.

Review the profile manually:
$PROFILE
"@
    }

    # Remove the previous managed block before updating it.
    if ($HasStartMarker -and $HasEndMarker) {
        $StartIndex = $ProfileContent.IndexOf($ProfileStartMarker)
        $EndIndex = $ProfileContent.IndexOf($ProfileEndMarker)

        if ($EndIndex -lt $StartIndex) {
            throw 'The bat profile configuration markers are incorrectly ordered.'
        }

        $EndIndex += $ProfileEndMarker.Length

        $BeforeBlock = $ProfileContent.Substring(0, $StartIndex)
        $AfterBlock = $ProfileContent.Substring($EndIndex)

        $ProfileContent = $BeforeBlock + $AfterBlock
    }

    $ProfileConfiguration = @"

$ProfileStartMarker
# Bat theme environment.
`$env:BAT_THEME = '$BatThemeName'

# Use bat as the cat replacement.
Set-Alias cat bat
$ProfileEndMarker
"@

    $UpdatedProfileContent = $ProfileContent.TrimEnd() + $ProfileConfiguration

    Set-Content `
        -LiteralPath $PROFILE `
        -Value $UpdatedProfileContent `
        -Encoding utf8

    Write-Status 'Bat configuration added to PowerShell profile.' -Type Success
}


# ------------------------------------------------------------
# 8. EXECUTION
# ------------------------------------------------------------

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ' Bat + Catppuccin Setup' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ''

try {
    # Install bat if its executable is unavailable.
    $ExistingBat = Get-Command `
        'bat.exe' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $ExistingBat) {
        Install-Bat
    }
    else {
        Write-Status 'Bat is already available.' -Type Info
    }

    # Locate the executable.
    $BatCmd = Find-BatExecutable

    Write-Status "Using bat executable: $BatCmd" -Type Info

    # Install theme and configure bat.
    Install-CatppuccinTheme -BatCmd $BatCmd

    Configure-Bat

    Configure-PowerShellProfile

    Write-Host ''
    Write-Status 'Bat + Catppuccin setup completed successfully.' -Type Success

    Write-Host ''
    Write-Host 'Restart PowerShell or run:' -ForegroundColor Yellow
    Write-Host '. $PROFILE' -ForegroundColor Yellow
}
catch {
    Write-Host ''
    Write-Status $_.Exception.Message -Type Error

    exit 1
}
