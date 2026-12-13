#Requires -Version 7.0

<#
.SYNOPSIS
    Installs or updates official Nerd Fonts for the current Windows user.

.DESCRIPTION
    Downloads official Nerd Fonts release archives and installs patched
    Nerd Font TTF/OTF files.

    Supported families:
      - Hack
      - FiraCode
      - JetBrainsMono
      - CodeNewRoman
      - Meslo

    Supported aliases:
      - Code Pro    -> CodeNewRoman
      - MesloLGS NF -> Meslo

    Only files matching the Nerd Font naming convention are installed.

    Existing fonts locked by Windows are scheduled for replacement at the
    next system restart when the script runs with administrator privileges.

    Installation directory:
      $env:LOCALAPPDATA\Microsoft\Windows\Fonts

    Registry:
      HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts

.PARAMETER Fonts
    Nerd Font families or supported aliases.

.PARAMETER Force
    Re-download and reinstall selected families, including fonts that
    are already up to date.

.NOTES
    Requires Windows, PowerShell 7+, and internet access.

    Administrator privileges are required only when a locked font must
    be scheduled for replacement at the next restart.

    Official releases:
      https://github.com/ryanoasis/nerd-fonts/releases
#>

[CmdletBinding()]
param(
    [string[]]$Fonts = @(
        'Hack',
        'FiraCode',
        'JetBrainsMono',
        'CodeNewRoman',
        'Meslo'
    ),

    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'


# ============================================================================
# 1. CONFIGURATION
# ============================================================================

$NerdFontsReleaseUrl = (
    'https://github.com/ryanoasis/nerd-fonts/releases/latest/download'
)

$FontInstallDirectory = Join-Path `
    $env:LOCALAPPDATA `
    'Microsoft\Windows\Fonts'

$FontRegistryPath = (
    'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
)

$TemporaryDirectory = Join-Path `
    ([System.IO.Path]::GetTempPath()) `
    "nerd-fonts-install-$([guid]::NewGuid().ToString('N'))"

# Supported font families and aliases.
$FontAssetMap = @{
    'Hack'          = 'Hack'
    'FiraCode'      = 'FiraCode'
    'JetBrainsMono' = 'JetBrainsMono'
    'CodeNewRoman'  = 'CodeNewRoman'
    'Meslo'         = 'Meslo'

    # Supported aliases.
    'Code Pro'      = 'CodeNewRoman'
    'MesloLGS NF'   = 'Meslo'
}

# Official patched Nerd Font filename pattern.
$NerdFontFilePattern = (
    '(?i)NerdFont(?:Mono|Propo)?-[^\\\/]+\.(?:ttf|otf)$'
)


# ============================================================================
# 2. WINDOWS NATIVE METHODS
# ============================================================================

# Use a unique type name for every script invocation.
# This avoids conflicts with older Add-Type definitions already loaded
# in the current PowerShell session.

$NativeClassName = (
    "NativeMethods_$([guid]::NewGuid().ToString('N'))"
)

$NativeSource = @"
using System;
using System.Runtime.InteropServices;

namespace NerdFontsInstaller
{
    public static class $NativeClassName
    {
        [DllImport(
            "kernel32.dll",
            CharSet = CharSet.Unicode,
            SetLastError = true,
            EntryPoint = "MoveFileExW"
        )]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool MoveFileExNative(
            string existingFileName,
            string newFileName,
            uint flags
        );

        [DllImport(
            "user32.dll",
            SetLastError = true,
            EntryPoint = "SendMessageTimeoutW"
        )]
        private static extern IntPtr SendMessageTimeoutNative(
            IntPtr hWnd,
            uint message,
            UIntPtr wParam,
            IntPtr lParam,
            uint flags,
            uint timeout,
            out UIntPtr result
        );

        public static bool ScheduleFileReplacement(
            string existingFileName,
            string newFileName,
            uint flags,
            out int errorCode
        )
        {
            bool success = MoveFileExNative(
                existingFileName,
                newFileName,
                flags
            );

            errorCode = success ? 0 : Marshal.GetLastWin32Error();

            return success;
        }

        public static bool NotifyFontChange(uint timeout)
        {
            UIntPtr result;

            IntPtr sendResult = SendMessageTimeoutNative(
                new IntPtr(0xFFFF),
                0x001D,
                UIntPtr.Zero,
                IntPtr.Zero,
                0x0002,
                timeout,
                out result
            );

            return sendResult != IntPtr.Zero;
        }
    }
}
"@

# Compile and retain the exact type returned by Add-Type.
$script:NativeMethodsType = Add-Type `
    -TypeDefinition $NativeSource `
    -PassThru `
    -ErrorAction Stop


# ============================================================================
# 3. VALIDATION AND ENVIRONMENT HELPERS
# ============================================================================

# Verify that the script is running on Windows.
if (-not $IsWindows) {
    throw 'This script is intended for Windows.'
}

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
    throw 'LOCALAPPDATA is not defined.'
}

# Test whether the current PowerShell process is elevated.
function Test-IsAdministrator {
    try {
        $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()

        $Principal = [Security.Principal.WindowsPrincipal]::new(
            $Identity
        )

        return $Principal.IsInRole(
            [Security.Principal.WindowsBuiltInRole]::Administrator
        )
    }
    catch {
        return $false
    }
}


# ============================================================================
# 4. NORMALIZE SELECTED FONT FAMILIES
# ============================================================================

$SelectedFonts = [System.Collections.Generic.List[string]]::new()

foreach ($Font in $Fonts) {
    if ([string]::IsNullOrWhiteSpace($Font)) {
        continue
    }

    $RequestedName = $Font.Trim()

    if (-not $FontAssetMap.ContainsKey($RequestedName)) {
        $AvailableFonts = (
            $FontAssetMap.Keys |
            Sort-Object -Unique
        ) -join ', '

        throw @"
Unsupported Nerd Font family: '$RequestedName'

Supported names and aliases:
$AvailableFonts
"@
    }

    $AssetName = $FontAssetMap[$RequestedName]

    if (-not $SelectedFonts.Contains($AssetName)) {
        $SelectedFonts.Add($AssetName)
    }
}

if ($SelectedFonts.Count -eq 0) {
    throw 'No valid Nerd Font families were selected.'
}


# ============================================================================
# 5. DOWNLOAD AND EXTRACTION HELPERS
# ============================================================================

# Download an official Nerd Font release archive.
function Save-NerdFontArchive {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AssetName,

        [Parameter(Mandatory)]
        [string]$OutFile
    )

    $DownloadUrl = "$NerdFontsReleaseUrl/$AssetName.zip"

    Write-Host 'Downloading official release:' -ForegroundColor Cyan
    Write-Host $DownloadUrl -ForegroundColor DarkGray

    Invoke-WebRequest `
        -Uri $DownloadUrl `
        -OutFile $OutFile `
        -UserAgent 'NerdFontsInstaller-PowerShell' `
        -ErrorAction Stop

    if (-not (Test-Path -LiteralPath $OutFile -PathType Leaf)) {
        throw "Download failed: $AssetName.zip was not created."
    }

    $ArchiveItem = Get-Item -LiteralPath $OutFile

    if ($ArchiveItem.Length -eq 0) {
        throw "Downloaded archive is empty: $AssetName.zip"
    }
}


# Extract the downloaded release archive.
function Expand-NerdFontArchive {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ArchivePath,

        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    New-Item `
        -ItemType Directory `
        -Path $DestinationPath `
        -Force |
        Out-Null

    Expand-Archive `
        -LiteralPath $ArchivePath `
        -DestinationPath $DestinationPath `
        -Force `
        -ErrorAction Stop
}


