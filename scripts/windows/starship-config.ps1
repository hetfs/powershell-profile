#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    # Replace a differing installer-owned Starship configuration.
    # No backup is created.
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# PowerShell Starship Configuration
# Author: Fredaw Lomdo
# Repository: https://github.com/hetfs/powershell-profile
# Target: PowerShell 7.0+
# Platforms: Windows, Linux, macOS
# ============================================================

# ------------------------------------------------------------
# 1. Paths and markers
# ------------------------------------------------------------

$script:ConfigDir = Join-Path $HOME '.config/starship'
$script:ConfigFile = Join-Path $script:ConfigDir 'starship.toml'

# Use the native PowerShell all-hosts profile on each platform.
$script:ProfilePath = $PROFILE.CurrentUserAllHosts

$script:BeginMarker = '# ===== BEGIN STARSHIP CONFIGURATION ====='
$script:EndMarker = '# ===== END STARSHIP CONFIGURATION ====='

if ([string]::IsNullOrWhiteSpace($script:ProfilePath)) {
    throw 'Unable to resolve the current-user all-hosts PowerShell profile.'
}

# ------------------------------------------------------------
# 2. Default Starship TOML configuration
# ------------------------------------------------------------

$script:DefaultTOML = @'
# Starship configuration
# Catppuccin Mocha | Windows | PowerShell 7+

"$schema" = 'https://starship.rs/config-schema.json'

# ---------------------------------------------------------------------------
# Prompt layout
# ---------------------------------------------------------------------------

format = """
[](fg:surface0)\
$os\
$username\
$shell\
[](fg:surface0 bg:peach)\
$directory\
[](fg:peach bg:green)\
$git_branch\
$git_status\
[](fg:green bg:teal)\
$c\
$cpp\
$lua\
$rust\
$golang\
$nodejs\
$php\
$java\
$kotlin\
$haskell\
$python\
[](fg:teal bg:blue)\
$docker_context\
[](fg:blue bg:mauve)\
$time\
[](fg:mauve)\
$line_break\
$character"""

# ---------------------------------------------------------------------------
# Catppuccin Mocha palette
# ---------------------------------------------------------------------------

palette = 'catppuccin_mocha'

[palettes.catppuccin_mocha]
rosewater = '#f5e0dc'
flamingo = '#f2cdcd'
pink = '#f5c2e7'
mauve = '#cba6f7'
red = '#f38ba8'
maroon = '#eba0ac'
peach = '#fab387'
yellow = '#f9e2af'
green = '#a6e3a1'
teal = '#94e2d5'
sky = '#89dceb'
sapphire = '#74c7ec'
blue = '#89b4fa'
lavender = '#b4befe'
text = '#cdd6f4'
subtext1 = '#bac2de'
subtext0 = '#a6adc8'
overlay2 = '#9399b2'
overlay1 = '#7f849c'
overlay0 = '#6c7086'
surface2 = '#585b70'
surface1 = '#45475a'
surface0 = '#313244'
base = '#1e1e2e'
mantle = '#181825'
crust = '#11111b'

# ---------------------------------------------------------------------------
# Operating system
# ---------------------------------------------------------------------------

[os]
disabled = true
style = 'bg:surface0 fg:text'
format = '[$symbol]($style)'

[os.symbols]
Windows = '󰍲'
Linux = '󰌽'
Macos = ''

# ---------------------------------------------------------------------------
# Username
# ---------------------------------------------------------------------------

[username]
disabled = true
show_always = true
style_user = 'bg:surface0 fg:text'
style_root = 'bg:surface0 fg:red'
format = '[ $user ]($style)'

# ---------------------------------------------------------------------------
# Shell indicator
# ---------------------------------------------------------------------------

[shell]
disabled = false
powershell_indicator = ' powershell'
pwsh_indicator = ' '
unknown_indicator = ''
style = 'bg:surface0 fg:subtext0'
format = '[ $indicator ]($style)'

# ---------------------------------------------------------------------------
# Directory
# ---------------------------------------------------------------------------

[directory]
disabled = false
style = 'fg:mantle bg:peach'
format = '[ $path ]($style)[$read_only]($read_only_style)'
truncation_length = 3
truncation_symbol = '…/'
home_symbol = '~'
read_only = ' 󰌾'
read_only_style = 'fg:red bg:peach'
truncate_to_repo = true

