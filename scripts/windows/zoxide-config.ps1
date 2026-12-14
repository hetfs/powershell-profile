#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# PowerShell Zoxide Configuration
#
# Author: Fredaw Lomdo
# Repository: https://github.com/hetfs/powershell-profile
# Target: PowerShell 7.0+
#
# Responsibilities:
#   - Configure Zoxide PowerShell integration.
#   - Manage Zoxide helper commands.
#   - Preserve existing user-defined commands.
#   - Modify only the installer-managed profile section.
#   - Preserve existing profile content and encoding.
#
# Safety:
#   - Validate managed markers before modification.
#   - Detect concurrent profile changes before replacement.
#   - Use a temporary file in the destination directory.
#   - Replace the destination without creating backups.
#   - Support -WhatIf and -Confirm.
# ============================================================

$script:ZoxideProfilePath = Join-Path `
    $HOME 'Documents/PowerShell/profile.ps1'

$script:ZoxideBeginMarker = '# ===== BEGIN ZOXIDE CONFIGURATION ====='
$script:ZoxideEndMarker   = '# ===== END ZOXIDE CONFIGURATION ====='

# ------------------------------------------------------------
# 1. Build managed profile block
# ------------------------------------------------------------

function Get-ZoxideProfileBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$NewLine
    )

    $block = @'
# ===== BEGIN ZOXIDE CONFIGURATION =====

# Zoxide configuration
# https://github.com/ajeetdsouza/zoxide

$zoxideCommand = Get-Command -Name 'zoxide' -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

$script:PwshProfileZoxideExecutable = if ($zoxideCommand) {
    $zoxideCommand.Source
}
else {
    $null
}

if ($script:PwshProfileZoxideExecutable) {

    # Initialize Zoxide without replacing existing user commands.

    $existingZ = Get-Command -Name 'z' `
        -ErrorAction SilentlyContinue

    $existingZi = Get-Command -Name 'zi' `
        -ErrorAction SilentlyContinue

    if (-not $existingZ -and -not $existingZi) {
        try {
            $zoxideInit = & $script:PwshProfileZoxideExecutable init powershell
            $zoxideExitCode = $LASTEXITCODE

            if ($zoxideExitCode -ne 0) {
                throw "Zoxide initialization exited with code $zoxideExitCode."
            }

            $zoxideInitScript = $zoxideInit -join "`n"

            if ([string]::IsNullOrWhiteSpace($zoxideInitScript)) {
                throw 'Zoxide returned an empty PowerShell initialization script.'
            }

            Invoke-Expression -Command $zoxideInitScript
        }
        catch {
            Write-Warning (
                'Zoxide initialization failed: ' +
                $_.Exception.Message
            )
        }
    }
    else {
        Write-Verbose (
            'Zoxide initialization skipped because z or zi already exists.'
        )
    }

    # --------------------------------------------------------
    # Additional Zoxide helper commands
    # --------------------------------------------------------

    # Add a directory to the database.
    if (-not (Get-Command -Name 'za' -ErrorAction SilentlyContinue)) {
        function za {
            [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
            param(
                [Parameter(Position = 0)]
                [ValidateNotNullOrEmpty()]
                [string]$Path = (Get-Location).Path
            )

            if ($PSCmdlet.ShouldProcess(
                $Path,
                'Add directory to Zoxide database'
            )) {
                & $script:PwshProfileZoxideExecutable add $Path

                if ($LASTEXITCODE -ne 0) {
                    Write-Error "Zoxide failed to add directory: $Path"
                }
            }
        }
    }

    # Query matching directories.
    if (-not (Get-Command -Name 'zq' -ErrorAction SilentlyContinue)) {
        function zq {
            [CmdletBinding()]
            param(
                [Parameter(ValueFromRemainingArguments)]
                [string[]]$Query
            )

            & $script:PwshProfileZoxideExecutable query @Query
        }
    }

    # List matching directories.
    if (-not (Get-Command -Name 'zl' -ErrorAction SilentlyContinue)) {
        function zl {
            [CmdletBinding()]
            param(
                [Parameter(ValueFromRemainingArguments)]
                [string[]]$Query
            )

            & $script:PwshProfileZoxideExecutable query -l @Query
        }
    }

    # Remove a directory from the database.
    if (-not (Get-Command -Name 'zr' -ErrorAction SilentlyContinue)) {
        function zr {
            [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
            param(
                [Parameter(Mandatory, Position = 0)]
                [ValidateNotNullOrEmpty()]
                [string]$Path
            )

            if ($PSCmdlet.ShouldProcess(
                $Path,
                'Remove directory from Zoxide database'
            )) {
                & $script:PwshProfileZoxideExecutable remove $Path

                if ($LASTEXITCODE -ne 0) {
                    Write-Error "Zoxide failed to remove directory: $Path"
                }
            }
        }
    }

    # Clear the database after one confirmation.
    if (-not (Get-Command -Name 'zc' -ErrorAction SilentlyContinue)) {
        function zc {
            [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
            param()

            $directories = @(
                & $script:PwshProfileZoxideExecutable query -l
            )

            $queryExitCode = $LASTEXITCODE

            if ($queryExitCode -ne 0) {
                Write-Error 'Unable to retrieve Zoxide database entries.'
                return
            }

            $directories = @(
                $directories |
                    Where-Object {
                        -not [string]::IsNullOrWhiteSpace($_)
                    }
            )

            if ($directories.Count -eq 0) {
                Write-Host 'The Zoxide database is already empty.'
                return
            }

            if (-not $PSCmdlet.ShouldProcess(
                'Zoxide database',
                "Remove all $($directories.Count) directory entries"
            )) {
                return
            }

            foreach ($directory in $directories) {
                & $script:PwshProfileZoxideExecutable remove $directory

                if ($LASTEXITCODE -ne 0) {
                    Write-Warning (
                        "Failed to remove Zoxide entry: $directory"
                    )
                }
            }
        }
    }
}

# ===== END ZOXIDE CONFIGURATION =====
'@

    return [regex]::Replace(
        $block,
        "`r?`n",
        [System.Text.RegularExpressions.MatchEvaluator]{
            param($Match)
            $NewLine
        }
    )
}

# ------------------------------------------------------------
# 2. Read profile content and preserve encoding
# ------------------------------------------------------------

function Get-ZoxideProfileContent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [pscustomobject]@{
            Exists   = $false
            Content  = ''
            Hash     = $null
            Encoding = [System.Text.UTF8Encoding]::new($false, $true)
            NewLine  = [Environment]::NewLine
        }
    }

    $fileItem = Get-Item -LiteralPath $Path -Force

    if (
        $fileItem.Attributes -band
        [System.IO.FileAttributes]::ReparsePoint
    ) {
        throw (
            "The profile is a symbolic link or reparse point. " +
            "Refusing to modify it: $Path"
        )
    }

    $bytes = [System.IO.File]::ReadAllBytes($Path)

    # Default: strict UTF-8 without BOM.
    $encoding = [System.Text.UTF8Encoding]::new($false, $true)
    $offset = 0

    if (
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
        $encoding = [System.Text.UnicodeEncoding]::new(
            $false,
            $true,
            $true
        )

        $offset = 2
    }
    elseif (
        $bytes.Length -ge 2 -and
        $bytes[0] -eq 0xFE -and
        $bytes[1] -eq 0xFF
    ) {
        $encoding = [System.Text.UnicodeEncoding]::new(
            $true,
            $true,
            $true
        )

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

    $hash = [Convert]::ToHexString(
        [System.Security.Cryptography.SHA256]::HashData($bytes)
    )

    [pscustomobject]@{
        Exists   = $true
        Content  = $content
        Hash     = $hash
        Encoding = $encoding
        NewLine  = $newLine
    }
}