# ============================================================================
# 6. FONT REGISTRATION
# ============================================================================

# Register a font for the current Windows user.
function Register-NerdFont {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$FontPath
    )

    $FontItem = Get-Item -LiteralPath $FontPath

    $RegistryName = if ($FontItem.Extension -ieq '.otf') {
        "$($FontItem.BaseName) (OpenType)"
    }
    else {
        "$($FontItem.BaseName) (TrueType)"
    }

    New-ItemProperty `
        -Path $FontRegistryPath `
        -Name $RegistryName `
        -Value $FontItem.FullName `
        -PropertyType String `
        -Force `
        -ErrorAction Stop |
        Out-Null
}


# ============================================================================
# 7. FONT FILE INSTALLATION AND UPDATE
# ============================================================================

# Install a font, update it, or schedule a locked file for replacement.
function Install-NerdFontFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.IO.FileInfo]$FontFile
    )

    $DestinationPath = Join-Path `
        $FontInstallDirectory `
        $FontFile.Name

    $DestinationExists = Test-Path `
        -LiteralPath $DestinationPath `
        -PathType Leaf

    # Skip identical files unless -Force was specified.
    if ($DestinationExists -and -not $Force) {
        $ExistingFile = Get-Item -LiteralPath $DestinationPath

        if ($ExistingFile.Length -eq $FontFile.Length) {
            $ExistingHash = (
                Get-FileHash `
                    -LiteralPath $DestinationPath `
                    -Algorithm SHA256
            ).Hash

            $SourceHash = (
                Get-FileHash `
                    -LiteralPath $FontFile.FullName `
                    -Algorithm SHA256
            ).Hash

            if ($ExistingHash -eq $SourceHash) {
                # Repair the registry entry if necessary.
                Register-NerdFont -FontPath $DestinationPath

                return 'Skipped'
            }
        }
    }

    # Stage the new file in the destination directory.
    # This keeps the staged file on the same volume as the final file.
    $StagedPath = Join-Path `
        $FontInstallDirectory `
        ".$($FontFile.Name).$([guid]::NewGuid().ToString('N')).pending"

    $PendingReplacement = $false

    try {
        Copy-Item `
            -LiteralPath $FontFile.FullName `
            -Destination $StagedPath `
            -ErrorAction Stop

        # Attempt an immediate replacement.
        try {
            if ($DestinationExists) {
                [System.IO.File]::Move(
                    $StagedPath,
                    $DestinationPath,
                    $true
                )
            }
            else {
                [System.IO.File]::Move(
                    $StagedPath,
                    $DestinationPath
                )
            }
        }
        catch {
            $ImmediateError = $_.Exception.Message

            if (-not $DestinationExists) {
                throw "Unable to install $($FontFile.Name): $ImmediateError"
            }

            # Windows requires an elevated administrator process to
            # schedule file replacement during the next system restart.
            if (-not (Test-IsAdministrator)) {
                throw @"
Unable to replace the existing font because Windows reports that it is in use.

Font: $($FontFile.Name)

Close applications using this font and try again.
Alternatively, run this script from an elevated PowerShell session to
schedule the replacement for the next system restart.

Windows error:
$ImmediateError
"@
            }

            # Schedule replacement during the next system restart.
            #
            # MOVEFILE_REPLACE_EXISTING = 0x1
            # MOVEFILE_DELAY_UNTIL_REBOOT = 0x4
            #
            # The staged file must remain available until Windows processes
            # the pending operation during startup.
            $MoveFlags = [uint32](0x1 -bor 0x4)

            $NativeArguments = [object[]]@(
                $StagedPath,
                $DestinationPath,
                $MoveFlags,
                0
            )

            $Scheduled = [bool](
                $script:NativeMethodsType.
                    GetMethod('ScheduleFileReplacement').
                    Invoke($null, $NativeArguments)
            )

            if (-not $Scheduled) {
                $Win32Error = [int]$NativeArguments[3]

                $ErrorMessage = (
                    [ComponentModel.Win32Exception]::new($Win32Error)
                ).Message

                throw @"
Unable to replace or schedule the font file.

Font: $($FontFile.Name)

Immediate replacement error:
$ImmediateError

Windows scheduling error:
$ErrorMessage
"@
            }

            $PendingReplacement = $true
        }

        # Register the final destination, not the staged filename.
        Register-NerdFont -FontPath $DestinationPath

        if ($PendingReplacement) {
            Write-Host (
                "Scheduled for replacement after restart: $($FontFile.Name)"
            ) -ForegroundColor Yellow

            return 'Pending'
        }

        if ($DestinationExists) {
            Write-Host "Updated: $($FontFile.Name)" -ForegroundColor Yellow
            return 'Updated'
        }

        Write-Host "Installed: $($FontFile.Name)" -ForegroundColor Green
        return 'Installed'
    }
    finally {
        # Do not remove a staged file that Windows has scheduled
        # to move during the next system restart.
        if (
            -not $PendingReplacement -and
            (Test-Path -LiteralPath $StagedPath -PathType Leaf)
        ) {
            Remove-Item `
                -LiteralPath $StagedPath `
                -Force `
                -ErrorAction SilentlyContinue
        }
    }
}


