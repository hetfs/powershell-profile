# ============================================================================
# HETFS PowerShell Profile Setup
# Repository: https://github.com/hetfs/powershell-profile
# ============================================================================
#
# Description:
#   Installs the HETFS PowerShell profile and its supporting dependencies.
#
# Requirements:
#   - Windows
#   - Windows PowerShell 5.1 or PowerShell 7+
#   - Administrator privileges
#   - Internet connectivity
#   - WinGet for developer tool installation
#
# ============================================================================


# ============================================================================
# 1. CONFIGURATION
# ============================================================================

# Remote PowerShell profile source.
$profileSourceUri = 'https://raw.githubusercontent.com/hetfs/powershell-profile/main/Microsoft.PowerShell_profile.ps1'


# ============================================================================
# 2. ENVIRONMENT AND SECURITY HELPERS
# ============================================================================

# Enable TLS 1.2 for compatibility with older Windows PowerShell versions.
function Enable-Tls12 {
    try {
        [Net.ServicePointManager]::SecurityProtocol =
            [Net.ServicePointManager]::SecurityProtocol -bor
            [Net.SecurityProtocolType]::Tls12
    }
    catch {
        Write-Verbose "Unable to enable TLS 1.2 explicitly: $_"
    }
}

# Initialize TLS configuration before making network requests.
Enable-Tls12


# Test whether the current session has administrator privileges.
function Test-IsAdministrator {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)

        return $principal.IsInRole(
            [Security.Principal.WindowsBuiltInRole]::Administrator
        )
    }
    catch {
        Write-Warning "Unable to determine administrator privileges: $_"
        return $false
    }
}


# Test whether a command is available as an executable.
# This avoids treating PowerShell aliases and functions as installed tools.
function Test-Command {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return $null -ne (
        Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue
    )
}


# Test internet connectivity using GitHub.
function Test-InternetConnection {
    $response = $null

    try {
        $request = [System.Net.WebRequest]::Create('https://github.com')
        $request.Method = 'HEAD'
        $request.Timeout = 10000

        $response = $request.GetResponse()

        return $true
    }
    catch {
        Write-Warning 'Internet connectivity is required, but GitHub is not reachable.'
        return $false
    }
    finally {
        if ($response) {
            $response.Close()
        }
    }
}


# ============================================================================
# 3. DOWNLOAD HELPERS
# ============================================================================

# Download remote content to a local file.
function Save-UriToFile {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Uri,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$OutFile
    )

    $client = New-Object System.Net.WebClient

    try {
        $client.DownloadFile($Uri, $OutFile)

        if (-not (Test-Path -Path $OutFile -PathType Leaf)) {
            throw 'The downloaded file could not be found.'
        }

        if ((Get-Item -Path $OutFile).Length -eq 0) {
            throw 'The downloaded file is empty.'
        }
    }
    finally {
        $client.Dispose()
    }
}


# ============================================================================
# 4. PROFILE BACKUP AND INSTALLATION
# ============================================================================

# Create a timestamped backup of the existing profile.
function Save-ProfileBackup {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ProfilePath
    )

    if (-not (Test-Path -Path $ProfilePath -PathType Leaf)) {
        return $null
    }

    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'

    $backupDirectory = Split-Path -Path $ProfilePath -Parent
    $backupName = "oldprofile-$timestamp.ps1"
    $backupPath = Join-Path -Path $backupDirectory -ChildPath $backupName

    Copy-Item -Path $ProfilePath -Destination $backupPath -ErrorAction Stop

    return $backupPath
}