# ---------------------------------------------------------------------------
# Git
# ---------------------------------------------------------------------------

[git_branch]
disabled = false
symbol = ' '
style = 'bg:green'
format = '[[ $symbol$branch ](fg:base bg:green)]($style)'

[git_status]
disabled = false
style = 'bg:green'
format = '[[($all_status$ahead_behind )](fg:base bg:green)]($style)'

# ---------------------------------------------------------------------------
# Programming languages
# ---------------------------------------------------------------------------

[c]
disabled = false
symbol = 'C '
style = 'fg:base bg:teal'
version_format = 'v${raw}'
detect_extensions = ['c', 'h']
detect_files = []
detect_folders = []
commands = [
    ['cc', '--version'],
    ['gcc', '--version'],
    ['clang', '--version']
]
format = '[ $symbol($version) ]($style)'

[cpp]
disabled = false
symbol = 'C++ '
style = 'fg:base bg:teal'
version_format = 'v${raw}'
detect_extensions = [
    'cpp', 'cc', 'cxx', 'c++',
    'hpp', 'hh', 'hxx', 'h++', 'tcc'
]
detect_files = []
detect_folders = []
commands = [
    ['c++', '--version'],
    ['g++', '--version'],
    ['clang++', '--version']
]
format = '[ $symbol($version) ]($style)'

[lua]
disabled = false
symbol = '🌙 '
style = 'fg:base bg:teal'
version_format = 'v${raw}'
detect_extensions = ['lua']
detect_files = [
    '.lua-version',
    '.luarc.json',
    'stylua.toml'
]
detect_folders = ['lua']
format = '[ $symbol($version) ]($style)'

[rust]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[golang]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[nodejs]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[php]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[java]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[kotlin]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[haskell]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[python]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

# ---------------------------------------------------------------------------
# Docker
# ---------------------------------------------------------------------------

[docker_context]
disabled = false
symbol = ' '
style = 'fg:base bg:blue'
format = '[ $symbol$context ]($style)'

# ---------------------------------------------------------------------------
# Time
# ---------------------------------------------------------------------------

[time]
disabled = true
time_format = '%R'
style = 'bg:mauve'
format = '[[  $time ](fg:mantle bg:mauve)]($style)'

# ---------------------------------------------------------------------------
# Prompt character
# ---------------------------------------------------------------------------

[line_break]
disabled = false

[character]
disabled = false
success_symbol = '[➜](bold fg:green) '
error_symbol = '[✗](bold fg:red) '
vimcmd_symbol = '[❮](bold fg:green) '
vimcmd_replace_one_symbol = '[❮](bold fg:mauve) '
vimcmd_replace_symbol = '[❮](bold fg:mauve) '
vimcmd_visual_symbol = '[❮](bold fg:yellow) '
'@

# ------------------------------------------------------------
# 3. Profile configuration block
# ------------------------------------------------------------

function Get-StarshipProfileBlock {
    [CmdletBinding()]
    param()

    @'
# ===== BEGIN STARSHIP CONFIGURATION =====

# Starship prompt initialization
# https://starship.rs/

$starshipCommand = Get-Command -Name 'starship' -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($starshipCommand) {
    $env:STARSHIP_CONFIG = Join-Path $HOME '.config/starship/starship.toml'

    $starshipInit = & $starshipCommand.Source init powershell
    $starshipExitCode = $LASTEXITCODE

    if ($starshipExitCode -eq 0) {
        Invoke-Expression ($starshipInit -join "`n")
    }
    else {
        Write-Warning "Starship initialization failed with exit code $starshipExitCode."
    }
}

# ===== END STARSHIP CONFIGURATION =====
'@
}

# ------------------------------------------------------------
# 4. File and path safety
# ------------------------------------------------------------

function Test-StarshipReparsePoint {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return $false
    }

    $item = Get-Item -LiteralPath $Path -Force

    return (
        ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0
    )
}