# ------------------------------------------------------------
# 3. Validate managed section
# ------------------------------------------------------------

function Get-ZoxideProfileMarkers {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    # Support Windows CRLF, Unix LF, and legacy CR line endings.
    # The optional carriage return is important for Windows profiles.
    $beginPattern = '(?m)^[ \t]*' +
        [regex]::Escape($script:ZoxideBeginMarker) +
        '[ \t]*\r?$'

    $endPattern = '(?m)^[ \t]*' +
        [regex]::Escape($script:ZoxideEndMarker) +
        '[ \t]*\r?$'

    $beginMatches = [regex]::Matches($Content, $beginPattern)
    $endMatches = [regex]::Matches($Content, $endPattern)

    if ($beginMatches.Count -ne $endMatches.Count) {
        throw (
            'Zoxide profile markers are incomplete. ' +
            'No changes were made.'
        )
    }

    if ($beginMatches.Count -gt 1) {
        throw (
            'Duplicate Zoxide profile markers detected. ' +
            'No changes were made.'
        )
    }

    if ($beginMatches.Count -eq 1) {
        $beginMatch = $beginMatches[0]
        $endMatch = $endMatches[0]

        if ($endMatch.Index -le $beginMatch.Index) {
            throw (
                'Zoxide profile markers are incorrectly ordered. ' +
                'No changes were made.'
            )
        }

        if (
            $endMatch.Index -lt
            ($beginMatch.Index + $beginMatch.Length)
        ) {
            throw (
                'Zoxide profile markers overlap. ' +
                'No changes were made.'
            )
        }
    }

    [pscustomobject]@{
        Exists = ($beginMatches.Count -eq 1)

        Begin = if ($beginMatches.Count -eq 1) {
            $beginMatches[0]
        }
        else {
            $null
        }

        End = if ($endMatches.Count -eq 1) {
            $endMatches[0]
        }
        else {
            $null
        }
    }
}