# Download and install the PowerShell profile.
function Install-Profile {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$SourceUri,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ProfilePath
    )

    $profileDirectory = Split-Path -Path $ProfilePath -Parent

    if ([string]::IsNullOrWhiteSpace($profileDirectory)) {
        throw "Unable to resolve the profile directory from: $ProfilePath"
    }

    if (-not (Test-Path -Path $profileDirectory -PathType Container)) {
        New-Item -Path $profileDirectory -ItemType Directory -Force -ErrorAction Stop |
            Out-Null
    }

    # Use a unique temporary file in the destination directory.
    # This keeps the final move on the same filesystem.
    $tempProfileName = ".Microsoft.PowerShell_profile-$([guid]::NewGuid().ToString('N')).download.ps1"
    $tempProfile = Join-Path -Path $profileDirectory -ChildPath $tempProfileName

    try {
        # Download and validate the remote profile before modifying the existing one.
        Save-UriToFile -Uri $SourceUri -OutFile $tempProfile

        # Preserve the existing profile before replacing it.
        $backupPath = Save-ProfileBackup -ProfilePath $ProfilePath

        # Replace the profile with the downloaded file.
        Move-Item -Path $tempProfile -Destination $ProfilePath -Force -ErrorAction Stop

        Write-Host "PowerShell profile installed to [$ProfilePath]." -ForegroundColor Green

        if ($backupPath) {
            Write-Host "Previous profile backed up to [$backupPath]." -ForegroundColor Cyan
        }
    }
    catch {
        throw "Profile installation failed: $_"
    }
    finally {
        if (Test-Path -Path $tempProfile -PathType Leaf) {
            Remove-Item -Path $tempProfile -Force -ErrorAction SilentlyContinue
        }
    }
}


# ============================================================================
# 5. WINGET PACKAGE MANAGEMENT
# ============================================================================

# Install a package using WinGet.
function Install-WinGetPackage {
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Id,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    if (-not (Test-Command -Name 'winget')) {
        Write-Warning "WinGet was not found. Skipping $Name."
        return $false
    }

    try {
        & winget install `
            --id $Id `
            --exact `
            --source winget `
            --accept-source-agreements `
            --accept-package-agreements `
            --silent

        # Native command failures do not always generate PowerShell exceptions.
        $exitCode = $LASTEXITCODE

        if ($exitCode -ne 0) {
            Write-Warning "WinGet failed to install $Name. Exit code: $exitCode"
            return $false
        }

        Write-Host "$Name installed successfully." -ForegroundColor Green
        return $true
    }
    catch {
        Write-Warning "Failed to install $Name. Error: $_"
        return $false
    }
}


# ============================================================================
# 6. DEVELOPER TOOL DEFINITIONS
# ============================================================================

# Tool metadata:
# Name - Display name
# Cmd  - Executable command used for availability checks
# Id   - WinGet package identifier

$Tools = @(
    @{ Name = 'gsudo';       Cmd = 'gsudo';    Id = 'gerardog.gsudo' },
    @{ Name = 'git';         Cmd = 'git';      Id = 'Git.Git' },
    @{ Name = 'lazygit';     Cmd = 'lazygit';  Id = 'JesseDuffield.lazygit' },
    @{ Name = 'Wget2';       Cmd = 'wget2';    Id = 'GNU.Wget2' },
    @{ Name = 'curl';        Cmd = 'curl';     Id = 'cURL.cURL' },
    @{ Name = 'tar';         Cmd = 'tar';      Id = 'GnuWin32.Tar' },
    @{ Name = 'GnuWin32';    Cmd = 'unzip';    Id = 'GnuWin32.UnZip' },
    @{ Name = 'fzf';         Cmd = 'fzf';      Id = 'junegunn.fzf' },
    @{ Name = 'bat';         Cmd = 'bat';      Id = 'sharkdp.bat' },
    @{ Name = 'fd';          Cmd = 'fd';       Id = 'sharkdp.fd' },
    @{ Name = 'rg';          Cmd = 'rg';       Id = 'BurntSushi.ripgrep.MSVC' },
    @{ Name = 'delta';       Cmd = 'delta';    Id = 'dandavison.delta' },
    @{ Name = 'eza';         Cmd = 'eza';      Id = 'eza-community.eza' },
    @{ Name = 'zoxide';      Cmd = 'zoxide';   Id = 'ajeetdsouza.zoxide' },
    @{ Name = 'starship';    Cmd = 'starship'; Id = 'Starship.Starship' }
)