function Read-StarshipTextFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [pscustomobject]@{
            Content  = ''
            Encoding = [System.Text.UTF8Encoding]::new($false, $true)
            NewLine  = [Environment]::NewLine
        }
    }

    $bytes = [System.IO.File]::ReadAllBytes($Path)

    $encoding = [System.Text.UTF8Encoding]::new($false, $true)
    $offset = 0

    # Detect UTF-32 before UTF-16 because their BOMs overlap.
    if (
        $bytes.Length -ge 4 -and
        $bytes[0] -eq 0xFF -and
        $bytes[1] -eq 0xFE -and
        $bytes[2] -eq 0x00 -and
        $bytes[3] -eq 0x00
    ) {
        $encoding = [System.Text.UTF32Encoding]::new($false, $true, $true)
        $offset = 4
    }
    elseif (
        $bytes.Length -ge 4 -and
        $bytes[0] -eq 0x00 -and
        $bytes[1] -eq 0x00 -and
        $bytes[2] -eq 0xFE -and
        $bytes[3] -eq 0xFF
    ) {
        $encoding = [System.Text.UTF32Encoding]::new($true, $true, $true)
        $offset = 4
    }
    elseif (
        $bytes.Length -ge 3 -and
        $bytes[0] -eq 0xEF -and
        $bytes[1] -eq 0xBB -and
        $bytes[2] -eq 0xBF
    ) {
        $encoding = [System.Text.UTF8Encoding]::new($true, $true)
        $offset = 3
    }
    elseif (
        $bytes.Length -ge 2 -and
        $bytes[0] -eq 0xFF -and
        $bytes[1] -eq 0xFE
    ) {
        $encoding = [System.Text.UnicodeEncoding]::new($false, $true, $true)
        $offset = 2
    }
    elseif (
        $bytes.Length -ge 2 -and
        $bytes[0] -eq 0xFE -and
        $bytes[1] -eq 0xFF
    ) {
        $encoding = [System.Text.UnicodeEncoding]::new($true, $true, $true)
        $offset = 2
    }

    $content = $encoding.GetString(
        $bytes,
        $offset,
        $bytes.Length - $offset
    )

    $newLine = if ($content.Contains("`r`n")) {
        "`r`n"
    }
    elseif ($content.Contains("`n")) {
        "`n"
    }
    elseif ($content.Contains("`r")) {
        "`r"
    }
    else {
        [Environment]::NewLine
    }

    [pscustomobject]@{
        Content  = $content
        Encoding = $encoding
        NewLine  = $newLine
    }
}

# ------------------------------------------------------------
# 5. Staged text file writer
# ------------------------------------------------------------

function Write-StarshipAtomicFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content,

        [Parameter(Mandatory)]
        [System.Text.Encoding]$Encoding
    )

    $directory = Split-Path -Parent $Path

    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        throw "Destination directory does not exist: $directory"
    }

    $temporaryPath = Join-Path $directory (
        '.starship-' + [guid]::NewGuid().ToString('N') + '.tmp'
    )

    try {
        $preamble = $Encoding.GetPreamble()
        $body = $Encoding.GetBytes($Content)

        $bytes = [byte[]]::new($preamble.Length + $body.Length)

        [Array]::Copy(
            $preamble, 0,
            $bytes, 0,
            $preamble.Length
        )

        [Array]::Copy(
            $body, 0,
            $bytes, $preamble.Length,
            $body.Length
        )

        [System.IO.File]::WriteAllBytes($temporaryPath, $bytes)

        # The temporary file is in the same directory, avoiding
        # cross-volume moves during replacement.
        [System.IO.File]::Move($temporaryPath, $Path, $true)
    }
    finally {
        if (Test-Path -LiteralPath $temporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction SilentlyContinue
        }
    }
}

# ------------------------------------------------------------
# 6. Validate profile markers
# ------------------------------------------------------------

function Test-StarshipProfileState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    $beginPattern = '(?m)^[ \t]*' + [regex]::Escape($script:BeginMarker) + '[ \t]*\r?$'
    $endPattern = '(?m)^[ \t]*' + [regex]::Escape($script:EndMarker) + '[ \t]*\r?$'

    $beginMatches = [regex]::Matches($Content, $beginPattern)
    $endMatches = [regex]::Matches($Content, $endPattern)

    if ($beginMatches.Count -ne $endMatches.Count) {
        throw 'Starship profile markers are incomplete. No changes were made.'
    }

    if ($beginMatches.Count -gt 1) {
        throw 'Duplicate Starship profile markers detected. No changes were made.'
    }

    if ($beginMatches.Count -eq 1) {
        if ($endMatches[0].Index -le $beginMatches[0].Index) {
            throw 'Starship profile markers are incorrectly ordered. No changes were made.'
        }
    }

    return ($beginMatches.Count -eq 1)
}

