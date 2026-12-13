#Requires -Version 7.0

<#
.SYNOPSIS
    Installs or updates official Nerd Fonts for the current Windows user.

.DESCRIPTION
    Downloads selected font-family archives from the official Nerd Fonts
    GitHub release, verifies each archive against the release SHA-256 manifest,
    extracts only patched Nerd Font TTF/OTF files, and installs them for the
    current Windows user.

    Supported families:
      - Hack
      - FiraCode
      - JetBrainsMono
      - CodeNewRoman
      - Meslo

    Supported aliases:
      - Code Pro    -> CodeNewRoman
      - MesloLGS NF -> Meslo

    The installer uses the per-user font directory and HKCU font registry.
    Existing fonts that Windows has locked can be scheduled for replacement
    at the next restart when the script is run with administrator privileges.

.PARAMETER Fonts
    Nerd Font families or supported aliases. Defaults to all configured
    families.

.PARAMETER Force
    Re-download and reinstall selected families, including files that are
    already identical to the installed versions.

.PARAMETER DownloadAttempts
    Number of attempts for each release download. Defaults to 3.

.PARAMETER DownloadTimeoutSeconds
    Timeout for each HTTP request. Defaults to 120 seconds.

.NOTES
    Requires Windows, PowerShell 7+, and internet access.
    Administrator privileges are not required for normal per-user installs.
    Administrator privileges are required for delayed replacement at reboot.

    The script verifies archives against the official release SHA-256.txt.
    It does not guarantee success when Windows denies access, the network is
    unavailable, or the release assets are unavailable or invalid.

    Official project:
      https://github.com/ryanoasis/nerd-fonts
    Official releases:
      https://github.com/ryanoasis/nerd-fonts/releases
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$Fonts = @(
        'Hack',
        'FiraCode',
        'JetBrainsMono',
        'CodeNewRoman',
        'Meslo'
    ),

    [Parameter()]
    [switch]$Force,

    [Parameter()]
    [ValidateRange(1, 10)]
    [int]$DownloadAttempts = 3,

    [Parameter()]
    [ValidateRange(10, 600)]
    [int]$DownloadTimeoutSeconds = 120
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================================
# 1. PLATFORM VALIDATION AND CONFIGURATION
# ============================================================================

if (-not $IsWindows) {
    throw 'This installer supports Windows only.'
}

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
    throw 'LOCALAPPDATA is not defined for the current user.'
}

$NerdFontsReleaseBaseUrl = 'https://github.com/ryanoasis/nerd-fonts/releases/latest/download'
$FontInstallDirectory = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$FontRegistryPath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$TemporaryDirectory = Join-Path ([System.IO.Path]::GetTempPath()) "nerd-fonts-$([guid]::NewGuid().ToString('N'))"
$ChecksumManifestPath = Join-Path $TemporaryDirectory 'SHA-256.txt'

# The filename convention used by current Nerd Fonts releases is:
#   <PatchedName>NerdFont-<Style>.ttf
#   <PatchedName>NerdFontMono-<Style>.ttf
#   <PatchedName>NerdFontPropo-<Style>.ttf
$NerdFontFilePattern = '(?i)NerdFont(?:Mono|Propo)?-[^\\/]+\.(?:ttf|otf)$'

# Hashtable keys are case-insensitive by default in PowerShell.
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

$script:NativeMethodsType = $null
$script:ChecksumManifest = @()

# ============================================================================
# 2. SELECTED FONT NORMALIZATION
# ============================================================================

$SelectedFonts = [System.Collections.Generic.List[string]]::new()