# ============================================================================
# 7. DEVELOPER TOOL INSTALLATION
# ============================================================================

# Install configured developer tools using WinGet.
function Install-Tools {
    <#
    .SYNOPSIS
        Installs the configured developer tools.

    .DESCRIPTION
        Checks whether each executable is available.
        Skips tools that are already installed.
        Uses Install-WinGetPackage for installation and exit-code handling.
    #>

    if (-not (Test-Command -Name 'winget')) {
        Write-Warning 'WinGet is unavailable. Developer tool installation will be skipped.'
        return
    }

    Write-Host "`nInstalling developer tools..." -ForegroundColor Cyan

    foreach ($Tool in $Tools) {
        if (Test-Command -Name $Tool.Cmd) {
            Write-Host "$($Tool.Name) is already installed." -ForegroundColor Green
            continue
        }

        Write-Host "Installing $($Tool.Name)..." -ForegroundColor Yellow

        $null = Install-WinGetPackage -Id $Tool.Id -Name $Tool.Name
    }

    Write-Host 'Developer tool installation process completed.' -ForegroundColor Cyan
}


# ============================================================================
# 8. POWERSHELL MODULE INSTALLATION
# ============================================================================

# Install Terminal-Icons from PowerShell Gallery.
function Install-TerminalIconsModule {
    try {
        Install-Module -Name Terminal-Icons `
            -Repository PSGallery `
            -Scope CurrentUser `
            -Force `
            -SkipPublisherCheck `
            -ErrorAction Stop

        Write-Host 'Terminal-Icons module installed successfully.' -ForegroundColor Green

        return $true
    }
    catch {
        Write-Warning "Failed to install Terminal-Icons. Error: $_"
        return $false
    }
}


# ============================================================================
# 9. SYSTEM CONFIGURATION
# ============================================================================

# Configure the machine-wide PowerShell telemetry preference.
function Set-PowerShellTelemetryPreference {
    try {
        [Environment]::SetEnvironmentVariable(
            'POWERSHELL_TELEMETRY_OPTOUT',
            '1',
            [EnvironmentVariableTarget]::Machine
        )

        Write-Host 'PowerShell telemetry opt-out configured.' -ForegroundColor Green
        return $true
    }
    catch {
        Write-Warning "Unable to set PowerShell telemetry opt-out. Error: $_"
        return $false
    }
}


# ============================================================================
# 10. SETUP VALIDATION
# ============================================================================

# Ensure the script is running on Windows.
if (-not $IsWindows -and $PSVersionTable.PSEdition -eq 'Core') {
    Write-Warning 'This setup script supports Windows only.'
    return
}

# Verify administrator privileges.
if (-not (Test-IsAdministrator)) {
    Write-Warning 'Please run this script as an Administrator.'
    return
}

# Verify internet connectivity.
if (-not (Test-InternetConnection)) {
    return
}


# ============================================================================
# 11. MAIN INSTALLATION
# ============================================================================

try {
    # Apply system configuration.
    $null = Set-PowerShellTelemetryPreference

    # Resolve the current user's PowerShell profile path.
    $profilePath = $PROFILE.CurrentUserCurrentHost

    # Install the PowerShell profile.
    Install-Profile -SourceUri $profileSourceUri -ProfilePath $profilePath

    # Install configured developer tools.
    Install-Tools

    # Install the Terminal-Icons module.
    $null = Install-TerminalIconsModule
}
catch {
    Write-Error "Setup failed: $_"
    return
}


# ============================================================================
# 12. COMPLETION
# ============================================================================

Write-Host "`nSetup completed. Restart PowerShell to load the profile." -ForegroundColor Green

# ============================================================================