# ============================================================================
# 8. INSTALL ONE NERD FONT FAMILY
# ============================================================================

function Install-NerdFontFamily {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AssetName
    )

    Write-Host ''
    Write-Host "Installing Nerd Font: $AssetName" -ForegroundColor Cyan

    $ArchivePath = Join-Path `
        $TemporaryDirectory `
        "$AssetName.zip"

    $ExtractPath = Join-Path `
        $TemporaryDirectory `
        $AssetName

    # Download the official release.
    Save-NerdFontArchive `
        -AssetName $AssetName `
        -OutFile $ArchivePath

    # Extract the archive.
    Expand-NerdFontArchive `
        -ArchivePath $ArchivePath `
        -DestinationPath $ExtractPath

    # Select patched Nerd Font files only.
    $FontFiles = @(
        Get-ChildItem `
            -LiteralPath $ExtractPath `
            -Recurse `
            -File |
            Where-Object {
                $_.Name -match $NerdFontFilePattern
            }
    )

    if ($FontFiles.Count -eq 0) {
        throw @"
No matching Nerd Font TTF/OTF files were found in $AssetName.zip.

The archive may have changed its font naming convention.
No files were installed from this archive.
"@
    }

    Write-Host (
        'Matching font files found: {0}' -f $FontFiles.Count
    ) -ForegroundColor DarkGray

    $InstalledCount = 0
    $UpdatedCount = 0
    $SkippedCount = 0
    $PendingCount = 0
    $FailedCount = 0

    foreach ($FontFile in $FontFiles) {
        try {
            $InstallResult = Install-NerdFontFile -FontFile $FontFile

            switch ($InstallResult) {
                'Installed' { $InstalledCount++ }
                'Updated'   { $UpdatedCount++ }
                'Skipped'   { $SkippedCount++ }
                'Pending'   { $PendingCount++ }
                default {
                    throw "Unexpected installation result: $InstallResult"
                }
            }
        }
        catch {
            $FailedCount++

            Write-Warning (
                "Failed to install $($FontFile.Name): $_"
            )
        }
    }

    Write-Host ''
    Write-Host "$AssetName installation summary:" -ForegroundColor Cyan
    Write-Host "  Newly installed: $InstalledCount"
    Write-Host "  Updated:         $UpdatedCount"
    Write-Host "  Already current: $SkippedCount"
    Write-Host "  Pending restart: $PendingCount"
    Write-Host "  Failed:          $FailedCount"

    return [PSCustomObject]@{
        Family    = $AssetName
        Installed = $InstalledCount
        Updated   = $UpdatedCount
        Skipped   = $SkippedCount
        Pending   = $PendingCount
        Failed    = $FailedCount
    }
}


# ============================================================================
# 9. WINDOWS FONT CHANGE NOTIFICATION
# ============================================================================

function Send-NerdFontChangeNotification {
    [CmdletBinding()]
    param()

    $NativeArguments = [object[]]@(
        [uint32]5000
    )

    $SendResult = [bool](
        $script:NativeMethodsType.
            GetMethod('NotifyFontChange').
            Invoke($null, $NativeArguments)
    )

    if (-not $SendResult) {
        Write-Warning (
            'Windows font-change notification could not be delivered.'
        )
    }
}


# ============================================================================
# 10. MAIN INSTALLATION
# ============================================================================

$OriginalProgressPreference = $ProgressPreference

$FailedFonts = [System.Collections.Generic.List[string]]::new()

$Totals = @{
    Installed = 0
    Updated   = 0
    Skipped   = 0
    Pending   = 0
    Failed    = 0
}

try {
    $ProgressPreference = 'SilentlyContinue'

    # Prepare the per-user font installation directory.
    New-Item `
        -ItemType Directory `
        -Path $FontInstallDirectory `
        -Force |
        Out-Null

    # Prepare the current-user font registry key.
    if (-not (Test-Path -LiteralPath $FontRegistryPath)) {
        New-Item `
            -Path $FontRegistryPath `
            -Force |
            Out-Null
    }

    # Create an isolated temporary workspace.
    New-Item `
        -ItemType Directory `
        -Path $TemporaryDirectory `
        -Force |
        Out-Null

    Write-Host ''
    Write-Host 'Nerd Fonts installation started.' -ForegroundColor Cyan
    Write-Host "Selected families: $($SelectedFonts -join ', ')"
    Write-Host "Installation directory: $FontInstallDirectory"

    if ($Force) {
        Write-Host 'Force mode enabled: existing fonts will be reinstalled.' `
            -ForegroundColor Yellow
    }

    # Process each selected font family independently.
    foreach ($Font in $SelectedFonts) {
        try {
            $FamilyResult = Install-NerdFontFamily -AssetName $Font

            # Update counters explicitly.
            # Do not enumerate and modify the same hashtable.
            $Totals.Installed += $FamilyResult.Installed
            $Totals.Updated += $FamilyResult.Updated
            $Totals.Skipped += $FamilyResult.Skipped
            $Totals.Pending += $FamilyResult.Pending
            $Totals.Failed += $FamilyResult.Failed

            if ($FamilyResult.Failed -gt 0) {
                $FailedFonts.Add($Font)
            }
        }
        catch {
            $FailedFonts.Add($Font)

            Write-Host ''
            Write-Host "Failed to install $Font." -ForegroundColor Red
            Write-Warning $_.Exception.Message
        }
    }

    # Notify Windows about font changes made during this session.
    if (($Totals.Installed + $Totals.Updated) -gt 0) {
        Send-NerdFontChangeNotification
    }

    # Display the final installation summary.
    Write-Host ''
    Write-Host '============================================' -ForegroundColor Cyan
    Write-Host 'NERD FONTS INSTALLATION SUMMARY' -ForegroundColor Cyan
    Write-Host '============================================' -ForegroundColor Cyan

    Write-Host "Newly installed: $($Totals.Installed)"
    Write-Host "Updated:         $($Totals.Updated)"
    Write-Host "Already current: $($Totals.Skipped)"
    Write-Host "Pending restart: $($Totals.Pending)"
    Write-Host "Failed:          $($Totals.Failed)"

    Write-Host ''
    Write-Host "Font directory: $FontInstallDirectory"
    Write-Host "Registry path: $FontRegistryPath"

    if ($Totals.Pending -gt 0) {
        Write-Host ''
        Write-Host (
            "$($Totals.Pending) font file(s) are scheduled for replacement."
        ) -ForegroundColor Yellow

        Write-Host 'Restart Windows to complete those updates.' `
            -ForegroundColor Yellow
    }

    if ($FailedFonts.Count -gt 0) {
        Write-Host ''
        Write-Host 'Failed font families:' -ForegroundColor Red

        foreach ($FailedFont in $FailedFonts) {
            Write-Host "  - $FailedFont" -ForegroundColor Red
        }
    }

    if ($FailedFonts.Count -eq 0) {
        Write-Host ''

        if ($Totals.Pending -gt 0) {
            Write-Host 'Nerd Fonts installation completed with pending updates.' `
                -ForegroundColor Yellow
        }
        else {
            Write-Host 'Nerd Fonts installation completed successfully.' `
                -ForegroundColor Green
        }
    }
    else {
        throw (
            'Nerd Fonts installation finished with {0} failed family/families.' `
                -f $FailedFonts.Count
        )
    }

    Write-Host ''
    Write-Host 'Restart your terminal or application to use newly installed fonts.'
}
finally {
    # Restore the original PowerShell progress preference.
    $ProgressPreference = $OriginalProgressPreference

    # Remove temporary downloads and extracted archives.
    if (Test-Path -LiteralPath $TemporaryDirectory) {
        Remove-Item `
            -LiteralPath $TemporaryDirectory `
            -Recurse `
            -Force `
            -ErrorAction SilentlyContinue
    }
}

# ============================================================================
# END OF SCRIPT
# ============================================================================