# ------------------------------------------------------------
# 7. Update managed profile section
# ------------------------------------------------------------

function Update-StarshipProfileContent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content,

        [Parameter(Mandatory)]
        [string]$Block,

        [Parameter(Mandatory)]
        [string]$NewLine
    )

    $exists = Test-StarshipProfileState -Content $Content

    $normalizedBlock = $Block -replace "`r`n|`n|`r", $NewLine

    if ($exists) {
        $beginIndex = $Content.IndexOf($script:BeginMarker)
        $endIndex = $Content.IndexOf($script:EndMarker)

        $endIndex += $script:EndMarker.Length

        return (
            $Content.Substring(0, $beginIndex) +
            $normalizedBlock +
            $Content.Substring($endIndex)
        )
    }

    if ([string]::IsNullOrEmpty($Content)) {
        return $normalizedBlock
    }

    return (
        $Content.TrimEnd("`r", "`n") +
        $NewLine +
        $NewLine +
        $normalizedBlock
    )
}

# ------------------------------------------------------------
# 8. Configure Starship TOML
# ------------------------------------------------------------

function Install-StarshipConfig {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [switch]$Force
    )

    Write-Host ''
    Write-Host 'Starship configuration' -ForegroundColor Cyan

    if (Test-StarshipReparsePoint -Path $script:ConfigFile) {
        throw "Refusing to replace a reparse-point configuration file: $script:ConfigFile"
    }

    $configExists = Test-Path -LiteralPath $script:ConfigFile -PathType Leaf
    $existingContent = $null

    if ($configExists) {
        $existingContent = [System.IO.File]::ReadAllText($script:ConfigFile)

        if ($existingContent -ceq $script:DefaultTOML) {
            Write-Host 'Starship configuration is already current.' -ForegroundColor Green
            return
        }

        if (-not $Force) {
            Write-Warning 'An existing Starship configuration differs from the installer template.'
            Write-Warning 'It was preserved because it may contain user customizations.'
            Write-Host 'Use -Force to replace it with the installer template.' -ForegroundColor Yellow
            return
        }
    }

    if ($PSCmdlet.ShouldProcess(
        $script:ConfigFile,
        'Write Starship configuration'
    )) {
        if (-not (Test-Path -LiteralPath $script:ConfigDir -PathType Container)) {
            throw "Starship configuration directory is unavailable: $script:ConfigDir"
        }

        # Recheck the file immediately before committing.
        if (Test-StarshipReparsePoint -Path $script:ConfigFile) {
            throw "Refusing to replace a reparse-point configuration file: $script:ConfigFile"
        }

        $currentExists = Test-Path -LiteralPath $script:ConfigFile -PathType Leaf

        if ($currentExists -ne $configExists) {
            throw 'The Starship configuration changed during installation. No changes were committed.'
        }

        if ($currentExists) {
            $currentContent = [System.IO.File]::ReadAllText($script:ConfigFile)

            if ($currentContent -cne $existingContent) {
                throw 'The Starship configuration changed during installation. No changes were committed.'
            }
        }

        Write-StarshipAtomicFile `
            -Path $script:ConfigFile `
            -Content $script:DefaultTOML `
            -Encoding ([System.Text.UTF8Encoding]::new($false))

        Write-Host "Starship configuration written: $script:ConfigFile" -ForegroundColor Green
    }
}

# ------------------------------------------------------------
# 9. Configure PowerShell profile
# ------------------------------------------------------------

function Install-StarshipProfile {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param()

    Write-Host ''
    Write-Host 'PowerShell profile integration' -ForegroundColor Cyan

    $profileDirectory = Split-Path -Parent $script:ProfilePath

    if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {
        if (-not $PSCmdlet.ShouldProcess(
            $profileDirectory,
            'Create PowerShell profile directory'
        )) {
            return
        }

        New-Item -ItemType Directory -Path $profileDirectory -Force |
            Out-Null
    }

    if (Test-StarshipReparsePoint -Path $script:ProfilePath) {
        throw "Refusing to modify a reparse-point profile file: $script:ProfilePath"
    }

    $profileData = Read-StarshipTextFile -Path $script:ProfilePath

    # Validate before attempting any profile changes.
    $null = Test-StarshipProfileState -Content $profileData.Content

    $block = Get-StarshipProfileBlock

    $updatedContent = Update-StarshipProfileContent `
        -Content $profileData.Content `
        -Block $block `
        -NewLine $profileData.NewLine

    if ($updatedContent -ceq $profileData.Content) {
        Write-Host 'Starship profile integration is already current.' -ForegroundColor Green
        return
    }

    if ($PSCmdlet.ShouldProcess(
        $script:ProfilePath,
        'Install or update managed Starship profile section'
    )) {
        # Re-read before committing to detect concurrent modifications.
        if (Test-StarshipReparsePoint -Path $script:ProfilePath) {
            throw "Refusing to modify a reparse-point profile file: $script:ProfilePath"
        }

        $currentData = Read-StarshipTextFile -Path $script:ProfilePath

        if ($currentData.Content -cne $profileData.Content) {
            throw 'The PowerShell profile changed during installation. No changes were committed.'
        }

        Write-StarshipAtomicFile `
            -Path $script:ProfilePath `
            -Content $updatedContent `
            -Encoding $profileData.Encoding

        Write-Host 'Starship profile integration updated.' -ForegroundColor Green
    }
}

# ------------------------------------------------------------
# 10. Preflight
# ------------------------------------------------------------

Write-Host ''
Write-Host 'Configuring Starship for PowerShell...' -ForegroundColor Cyan

# Validate the profile before changing any files.
if (Test-Path -LiteralPath $script:ProfilePath -PathType Leaf) {
    if (Test-StarshipReparsePoint -Path $script:ProfilePath) {
        throw "Refusing to modify a reparse-point profile file: $script:ProfilePath"
    }

    $preflightProfile = Read-StarshipTextFile -Path $script:ProfilePath

    $null = Test-StarshipProfileState -Content $preflightProfile.Content
}

if (Test-StarshipReparsePoint -Path $script:ConfigDir) {
    throw "Refusing to use a reparse-point configuration directory: $script:ConfigDir"
}

# Create only the required Starship configuration directory.
if (-not (Test-Path -LiteralPath $script:ConfigDir -PathType Container)) {
    if ($PSCmdlet.ShouldProcess(
        $script:ConfigDir,
        'Create Starship configuration directory'
    )) {
        New-Item -ItemType Directory -Path $script:ConfigDir -Force |
            Out-Null
    }
}

# A -WhatIf run must not proceed to writes when the directory
# was not actually created.
if (Test-Path -LiteralPath $script:ConfigDir -PathType Container) {
    Install-StarshipConfig -Force:$Force
}
else {
    Write-Host 'Starship configuration directory was not created. Configuration write skipped.' -ForegroundColor Yellow
}

Install-StarshipProfile

# ------------------------------------------------------------
# 11. Validate executable
# ------------------------------------------------------------

$starshipCommand = Get-Command -Name 'starship' -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($starshipCommand) {
    $versionOutput = & $starshipCommand.Source --version
    $versionExitCode = $LASTEXITCODE

    if ($versionExitCode -eq 0) {
        Write-Host "Starship detected: $versionOutput" -ForegroundColor Green
    }
    else {
        Write-Warning "Starship was found, but its version check failed with exit code $versionExitCode."
    }
}
else {
    Write-Warning 'Starship is not installed or is not available on PATH.'
    Write-Host 'Install it separately using:' -ForegroundColor Cyan

    if ($IsWindows) {
        Write-Host '  winget install Starship.Starship'
        Write-Host '  scoop install starship'
    }

    Write-Host '  cargo install starship --locked'
}

# ------------------------------------------------------------
# 12. Completion
# ------------------------------------------------------------

Write-Host ''
Write-Host '==================================================' -ForegroundColor DarkCyan
Write-Host ' STARSHIP CONFIGURATION FINISHED' -ForegroundColor Green
Write-Host '==================================================' -ForegroundColor DarkCyan

Write-Host ''
Write-Host "Configuration: $script:ConfigFile" -ForegroundColor Cyan
Write-Host "Profile:       $script:ProfilePath" -ForegroundColor Cyan

Write-Host ''
Write-Host 'Next step:' -ForegroundColor Yellow
Write-Host '  Open a new PowerShell session or reload the all-hosts profile.'
Write-Host ''