# ------------------------------------------------------------
# 4. Build updated profile content
# ------------------------------------------------------------

function Update-ZoxideProfileContent {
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

    $markers = Get-ZoxideProfileMarkers -Content $Content

    if ($markers.Exists) {
        $beginIndex = $markers.Begin.Index
        $endIndex = (
            $markers.End.Index +
            $markers.End.Length
        )

        return (
            $Content.Substring(0, $beginIndex) +
            $Block +
            $Content.Substring($endIndex)
        )
    }

    if ([string]::IsNullOrEmpty($Content)) {
        return $Block
    }

    $separator = if (
        $Content.EndsWith("`r") -or
        $Content.EndsWith("`n")
    ) {
        $NewLine
    }
    else {
        $NewLine + $NewLine
    }

    return $Content + $separator + $Block
}

# ------------------------------------------------------------
# 5. Write profile safely
# ------------------------------------------------------------

function Write-ZoxideProfile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content,

        [Parameter(Mandatory)]
        [System.Text.Encoding]$Encoding,

        [Parameter(Mandatory)]
        [bool]$ExpectedExists,

        [Parameter()]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$ExpectedHash
    )

    $directory = Split-Path -Parent $Path

    $temporaryPath = Join-Path $directory (
        '.zoxide-profile-' +
        [guid]::NewGuid().ToString('N') +
        '.tmp'
    )

    try {
        # Encode the new profile using the original encoding.
        $preamble = $Encoding.GetPreamble()
        $body = $Encoding.GetBytes($Content)

        $output = [byte[]]::new(
            $preamble.Length + $body.Length
        )

        [Array]::Copy(
            $preamble,
            0,
            $output,
            0,
            $preamble.Length
        )

        [Array]::Copy(
            $body,
            0,
            $output,
            $preamble.Length,
            $body.Length
        )

        # Write the temporary file in the destination directory.
        [System.IO.File]::WriteAllBytes(
            $temporaryPath,
            $output
        )

        # ----------------------------------------------------
        # Verify destination state
        # ----------------------------------------------------

        $destinationExists = Test-Path `
            -LiteralPath $Path `
            -PathType Leaf

        if ($destinationExists -ne $ExpectedExists) {
            throw (
                'The profile existence state changed during installation. ' +
                'No changes were committed.'
            )
        }

        if ($ExpectedExists) {
            if ([string]::IsNullOrWhiteSpace($ExpectedHash)) {
                throw (
                    'The expected profile hash is missing. ' +
                    'No changes were committed.'
                )
            }

            $currentItem = Get-Item -LiteralPath $Path -Force

            if (
                $currentItem.Attributes -band
                [System.IO.FileAttributes]::ReparsePoint
            ) {
                throw (
                    'The profile became a symbolic link or reparse point. ' +
                    'No changes were committed.'
                )
            }

            $currentBytes = [System.IO.File]::ReadAllBytes($Path)

            $currentHash = [Convert]::ToHexString(
                [System.Security.Cryptography.SHA256]::HashData(
                    $currentBytes
                )
            )

            if ($currentHash -cne $ExpectedHash) {
                throw (
                    'The profile content changed during installation. ' +
                    'No changes were committed.'
                )
            }
        }
        elseif (-not [string]::IsNullOrEmpty($ExpectedHash)) {
            throw (
                'An unexpected profile hash was supplied for a new file. ' +
                'No changes were committed.'
            )
        }

        # ----------------------------------------------------
        # Commit
        # ----------------------------------------------------

        if ($ExpectedExists) {
            [System.IO.File]::Replace(
                $temporaryPath,
                $Path,
                $null
            )
        }
        else {
            # Move fails if another process creates the destination
            # after the existence check.
            [System.IO.File]::Move(
                $temporaryPath,
                $Path
            )
        }
    }
    finally {
        # Avoid Remove-Item because it can trigger confirmation
        # when the script is executed with -Confirm.
        if ([System.IO.File]::Exists($temporaryPath)) {
            [System.IO.File]::Delete($temporaryPath)
        }
    }
}

# ------------------------------------------------------------
# 6. Configure Zoxide profile integration
# ------------------------------------------------------------