foreach ($Font in $Fonts) {
    if ([string]::IsNullOrWhiteSpace($Font)) {
        continue
    }

    $RequestedName = $Font.Trim()

    if (-not $FontAssetMap.ContainsKey($RequestedName)) {
        $AvailableNames = @($FontAssetMap.Keys | Sort-Object -Unique) -join ', '
        throw "Unsupported Nerd Font family '$RequestedName'. Supported names and aliases: $AvailableNames"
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
# 3. GENERAL HELPERS
# ============================================================================

function Test-IsAdministrator {
    [CmdletBinding()]
    param()

    try {
        $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $Principal = [Security.Principal.WindowsPrincipal]::new($Identity)

        return $Principal.IsInRole(
            [Security.Principal.WindowsBuiltInRole]::Administrator
        )
    }
    catch {
        return $false
    }
}

function Test-NerdFontInstallDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $ProbeName = '.nerd-fonts-write-test-{0}.tmp' -f [guid]::NewGuid().ToString('N')
    $ProbePath = Join-Path $Path $ProbeName

    try {
        $ProbeStream = [System.IO.File]::Open(
            $ProbePath,
            [System.IO.FileMode]::CreateNew,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::None
        )
        $ProbeStream.Dispose()
    }
    finally {
        if (Test-Path -LiteralPath $ProbePath -PathType Leaf) {
            Remove-Item -LiteralPath $ProbePath -Force -ErrorAction SilentlyContinue
        }
    }
}

function Get-NativeMethodsType {
    [CmdletBinding()]
    param()

    if ($null -ne $script:NativeMethodsType) {
        return $script:NativeMethodsType
    }

    # Compile native methods only when a Windows API is needed.
    # A unique class name avoids collisions when this script is run more than
    # once in the same PowerShell process.
    $ClassName = "NativeMethods_$([guid]::NewGuid().ToString('N'))"

    $NativeSource = @"
using System;
using System.Runtime.InteropServices;

namespace NerdFontsInstaller
{
    public static class $ClassName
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
            string sourceFileName,
            string destinationFileName,
            uint flags,
            out int errorCode
        )
        {
            bool success = MoveFileExNative(
                sourceFileName,
                destinationFileName,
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

    $CompiledTypes = @(Add-Type -TypeDefinition $NativeSource -PassThru -ErrorAction Stop)

    if ($CompiledTypes.Count -eq 0) {
        throw 'The Windows native helper type could not be compiled.'
    }

    $script:NativeMethodsType = $CompiledTypes[0]
    return $script:NativeMethodsType
}

function Invoke-NerdFontsDownload {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [uri]$Uri,

        [Parameter(Mandatory)]
        [string]$OutFile,

        [Parameter()]
        [string]$ExpectedSha256,

        [Parameter()]
        [switch]$ValidateZip
    )

    for ($Attempt = 1; $Attempt -le $DownloadAttempts; $Attempt++) {
        try {
            if (Test-Path -LiteralPath $OutFile) {
                Remove-Item -LiteralPath $OutFile -Force -ErrorAction Stop
            }

            Invoke-WebRequest `
                -Uri $Uri `
                -OutFile $OutFile `
                -UserAgent 'NerdFontsInstaller-PowerShell/2.0' `
                -TimeoutSec $DownloadTimeoutSeconds `
                -MaximumRedirection 10 `
                -ErrorAction Stop | Out-Null

            if (-not (Test-Path -LiteralPath $OutFile -PathType Leaf)) {
                throw 'The download did not create an output file.'
            }

            $DownloadedFile = Get-Item -LiteralPath $OutFile -ErrorAction Stop
            if ($DownloadedFile.Length -le 0) {
                throw 'The downloaded file is empty.'
            }

            if (-not [string]::IsNullOrWhiteSpace($ExpectedSha256)) {
                $ActualSha256 = (Get-FileHash -LiteralPath $OutFile -Algorithm SHA256).Hash
                if ($ActualSha256 -ine $ExpectedSha256) {
                    throw "SHA-256 mismatch. Expected $ExpectedSha256; received $ActualSha256."
                }
            }

            if ($ValidateZip) {
                $Archive = [System.IO.Compression.ZipFile]::OpenRead($OutFile)
                try {
                    if ($Archive.Entries.Count -eq 0) {
                        throw 'The downloaded ZIP archive contains no entries.'
                    }
                }
                finally {
                    $Archive.Dispose()
                }
            }

            return
        }
        catch {
            $DownloadError = $_.Exception.Message

            if (Test-Path -LiteralPath $OutFile) {
                Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue
            }

            if ($Attempt -ge $DownloadAttempts) {
                throw "Download failed after $DownloadAttempts attempt(s): $Uri. $DownloadError"
            }

            $DelaySeconds = [Math]::Min(2 * $Attempt, 8)
            Write-Warning "Download attempt $Attempt/$DownloadAttempts failed: $DownloadError Retrying in $DelaySeconds second(s)."
            Start-Sleep -Seconds $DelaySeconds
        }
    }
}

function Get-NerdFontAssetChecksum {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AssetName
    )

    $ArchiveName = "$AssetName.zip"
    $FoundHashes = [System.Collections.Generic.List[string]]::new()

    foreach ($Line in $script:ChecksumManifest) {
        if ($Line -match [regex]::Escape($ArchiveName)) {
            $HashMatch = [regex]::Match(
                $Line,
                '(?i)(?<![A-F0-9])[A-F0-9]{64}(?![A-F0-9])'
            )

            if ($HashMatch.Success) {
                $FoundHashes.Add($HashMatch.Value.ToUpperInvariant())
            }
        }
    }

    $UniqueHashes = @($FoundHashes | Sort-Object -Unique)

    if ($UniqueHashes.Count -eq 0) {
        throw "The official SHA-256 manifest does not contain a checksum for $ArchiveName."
    }

    if ($UniqueHashes.Count -gt 1) {
        throw "The official SHA-256 manifest contains conflicting checksums for $ArchiveName."
    }

    return $UniqueHashes[0]
}

# ============================================================================
# 4. SAFE EXTRACTION OF NERD FONT FILES
# ============================================================================

function Expand-NerdFontArchive {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ArchivePath,

        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    New-Item -ItemType Directory -Path $DestinationPath -Force -ErrorAction Stop | Out-Null

    $Archive = [System.IO.Compression.ZipFile]::OpenRead($ArchivePath)
    $ExtractedFiles = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    $SeenNames = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )

    try {
        foreach ($Entry in $Archive.Entries) {
            # Directory entries have an empty Name. Ignore non-font assets.
            if ([string]::IsNullOrWhiteSpace($Entry.Name)) {
                continue
            }

            if ($Entry.Name -notmatch $NerdFontFilePattern) {
                continue
            }

            # Files are flattened into the private extraction directory. Reject
            # unsafe paths and duplicate leaf names before writing anything.
            if (
                [System.IO.Path]::IsPathRooted($Entry.FullName) -or
                $Entry.FullName -match '(^|[\\/])\.\.([\\/]|$)' -or
                $Entry.Name -ne [System.IO.Path]::GetFileName($Entry.FullName)
            ) {
                throw "Unsafe font entry path in archive: $($Entry.FullName)"
            }

            if (-not $SeenNames.Add($Entry.Name)) {
                throw "Duplicate font filename in archive: $($Entry.Name)"
            }

            if ($Entry.Length -le 0) {
                throw "Font entry is empty: $($Entry.FullName)"
            }

            $OutputPath = Join-Path $DestinationPath $Entry.Name
            $ResolvedOutputPath = [System.IO.Path]::GetFullPath($OutputPath)
            $ResolvedRootPath = [System.IO.Path]::GetFullPath($DestinationPath).TrimEnd('\') + '\'

            if (-not $ResolvedOutputPath.StartsWith(
                $ResolvedRootPath,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                throw "The archive entry resolves outside the extraction directory: $($Entry.FullName)"
            }

            $InputStream = $Entry.Open()
            try {
                $OutputStream = [System.IO.File]::Open(
                    $OutputPath,
                    [System.IO.FileMode]::CreateNew,
                    [System.IO.FileAccess]::Write,
                    [System.IO.FileShare]::None
                )

                try {
                    $InputStream.CopyTo($OutputStream)
                }
                finally {
                    $OutputStream.Dispose()
                }
            }
            finally {
                $InputStream.Dispose()
            }

            $ExtractedFile = Get-Item -LiteralPath $OutputPath -ErrorAction Stop
            if ($ExtractedFile.Length -ne $Entry.Length) {
                throw "Extracted file size does not match the archive entry: $($Entry.Name)"
            }

            $ExtractedFiles.Add($ExtractedFile)
        }
    }
    finally {
        $Archive.Dispose()
    }

    if ($ExtractedFiles.Count -eq 0) {
        throw "No matching Nerd Font TTF/OTF files were found in $([System.IO.Path]::GetFileName($ArchivePath)). The release naming convention may have changed."
    }

    return $ExtractedFiles.ToArray()
}

# ============================================================================
# 5. REGISTRY AND FONT INSTALLATION
# ============================================================================

function Register-NerdFont {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$FontPath
    )

    if (-not (Test-Path -LiteralPath $FontPath -PathType Leaf)) {
        throw "Cannot register a font that does not exist: $FontPath"
    }

    $FontItem = Get-Item -LiteralPath $FontPath -ErrorAction Stop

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
        -ErrorAction Stop | Out-Null
}

function Install-NerdFontFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.IO.FileInfo]$FontFile,

        [Parameter()]
        [switch]$Force
    )

    $DestinationPath = Join-Path $FontInstallDirectory $FontFile.Name
    $DestinationExists = Test-Path -LiteralPath $DestinationPath

    if ($DestinationExists -and -not (Test-Path -LiteralPath $DestinationPath -PathType Leaf)) {
        throw "The font destination exists but is not a file: $DestinationPath"
    }

    # Skip an identical file unless -Force was explicitly requested. Always
    # repair its registry value so interrupted previous runs are recoverable.
    if ($DestinationExists -and -not $Force) {
        $ExistingHash = (Get-FileHash -LiteralPath $DestinationPath -Algorithm SHA256).Hash
        $SourceHash = (Get-FileHash -LiteralPath $FontFile.FullName -Algorithm SHA256).Hash

        if ($ExistingHash -eq $SourceHash) {
            Register-NerdFont -FontPath $DestinationPath
            return 'Skipped'
        }
    }

    # Stage on the same volume and in the same directory as the final file.
    # This avoids cross-volume moves and keeps the final replacement atomic.
    $StagedName = '.{0}.{1}.pending' -f $FontFile.Name, [guid]::NewGuid().ToString('N')
    $StagedPath = Join-Path $FontInstallDirectory $StagedName

    $KeepStagedFile = $false
    $PendingReplacement = $false

    try {
        Copy-Item `
            -LiteralPath $FontFile.FullName `
            -Destination $StagedPath `
            -ErrorAction Stop

        $StagedItem = Get-Item -LiteralPath $StagedPath -ErrorAction Stop
        if ($StagedItem.Length -ne $FontFile.Length) {
            throw "Staged font size does not match the source: $($FontFile.Name)"
        }

        try {
            if ($DestinationExists) {
                [System.IO.File]::Move($StagedPath, $DestinationPath, $true)
            }
            else {
                [System.IO.File]::Move($StagedPath, $DestinationPath)
            }
        }
        catch {
            $ImmediateError = $_.Exception.Message

            if (-not $DestinationExists) {
                throw "Unable to install $($FontFile.Name): $ImmediateError"
            }

            if (-not (Test-IsAdministrator)) {
                throw @"
Windows could not replace the existing font because it may be in use.

Font: $($FontFile.Name)
Immediate replacement error: $ImmediateError

Close applications that use this font and retry. If Windows still locks the
font, run PowerShell as administrator using the same Windows account to
schedule replacement at the next restart.
"@
            }

            # MOVEFILE_REPLACE_EXISTING (0x1) | MOVEFILE_DELAY_UNTIL_REBOOT (0x4)
            $MoveFlags = [uint32](0x1 -bor 0x4)
            $NativeType = Get-NativeMethodsType
            $ScheduleMethod = $NativeType.GetMethod('ScheduleFileReplacement')

            if ($null -eq $ScheduleMethod) {
                throw 'The native delayed-replacement method is unavailable.'
            }

            $NativeArguments = [object[]]::new(4)
            $NativeArguments[0] = $StagedPath
            $NativeArguments[1] = $DestinationPath
            $NativeArguments[2] = $MoveFlags
            $NativeArguments[3] = 0

            $Scheduled = [bool]$ScheduleMethod.Invoke($null, $NativeArguments)

            if (-not $Scheduled) {
                $Win32Error = [int]$NativeArguments[3]
                $SystemMessage = ([ComponentModel.Win32Exception]::new($Win32Error)).Message

                throw @"
Unable to replace or schedule the font file.

Font: $($FontFile.Name)
Immediate replacement error: $ImmediateError
Windows scheduling error ($Win32Error): $SystemMessage
"@
            }

            # Windows must retain the staged file until it processes the rename.
            $PendingReplacement = $true
            $KeepStagedFile = $true
        }

        # The registry always points to the final path, never the staged file.
        Register-NerdFont -FontPath $DestinationPath

        if ($PendingReplacement) {
            Write-Host "Scheduled for replacement after restart: $($FontFile.Name)" -ForegroundColor Yellow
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
        if (
            -not $KeepStagedFile -and
            (Test-Path -LiteralPath $StagedPath -PathType Leaf)
        ) {
            Remove-Item -LiteralPath $StagedPath -Force -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================================
# 6. INSTALL ONE FONT FAMILY
# ============================================================================

function Install-NerdFontFamily {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AssetName
    )

    Write-Host ''
    Write-Host "Installing Nerd Font family: $AssetName" -ForegroundColor Cyan

    $ArchiveName = "$AssetName.zip"
    $ArchivePath = Join-Path $TemporaryDirectory $ArchiveName
    $ExtractPath = Join-Path $TemporaryDirectory $AssetName

    try {
        $ExpectedSha256 = Get-NerdFontAssetChecksum -AssetName $AssetName
        $DownloadUri = [uri]"$NerdFontsReleaseBaseUrl/$ArchiveName"

        Write-Host "Downloading: $DownloadUri" -ForegroundColor DarkGray

        Invoke-NerdFontsDownload `
            -Uri $DownloadUri `
            -OutFile $ArchivePath `
            -ExpectedSha256 $ExpectedSha256 `
            -ValidateZip

        $FontFiles = @(
            Expand-NerdFontArchive `
                -ArchivePath $ArchivePath `
                -DestinationPath $ExtractPath
        )

        Write-Host "Matching patched font files: $($FontFiles.Count)" -ForegroundColor DarkGray

        $Counts = @{
            Installed = 0
            Updated   = 0
            Skipped   = 0
            Pending   = 0
            Failed    = 0
        }

        $FailureDetails = [System.Collections.Generic.List[string]]::new()

        foreach ($FontFile in $FontFiles) {
            try {
                $InstallResult = Install-NerdFontFile -FontFile $FontFile -Force:$Force

                switch ($InstallResult) {
                    'Installed' { $Counts.Installed++ }
                    'Updated'   { $Counts.Updated++ }
                    'Skipped'   { $Counts.Skipped++ }
                    'Pending'   { $Counts.Pending++ }
                    default     { throw "Unexpected installation result: $InstallResult" }
                }
            }
            catch {
                $Counts.Failed++
                $FailureDetails.Add("$($FontFile.Name): $($_.Exception.Message)")
                Write-Warning "Failed to install $($FontFile.Name): $($_.Exception.Message)"
            }
        }

        [PSCustomObject]@{
            Family         = $AssetName
            Installed      = $Counts.Installed
            Updated        = $Counts.Updated
            Skipped        = $Counts.Skipped
            Pending        = $Counts.Pending
            Failed         = $Counts.Failed
            FailureDetails = $FailureDetails.ToArray()
        }
    }
    finally {
        # Release space after each family. Pending-reboot files are staged in
        # the permanent font directory, not in this temporary workspace.
        foreach ($TemporaryPath in @($ArchivePath, $ExtractPath)) {
            if (Test-Path -LiteralPath $TemporaryPath) {
                Remove-Item `
                    -LiteralPath $TemporaryPath `
                    -Recurse `
                    -Force `
                    -ErrorAction SilentlyContinue
            }
        }
    }
}

# ============================================================================
# 7. WINDOWS FONT CHANGE NOTIFICATION
# ============================================================================

function Send-NerdFontChangeNotification {
    [CmdletBinding()]
    param()

    try {
        $NativeType = Get-NativeMethodsType
        $NotifyMethod = $NativeType.GetMethod('NotifyFontChange')

        if ($null -eq $NotifyMethod) {
            Write-Warning 'The Windows font-change notification method is unavailable.'
            return
        }

        $NotifyResult = [bool]$NotifyMethod.Invoke(
            $null,
            [object[]]@([uint32]5000)
        )

        if (-not $NotifyResult) {
            Write-Warning 'Windows did not acknowledge the font-change notification. Restart affected applications to refresh their font lists.'
        }
    }
    catch {
        Write-Warning "Unable to broadcast the Windows font-change notification: $($_.Exception.Message)"
    }
}

# ============================================================================
# 8. MAIN INSTALLATION
# ============================================================================

$OriginalProgressPreference = $ProgressPreference
$FailedFamilies = [System.Collections.Generic.List[string]]::new()
$FailureDetails = [System.Collections.Generic.List[string]]::new()

$Totals = @{
    Installed = 0
    Updated   = 0
    Skipped   = 0
    Pending   = 0
    Failed    = 0
}

try {
    $ProgressPreference = 'SilentlyContinue'

    Add-Type -AssemblyName System.IO.Compression -ErrorAction Stop
    Add-Type -AssemblyName System.IO.Compression.ZipFile -ErrorAction Stop

    New-Item -ItemType Directory -Path $FontInstallDirectory -Force -ErrorAction Stop | Out-Null
    New-Item -Path $FontRegistryPath -Force -ErrorAction Stop | Out-Null
    New-Item -ItemType Directory -Path $TemporaryDirectory -Force -ErrorAction Stop | Out-Null
    Test-NerdFontInstallDirectory -Path $FontInstallDirectory

    Write-Host ''
    Write-Host 'Nerd Fonts installation started.' -ForegroundColor Cyan
    Write-Host "Selected families: $($SelectedFonts -join ', ')"
    Write-Host "Installation directory: $FontInstallDirectory"
    Write-Host "Registry path: $FontRegistryPath"

    if ($Force) {
        Write-Host 'Force mode enabled: identical fonts will also be reinstalled.' -ForegroundColor Yellow
    }

    # Retrieve the manifest once, then verify every selected archive against it.
    $ChecksumUri = [uri]"$NerdFontsReleaseBaseUrl/SHA-256.txt"
    Write-Host 'Downloading official release checksum manifest...' -ForegroundColor Cyan

    Invoke-NerdFontsDownload `
        -Uri $ChecksumUri `
        -OutFile $ChecksumManifestPath

    $script:ChecksumManifest = @(
        Get-Content -LiteralPath $ChecksumManifestPath -ErrorAction Stop
    )

    if ($script:ChecksumManifest.Count -eq 0) {
        throw 'The official SHA-256 manifest is empty.'
    }

    foreach ($Font in $SelectedFonts) {
        try {
            $FamilyResult = Install-NerdFontFamily -AssetName $Font

            foreach ($Status in @('Installed', 'Updated', 'Skipped', 'Pending', 'Failed')) {
                $Totals[$Status] += [int]$FamilyResult.$Status
            }

            if ($FamilyResult.Failed -gt 0) {
                $FailedFamilies.Add($Font)
                foreach ($Detail in $FamilyResult.FailureDetails) {
                    $FailureDetails.Add("$Font - $Detail")
                }
            }
        }
        catch {
            $Totals.Failed++
            $FailedFamilies.Add($Font)
            $FailureDetails.Add("$Font - $($_.Exception.Message)")
            Write-Warning "Failed to process font family '$Font': $($_.Exception.Message)"
        }
    }

    if (($Totals.Installed + $Totals.Updated) -gt 0) {
        Send-NerdFontChangeNotification
    }

    Write-Host ''
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Host 'NERD FONTS INSTALLATION SUMMARY' -ForegroundColor Cyan
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Host "Newly installed: $($Totals.Installed)"
    Write-Host "Updated:         $($Totals.Updated)"
    Write-Host "Already current: $($Totals.Skipped)"
    Write-Host "Pending restart: $($Totals.Pending)"
    Write-Host "Failed files or families: $($Totals.Failed)"
    Write-Host "Font directory: $FontInstallDirectory"

    if ($Totals.Pending -gt 0) {
        Write-Host ''
        Write-Host "$($Totals.Pending) font file(s) are scheduled for replacement." -ForegroundColor Yellow
        Write-Host 'Restart Windows to complete those updates.' -ForegroundColor Yellow
    }

    if ($FailedFamilies.Count -gt 0) {
        Write-Host ''
        Write-Host 'Failed font families:' -ForegroundColor Red

        foreach ($FailedFamily in ($FailedFamilies | Select-Object -Unique)) {
            Write-Host "  - $FailedFamily" -ForegroundColor Red
        }

        Write-Host ''
        Write-Host 'Failure details:' -ForegroundColor Red
        foreach ($Detail in $FailureDetails) {
            Write-Host "  - $Detail" -ForegroundColor Red
        }

        throw "Nerd Fonts installation completed with failures in $($FailedFamilies.Count) font family/families."
    }

    Write-Host ''
    if ($Totals.Pending -gt 0) {
        Write-Host 'Nerd Fonts installation completed. Restart is required for pending replacements.' -ForegroundColor Yellow
    }
    else {
        Write-Host 'Nerd Fonts installation completed successfully.' -ForegroundColor Green
    }

    Write-Host 'Restart affected terminals and applications to use the installed fonts.'
}
finally {
    $ProgressPreference = $OriginalProgressPreference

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