Write-Host ''
Write-Host 'Configuring Zoxide for PowerShell...' -ForegroundColor Cyan

$profileDirectory = Split-Path -Parent $script:ZoxideProfilePath

if (
    -not (
        Test-Path -LiteralPath $profileDirectory -PathType Container
    )
) {
    if ($PSCmdlet.ShouldProcess(
        $profileDirectory,
        'Create PowerShell profile directory'
    )) {
        New-Item `
            -ItemType Directory `
            -Path $profileDirectory `
            -Force |
            Out-Null
    }
}

if (
    -not (
        Test-Path -LiteralPath $profileDirectory -PathType Container
    )
) {
    if ($WhatIfPreference) {
        Write-Host (
            'WhatIf: Profile directory creation was not performed.'
        ) -ForegroundColor Yellow
    }
    else {
        Write-Warning (
            'Profile directory does not exist. No profile changes were made.'
        )
    }

    return
}

# Read the destination once and retain its original state.
$profileData = Get-ZoxideProfileContent `
    -Path $script:ZoxideProfilePath

$zoxideBlock = Get-ZoxideProfileBlock `
    -NewLine $profileData.NewLine

$updatedContent = Update-ZoxideProfileContent `
    -Content $profileData.Content `
    -Block $zoxideBlock `
    -NewLine $profileData.NewLine

if ($updatedContent -ceq $profileData.Content) {
    Write-Host (
        'Zoxide profile configuration is already current.'
    ) -ForegroundColor Green
}
elseif ($PSCmdlet.ShouldProcess(
    $script:ZoxideProfilePath,
    'Install or update managed Zoxide configuration'
)) {
    Write-ZoxideProfile `
        -Path $script:ZoxideProfilePath `
        -Content $updatedContent `
        -Encoding $profileData.Encoding `
        -ExpectedExists $profileData.Exists `
        -ExpectedHash $profileData.Hash

    Write-Host (
        'Zoxide profile configuration updated.'
    ) -ForegroundColor Green
}
elseif ($WhatIfPreference) {
    Write-Host (
        'WhatIf: Zoxide profile configuration was not changed.'
    ) -ForegroundColor Yellow
}
else {
    Write-Host (
        'Zoxide profile configuration was not changed.'
    ) -ForegroundColor Yellow
}

# ------------------------------------------------------------
# 7. Validate installation
# ------------------------------------------------------------

$zoxideCommand = Get-Command `
    -Name 'zoxide' `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($zoxideCommand) {
    $versionOutput = & $zoxideCommand.Source --version
    $versionExitCode = $LASTEXITCODE

    if ($versionExitCode -eq 0) {
        Write-Host "Zoxide detected: $versionOutput" -ForegroundColor Green
    }
    else {
        Write-Warning 'Zoxide was found, but its version check failed.'
    }
}
else {
    Write-Warning 'Zoxide is not installed or is not available on PATH.'

    Write-Host 'Install Zoxide using one of these commands:' -ForegroundColor Cyan
    Write-Host '  winget install ajeetdsouza.zoxide'
    Write-Host '  choco install zoxide'
    Write-Host '  cargo install zoxide --locked'
}

# ------------------------------------------------------------
# 8. Completion
# ------------------------------------------------------------

Write-Host ''
Write-Host '==================================================' -ForegroundColor DarkCyan
Write-Host ' ZOXIDE CONFIGURATION FINISHED' -ForegroundColor Green
Write-Host '==================================================' -ForegroundColor DarkCyan

Write-Host ''
Write-Host 'Managed profile:' -ForegroundColor Yellow
Write-Host "  $script:ZoxideProfilePath"

Write-Host ''
Write-Host 'Responsibilities:' -ForegroundColor Yellow
Write-Host '  - Zoxide initialization and navigation helpers.'
Write-Host '  - Existing user-defined commands are preserved.'
Write-Host '  - Only the managed Zoxide profile section is updated.'

Write-Host ''
Write-Host 'Available commands after profile initialization:' -ForegroundColor Yellow
Write-Host '  z <query>    Jump to a frequently used directory'
Write-Host '  zi           Interactive directory selection'
Write-Host '  za <path>    Add a directory to the database'
Write-Host '  zq <query>   Query matching directories'
Write-Host '  zl <query>   List matching directories'
Write-Host '  zr <path>    Remove a directory from the database'
Write-Host '  zc           Clear the database (confirmation required)'

Write-Host ''
Write-Host 'Next step:' -ForegroundColor Yellow
Write-Host '  Open a new PowerShell session to load the updated profile.'
Write-Host ''
