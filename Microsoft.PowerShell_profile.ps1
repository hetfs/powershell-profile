#Requires -Version 7.0

# ============================================================================
# HETFS PowerShell Profile
# Version: 2.3.0
# Repository: https://github.com/hetfs/powershell-profile
# Platforms: Windows, Linux, macOS
#
# Repository-managed profile.
# Personal customizations belong in HETFSCustom.ps1 or the all-hosts profile.
# ============================================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================================
# 1. INITIALIZATION
# ============================================================================

$script:ProfileRoot = if ($PSScriptRoot) {
    $PSScriptRoot
}
else {
    Split-Path -Path $PROFILE.CurrentUserCurrentHost -Parent
}

$script:debug_Override = $null
$script:repo_root_Override = $null
$script:timeFilePath_Override = $null
$script:updateInterval_Override = $null
$script:show_help_Override = $null
$script:EDITOR_Override = $null

$script:CustomProfile = Join-Path $script:ProfileRoot 'HETFSCustom.ps1'

if (Test-Path -LiteralPath $script:CustomProfile -PathType Leaf) {
    . $script:CustomProfile
}

# ============================================================================
# 2. CORE HELPERS
# ============================================================================

function Test-InteractiveShell {
    try {
        return (
            $null -ne $Host.UI -and
            -not [Console]::IsInputRedirected -and
            -not [Console]::IsOutputRedirected
        )
    }
    catch {
        return $false
    }
}

function Test-Command {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return $null -ne (
        Get-Command -Name $Name -ErrorAction SilentlyContinue
    )
}

function Get-Application {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Get-ProfileDir {
    Split-Path -Path $PROFILE.CurrentUserCurrentHost -Parent
}

function Get-UriContent {
    param(
        [Parameter(Mandatory)]
        [uri]$Uri
    )

    if ($Uri.Scheme -ne 'https') {
        throw 'Only HTTPS requests are permitted.'
    }

    (Invoke-WebRequest -Uri $Uri -ErrorAction Stop).Content
}

function Save-UriToFile {
    param(
        [Parameter(Mandatory)]
        [uri]$Uri,

        [Parameter(Mandatory)]
        [string]$OutFile
    )

    if ($Uri.Scheme -ne 'https') {
        throw 'Only HTTPS downloads are permitted.'
    }

    Invoke-WebRequest -Uri $Uri -OutFile $OutFile -ErrorAction Stop
}

# ============================================================================
# 3. PROFILE CONFIGURATION
# ============================================================================

$script:isInteractiveShell = Test-InteractiveShell
$script:profileDir = Get-ProfileDir
$script:debug = [bool]$script:debug_Override

$script:repo_root = if (
    -not [string]::IsNullOrWhiteSpace([string]$script:repo_root_Override)
) {
    ([string]$script:repo_root_Override).TrimEnd('/')
}
else {
    'https://raw.githubusercontent.com/hetfs'
}

if ($script:repo_root -notmatch '^https://[^/]+(?:/.*)?$') {
    throw 'The repository URL must be a valid HTTPS URL.'
}

$script:timeFilePath = if (
    -not [string]::IsNullOrWhiteSpace([string]$script:timeFilePath_Override)
) {
    [string]$script:timeFilePath_Override
}
else {
    Join-Path $script:profileDir 'LastExecutionTime.txt'
}

$script:updateInterval = if ($null -ne $script:updateInterval_Override) {
    [int]$script:updateInterval_Override
}
else {
    7
}

if ($script:updateInterval -lt 0) {
    throw 'The update interval cannot be negative.'
}

$script:showHelpOnLaunch = [bool]$script:show_help_Override

# ============================================================================
# 4. DEBUGGING
# ============================================================================

function Debug-Message {
    if (Test-Command 'Debug-Message_Override') {
        Debug-Message_Override
        return
    }

    Write-Host '#######################################' -ForegroundColor Red
    Write-Host '#           Debug mode enabled        #' -ForegroundColor Red
    Write-Host '#          ONLY FOR DEVELOPMENT       #' -ForegroundColor Red
    Write-Host '#######################################' -ForegroundColor Red
}

if ($script:debug) {
    Debug-Message
}

# ============================================================================
# 5. PROFILE UPDATE MANAGEMENT
# ============================================================================

function Test-ProfileIsReparsePoint {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return $false
    }

    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop

    return (
        ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
    )
}

function Test-PowerShellSyntax {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "PowerShell script not found: $Path"
    }

    $tokens = $null
    $errors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $Path,
        [ref]$tokens,
        [ref]$errors
    ) | Out-Null

    if ($errors.Count -gt 0) {
        $details = $errors | ForEach-Object {
            "Line $($_.Extent.StartLineNumber): $($_.Message)"
        }

        throw "Syntax validation failed:`n$($details -join "`n")"
    }

    return $true
}

function Get-ProfileStatus {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$RepositoryProfilePath
    )

    $activePath = $PROFILE.CurrentUserCurrentHost
    $customPath = Join-Path (Split-Path -Path $activePath -Parent) 'HETFSCustom.ps1'

    $activeExists = Test-Path -LiteralPath $activePath -PathType Leaf
    $customExists = Test-Path -LiteralPath $customPath -PathType Leaf

    $activeHash = $null
    $activeVersion = $null
    $activeSyntaxValid = $false
    $activeSyntaxError = $null

    if ($activeExists) {
        try {
            $activeHash = (
                Get-FileHash -LiteralPath $activePath -Algorithm SHA256
            ).Hash

            Test-PowerShellSyntax -Path $activePath | Out-Null
            $activeSyntaxValid = $true

            $versionMatch = Select-String `
                -LiteralPath $activePath `
                -Pattern '^\s*#\s*Version:\s*(.+?)\s*$' |
                Select-Object -First 1

            if ($versionMatch) {
                $activeVersion = $versionMatch.Matches[0].Groups[1].Value.Trim()
            }
        }
        catch {
            $activeSyntaxError = $_.Exception.Message
        }
    }

    $repositoryExists = $null
    $repositoryHash = $null
    $repositoryVersion = $null
    $repositorySyntaxValid = $null
    $repositoryMatchesActive = $null
    $repositorySyntaxError = $null

    if (-not [string]::IsNullOrWhiteSpace($RepositoryProfilePath)) {
        $repositoryExists = Test-Path `
            -LiteralPath $RepositoryProfilePath `
            -PathType Leaf

        if ($repositoryExists) {
            try {
                $repositoryHash = (
                    Get-FileHash `
                        -LiteralPath $RepositoryProfilePath `
                        -Algorithm SHA256
                ).Hash

                Test-PowerShellSyntax -Path $RepositoryProfilePath | Out-Null
                $repositorySyntaxValid = $true

                $versionMatch = Select-String `
                    -LiteralPath $RepositoryProfilePath `
                    -Pattern '^\s*#\s*Version:\s*(.+?)\s*$' |
                    Select-Object -First 1

                if ($versionMatch) {
                    $repositoryVersion = $versionMatch.Matches[0].Groups[1].Value.Trim()
                }

                if ($activeExists) {
                    $repositoryMatchesActive = $activeHash -eq $repositoryHash
                }
            }
            catch {
                $repositorySyntaxValid = $false
                $repositorySyntaxError = $_.Exception.Message
            }
        }
    }

    $editorAvailable = $false

    if (
        Get-Variable -Name EditorCommand -Scope Script -ErrorAction SilentlyContinue
    ) {
        $editorAvailable = Test-Command $script:EditorCommand
    }

    $terminalIconsAvailable = [bool](
        Get-Module -ListAvailable -Name Terminal-Icons
    )

    $psReadLineAvailable = [bool](
        Get-Module -ListAvailable -Name PSReadLine
    )

    $zoxideAvailable = Test-Command '__zoxide_z'

    $platform = if ($IsWindows) {
        'Windows'
    }
    elseif ($IsMacOS) {
        'macOS'
    }
    elseif ($IsLinux) {
        'Linux'
    }
    else {
        'Unknown'
    }

    $interactive = if (
        Get-Variable -Name isInteractiveShell -Scope Script -ErrorAction SilentlyContinue
    ) {
        $script:isInteractiveShell
    }
    else {
        $false
    }

    $administrator = if (
        Get-Variable -Name isAdmin -Scope Script -ErrorAction SilentlyContinue
    ) {
        $script:isAdmin
    }
    else {
        $false
    }

    [pscustomobject]@{
        PSTypeName               = 'HETFS.PowerShellProfile.Status'
        ProfileVersion           = '2.3.0'
        PowerShellVersion        = $PSVersionTable.PSVersion.ToString()
        Edition                  = $PSVersionTable.PSEdition
        Platform                 = $platform
        InteractiveShell         = $interactive
        IsAdministrator          = $administrator
        ActiveProfilePath        = $activePath
        ActiveProfileExists      = $activeExists
        ActiveProfileVersion     = $activeVersion
        ActiveProfileHash        = $activeHash
        ActiveProfileSyntax      = $activeSyntaxValid
        ActiveProfileError       = $activeSyntaxError
        CustomProfilePath        = $customPath
        CustomProfileExists      = $customExists
        RepositoryProfilePath    = $RepositoryProfilePath
        RepositoryExists         = $repositoryExists
        RepositoryVersion        = $repositoryVersion
        RepositoryHash           = $repositoryHash
        RepositorySyntax         = $repositorySyntaxValid
        RepositoryMatchesActive  = $repositoryMatchesActive
        RepositoryError          = $repositorySyntaxError
        EditorCommand            = $script:EditorCommand
        EditorAvailable          = $editorAvailable
        TerminalIconsAvailable   = $terminalIconsAvailable
        PSReadLineAvailable      = $psReadLineAvailable
        ZoxideAvailable          = $zoxideAvailable
        Timestamp                = Get-Date
    }
}

function Update-Profile {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    [OutputType([bool])]
    param(
        [switch]$Force
    )

    if (Test-Command 'Update-Profile_Override') {
        return Update-Profile_Override @PSBoundParameters
    }

    $target = $PROFILE.CurrentUserCurrentHost
    $directory = Split-Path -Path $target -Parent
    $url = "$($script:repo_root)/powershell-profile/main/Microsoft.PowerShell_profile.ps1"

    $tempFile = Join-Path $directory (
        "Microsoft.PowerShell_profile.$PID.$([guid]::NewGuid().ToString('N')).tmp"
    )

    try {
        if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
            throw "Profile directory does not exist: $directory"
        }

        if (Test-ProfileIsReparsePoint -Path $target) {
            throw 'The target profile is a reparse point. Resolve it before updating.'
        }

        if (-not $PSCmdlet.ShouldProcess(
            $target,
            'Download, validate, and update the repository profile'
        )) {
            return $false
        }

        $targetExists = Test-Path -LiteralPath $target -PathType Leaf
        $initialHash = $null

        if ($targetExists) {
            $initialHash = (
                Get-FileHash -LiteralPath $target -Algorithm SHA256
            ).Hash
        }

        Save-UriToFile -Uri $url -OutFile $tempFile

        if (
            -not (Test-Path -LiteralPath $tempFile -PathType Leaf) -or
            (Get-Item -LiteralPath $tempFile).Length -eq 0
        ) {
            throw 'The downloaded profile is missing or empty.'
        }

        Test-PowerShellSyntax -Path $tempFile | Out-Null

        $versionMatch = Select-String `
            -LiteralPath $tempFile `
            -Pattern '^\s*#\s*Version:\s*2\.3\.0\s*$' |
            Select-Object -First 1

        if (-not $versionMatch) {
            throw 'The downloaded profile does not declare version 2.3.0.'
        }

        $newHash = (
            Get-FileHash -LiteralPath $tempFile -Algorithm SHA256
        ).Hash

        if ($targetExists) {
            $currentHash = (
                Get-FileHash -LiteralPath $target -Algorithm SHA256
            ).Hash

            if ($currentHash -eq $newHash) {
                Write-Host 'Profile is already up to date.' -ForegroundColor Green
                return $true
            }

            if (-not $Force) {
                Write-Warning 'The existing profile differs from the repository version. Review it and use Update-Profile -Force to replace it.'
                return $false
            }

            if ($currentHash -ne $initialHash) {
                throw 'The profile changed during the update. No changes were committed.'
            }

            if (Test-ProfileIsReparsePoint -Path $target) {
                throw 'The target became a reparse point during the update.'
            }

            [IO.File]::Replace($tempFile, $target, $null)
        }
        else {
            [IO.File]::Move($tempFile, $target)
        }

        Write-Host 'Profile updated. Restart PowerShell to load the new version.' -ForegroundColor Green
        return $true
    }
    catch {
        Write-Warning "Profile update failed: $($_.Exception.Message)"
        return $false
    }
    finally {
        if (Test-Path -LiteralPath $tempFile) {
            Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================================
# 6. POWERSHELL UPDATE AND CACHE
# ============================================================================

function Update-PowerShell {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param()

    if (Test-Command 'Update-PowerShell_Override') {
        Update-PowerShell_Override
        return
    }

    $manager = if ($IsWindows -and (Get-Application winget)) {
        'winget'
    }
    elseif ($IsMacOS -and (Get-Application brew)) {
        'brew'
    }
    else {
        $null
    }

    if (-not $manager) {
        Write-Warning 'Use your operating system package manager to update PowerShell.'
        return
    }

    if (-not $PSCmdlet.ShouldProcess('PowerShell', 'Upgrade')) {
        return
    }

    if ($manager -eq 'winget') {
        & winget upgrade --id Microsoft.PowerShell --exact --accept-source-agreements --accept-package-agreements
        $exitCode = $LASTEXITCODE
    }
    else {
        & brew upgrade --cask powershell
        $exitCode = $LASTEXITCODE
    }

    if ($exitCode -ne 0) {
        throw "$manager failed with exit code $exitCode."
    }

    Write-Host 'PowerShell updated. Restart the shell to use the new version.' -ForegroundColor Green
}

function Clear-Cache {
    if (Test-Command 'Clear-Cache_Override') {
        Clear-Cache_Override
        return
    }

    Write-Warning 'No shared cache directory is safe to clear across all supported platforms. Define Clear-Cache_Override in HETFSCustom.ps1.'
}

# ============================================================================
# 7. MODULES, EDITOR, AND ENVIRONMENT
# ============================================================================

function Initialize-OptionalModule {
    if (-not $script:isInteractiveShell) {
        return
    }

    if (Get-Module -ListAvailable -Name Terminal-Icons) {
        Import-Module Terminal-Icons -ErrorAction SilentlyContinue
    }
    else {
        Write-Warning 'Terminal-Icons is not installed. Run setup.ps1 to install dependencies.'
    }

    if ($IsWindows -and $env:ChocolateyInstall) {
        $module = Join-Path $env:ChocolateyInstall 'helpers/chocolateyProfile.psm1'

        if (Test-Path -LiteralPath $module -PathType Leaf) {
            Import-Module $module -ErrorAction SilentlyContinue
        }
    }
}

function Resolve-Editor {
    foreach ($candidate in @(
        $script:EDITOR_Override,
        $env:VISUAL,
        $env:EDITOR,
        'nvim',
        'vim',
        'vi',
        'code',
        'codium',
        'nano',
        'micro',
        'notepad++',
        'notepad'
    )) {
        if ([string]::IsNullOrWhiteSpace([string]$candidate)) {
            continue
        }

        $candidate = ([string]$candidate).Trim()

        $command = Get-Command -Name $candidate -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($command) {
            if ($command.CommandType -eq 'Application') {
                return $command.Source
            }

            return $command.Name
        }

        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return $candidate
        }
    }

    return $null
}

Initialize-OptionalModule

$script:isAdmin = $false

if ($IsWindows) {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = [Security.Principal.WindowsPrincipal]::new($identity)

        $script:isAdmin = $principal.IsInRole(
            [Security.Principal.WindowsBuiltInRole]::Administrator
        )
    }
    catch {
        Write-Verbose "Unable to determine administrator status: $_"
    }
}
else {
    $script:isAdmin = [Environment]::UserName -eq 'root'
}

$script:EditorCommand = Resolve-Editor
$EDITOR = $script:EditorCommand

if (
    $EDITOR -and
    [IO.Path]::GetFileNameWithoutExtension($EDITOR) -eq 'nvim' -and
    -not (Test-Command 'vim')
) {
    if (-not (Test-Command 'vim')) {
        Set-Alias -Name vim -Value $script:EditorCommand -Scope Global
    }
}

if ($script:isInteractiveShell) {
    try {
        $suffix = if ($script:isAdmin) { ' [ADMIN]' } else { '' }
        $Host.UI.RawUI.WindowTitle = "PowerShell $($PSVersionTable.PSVersion)$suffix"
    }
    catch {
        Write-Verbose "Unable to set console title: $_"
    }
}

# ============================================================================
# 8. PROMPT
# ============================================================================
# Prompt ownership belongs to the user's prompt manager.
# Starship owns its own prompt integration.

# ============================================================================
# 9. PROFILE MANAGEMENT
# ============================================================================

function Edit-Profile {
    [CmdletBinding()]
    param()

    $path = $PROFILE.CurrentUserAllHosts
    $directory = Split-Path -Path $path -Parent

    if (Test-ProfileIsReparsePoint -Path $path) {
        throw 'The all-hosts profile is a reparse point. Resolve it before editing.'
    }

    if (-not $script:EditorCommand) {
        throw 'No supported editor was found. Configure EDITOR or EDITOR_Override.'
    }

    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
            New-Item -Path $directory -ItemType Directory -Force | Out-Null
        }

        New-Item -Path $path -ItemType File -Force | Out-Null
    }

    & $script:EditorCommand $path
}

function Invoke-Profile {
    [CmdletBinding()]
    param()

    $profilePath = $PROFILE.CurrentUserCurrentHost

    if (-not (Test-Path -LiteralPath $profilePath -PathType Leaf)) {
        throw "PowerShell profile not found: $profilePath"
    }

    try {
        Test-PowerShellSyntax -Path $profilePath | Out-Null
    }
    catch {
        throw "Profile reload cancelled. Syntax validation failed: $($_.Exception.Message)"
    }

    Write-Verbose "Reloading profile: $profilePath"

    try {
        . $profilePath
    }
    catch {
        throw "Profile reload failed: $($_.Exception.Message)"
    }

    Write-Host 'PowerShell profile reloaded.' -ForegroundColor Green
}

function Register-ProfileAlias {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Target
    )

    if (-not (Test-Command $Target)) {
        Write-Warning "Alias '$Name' was not registered because '$Target' does not exist."
        return
    }

    if (Test-Command $Name) {
        Write-Verbose "Alias '$Name' was not registered because the name is already in use."
        return
    }

    Set-Alias -Name $Name -Value $Target -Scope Global -ErrorAction Stop
}

Register-ProfileAlias -Name 'ep' -Target 'Edit-Profile'

# ============================================================================
# 10. FILESYSTEM UTILITIES
# ============================================================================

function touch {
    param([Parameter(Mandatory, Position = 0)][string]$File)

    if (Test-Path -LiteralPath $File) {
        (Get-Item -LiteralPath $File).LastWriteTime = Get-Date
    }
    else {
        New-Item -Path $File -ItemType File -Force | Out-Null
    }
}

function mkcd {
    param([Parameter(Mandatory, Position = 0)][string]$Path)

    New-Item -Path $Path -ItemType Directory -Force | Out-Null
    Set-Location -LiteralPath $Path
}

function ff {
    param(
        [Parameter(Mandatory, Position = 0)][string]$Name,
        [string]$Path = '.'
    )

    Get-ChildItem -LiteralPath $Path -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object Name -Like "*$Name*" |
        Select-Object -ExpandProperty FullName
}

function unzip {
    param(
        [Parameter(Mandatory, Position = 0)][string]$File,
        [string]$Destination = '.'
    )

    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
        throw "File not found: $File"
    }

    Expand-Archive -LiteralPath $File -DestinationPath $Destination -Force
}

function nf {
    param([Parameter(Mandatory, Position = 0)][string]$Name)

    New-Item -ItemType File -Path $Name -Force | Out-Null
}

function trash {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param([Parameter(Mandatory, Position = 0)][string]$Path)

    $item = Get-Item -LiteralPath $Path -ErrorAction Stop
    $fullPath = $item.FullName

    if (-not $PSCmdlet.ShouldProcess($fullPath, 'Move to trash')) {
        return
    }

    if ($IsWindows) {
        $parent = if ($item.PSIsContainer) {
            $item.Parent.FullName
        }
        else {
            $item.DirectoryName
        }

        if (-not $parent) {
            throw 'Cannot move a filesystem root to the Recycle Bin.'
        }

        $shell = New-Object -ComObject Shell.Application
        $folder = $shell.NameSpace($parent)
        $shellItem = $folder.ParseName($item.Name)

        if (-not $shellItem) {
            throw "Unable to move item to Recycle Bin: $fullPath"
        }

        $shellItem.InvokeVerb('delete')
        return
    }

    $utility = if ($IsMacOS) {
        Get-Application trash
    }
    elseif ($IsLinux) {
        Get-Application gio
    }

    if ($utility) {
        if ($IsLinux -and $utility.Name -eq 'gio') {
            & $utility.Source trash -- $fullPath
        }
        else {
            & $utility.Source $fullPath
        }

        if ($LASTEXITCODE -ne 0) {
            throw "Trash operation failed with exit code $LASTEXITCODE."
        }

        return
    }

    if ($IsLinux -and (Get-Application trash-put)) {
        & trash-put -- $fullPath

        if ($LASTEXITCODE -ne 0) {
            throw "Trash operation failed with exit code $LASTEXITCODE."
        }

        return
    }

    Write-Warning 'No supported trash utility is installed. Nothing was deleted.'
}

function docs {
    $path = [Environment]::GetFolderPath('MyDocuments')

    if (-not $path) {
        $path = Join-Path $HOME 'Documents'
    }

    if (Test-Path -LiteralPath $path) {
        Set-Location -LiteralPath $path
    }
    else {
        Write-Warning 'Documents directory was not found.'
    }
}

function dtop {
    $path = [Environment]::GetFolderPath('Desktop')

    if (-not $path) {
        $path = Join-Path $HOME 'Desktop'
    }

    if (Test-Path -LiteralPath $path) {
        Set-Location -LiteralPath $path
    }
    else {
        Write-Warning 'Desktop directory was not found.'
    }
}

# ============================================================================
# 11. SYSTEM AND PROCESS UTILITIES
# ============================================================================

function pubip {
    (Get-UriContent -Uri 'https://ifconfig.me/ip').Trim()
}

function admin {
    [CmdletBinding()]
    param()

    $cwd = (Get-Location).Path

    if ($IsWindows) {
        $pwsh = Get-Application pwsh

        if (-not $pwsh) {
            throw 'PowerShell executable was not found.'
        }

        $terminal = Get-Application wt

        if ($terminal) {
            Start-Process -FilePath $terminal.Source -Verb RunAs `
                -WorkingDirectory $cwd -ArgumentList @('pwsh', '-NoExit')
        }
        else {
            Start-Process -FilePath $pwsh.Source -Verb RunAs `
                -WorkingDirectory $cwd -ArgumentList @('-NoExit')
        }

        return
    }

    $sudo = Get-Application sudo

    if (-not $sudo) {
        Write-Warning 'sudo is required to start an elevated PowerShell session.'
        return
    }

    & $sudo.Source pwsh -NoExit -WorkingDirectory $cwd
}

Register-ProfileAlias -Name 'su' -Target 'admin'

function uptime {
    Get-Uptime | Select-Object Days, Hours, Minutes, Seconds
}

function pkill {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param([Parameter(Mandatory, Position = 0)][string]$Name)

    $processes = @(Get-Process -Name $Name -ErrorAction SilentlyContinue)

    foreach ($process in $processes) {
        $target = "$($process.ProcessName) (PID $($process.Id))"

        if ($PSCmdlet.ShouldProcess($target, 'Stop process')) {
            Stop-Process -Id $process.Id -Force -Confirm:$false -ErrorAction Stop
        }
    }

    if ($processes.Count -eq 0) {
        Write-Verbose "No matching processes were found: $Name"
    }
}

function pgrep {
    param([Parameter(Mandatory, Position = 0)][string]$Name)

    Get-Process -Name $Name -ErrorAction SilentlyContinue
}

Set-Alias -Name k9 -Value pkill -Scope Global -Force

function sysinfo {
    if ($IsWindows) {
        Get-ComputerInfo
        return
    }

    [pscustomobject]@{
        ComputerName = [Environment]::MachineName
        User         = [Environment]::UserName
        OS           = [Runtime.InteropServices.RuntimeInformation]::OSDescription
        Architecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture
        PowerShell   = $PSVersionTable.PSVersion.ToString()
    }
}

function flushdns {
    if ($IsWindows) {
        Clear-DnsClientCache
        Write-Host 'DNS cache flush requested.'
        return
    }

    $commands = if ($IsMacOS) {
        @(
            [pscustomobject]@{ Name = 'dscacheutil'; Args = @('-flushcache') }
            [pscustomobject]@{ Name = 'killall'; Args = @('-HUP', 'mDNSResponder') }
        )
    }
    elseif (Get-Application resolvectl) {
        @([pscustomobject]@{ Name = 'resolvectl'; Args = @('flush-caches') })
    }
    elseif (Get-Application systemd-resolve) {
        @([pscustomobject]@{ Name = 'systemd-resolve'; Args = @('--flush-caches') })
    }
    elseif (Get-Application nscd) {
        @([pscustomobject]@{ Name = 'nscd'; Args = @('-i', 'hosts') })
    }
    else {
        Write-Warning 'No supported DNS cache service was detected.'
        return
    }

    foreach ($entry in $commands) {
        $application = Get-Application $entry.Name

        if (-not $application) {
            Write-Warning "Required command not found: $($entry.Name)"
            return
        }

        if ($script:isAdmin) {
            & $application.Source @($entry.Args)
        }
        elseif (Get-Application sudo) {
            $sudo = Get-Application sudo
            & $sudo.Source $application.Source @($entry.Args)
        }
        else {
            Write-Warning 'Run as root or install sudo to flush the DNS cache.'
            return
        }

        $exitCode = $LASTEXITCODE

        if ($exitCode -ne 0) {
            throw "$($entry.Name) failed with exit code $exitCode."
        }
    }

    Write-Host 'DNS cache flush requested.'
}

function df {
    if ($IsWindows) {
        Get-Volume
        return
    }

    $application = Get-Application df

    if ($application) {
        & $application.Source -h
    }
    else {
        Write-Warning 'The df application was not found.'
    }
}

# ============================================================================
# 12. TEXT AND ENVIRONMENT UTILITIES
# ============================================================================

function grep {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)][string]$Pattern,
        [Parameter(Position = 1)][string]$Path,
        [Parameter(ValueFromPipeline)][object]$InputObject
    )

    begin {
        $items = [System.Collections.Generic.List[object]]::new()
        $receivedInput = $false
    }

    process {
        if ($PSBoundParameters.ContainsKey('InputObject')) {
            $receivedInput = $true
            $items.Add($InputObject)
        }
    }

    end {
        if ($PSBoundParameters.ContainsKey('Path') -and $Path) {
            if (-not (Test-Path -LiteralPath $Path)) {
                throw "Path not found: $Path"
            }

            $item = Get-Item -LiteralPath $Path

            if ($item.PSIsContainer) {
                Get-ChildItem -LiteralPath $Path -Recurse -File -ErrorAction SilentlyContinue |
                    Select-String -Pattern $Pattern
            }
            else {
                Select-String -LiteralPath $Path -Pattern $Pattern
            }

            return
        }

        if ($receivedInput) {
            $items | Select-String -Pattern $Pattern
            return
        }

        Write-Error 'Usage: grep <pattern> [path] or pipe input to grep.'
    }
}

function sed {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory, Position = 0)][string]$File,
        [Parameter(Mandatory, Position = 1)][string]$Find,
        [Parameter(Mandatory, Position = 2)][string]$Replace
    )

    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
        throw "File not found: $File"
    }

    $resolvedPath = (Resolve-Path -LiteralPath $File).Path
    $content = [IO.File]::ReadAllText($resolvedPath)
    $updated = $content.Replace($Find, $Replace)

    if ($content -ceq $updated) {
        Write-Verbose 'No matching content was found.'
        return
    }

    if ($PSCmdlet.ShouldProcess($File, 'Replace matching text')) {
        [IO.File]::WriteAllText($resolvedPath, $updated)
    }
}

function which {
    param([Parameter(Mandatory, Position = 0)][string]$Name)

    $commands = Get-Command -Name $Name -All -ErrorAction SilentlyContinue

    if (-not $commands) {
        Write-Error "Command not found: $Name"
        return
    }

    foreach ($command in $commands) {
        if ($command.CommandType -eq 'Application') {
            $command.Source
        }
        else {
            $command.Definition
        }
    }
}

function export {
    param(
        [Parameter(Mandatory, Position = 0)][string]$Name,
        [Parameter(Mandatory, Position = 1)][AllowEmptyString()][string]$Value
    )

    if ($Name -notmatch '^[a-zA-Z_][a-zA-Z0-9_]*$') {
        throw "Invalid environment variable name: $Name"
    }

    Set-Item -Path "env:$Name" -Value $Value -Force
}

function head {
    param(
        [Parameter(Mandatory, Position = 0)][string]$Path,
        [ValidateRange(1, [int]::MaxValue)][int]$n = 10
    )

    Get-Content -LiteralPath $Path -Head $n
}

function tail {
    param(
        [Parameter(Mandatory, Position = 0)][string]$Path,
        [ValidateRange(1, [int]::MaxValue)][int]$n = 10,
        [switch]$f
    )

    Get-Content -LiteralPath $Path -Tail $n -Wait:$f
}

# ============================================================================
# 13. DIRECTORY LISTING
# ============================================================================

function la {
    Get-ChildItem | Format-Table -AutoSize
}

function ll {
    Get-ChildItem -Force | Format-Table -AutoSize
}

# ============================================================================
# 14. GIT SHORTCUTS
# ============================================================================

function gs { git status @args }
function ga { git add . }
function gpush { git push @args }
function gpull { git pull @args }
function gcl { git clone @args }

function gcommit {
    param(
        [Parameter(Mandatory, Position = 0, ValueFromRemainingArguments)]
        [string[]]$Message
    )

    git commit -m ($Message -join ' ')
}

function gcom {
    param(
        [Parameter(Mandatory, Position = 0, ValueFromRemainingArguments)]
        [string[]]$Message
    )

    git add .
    if ($LASTEXITCODE -ne 0) { return }

    git commit -m ($Message -join ' ')
}

function lazyg {
    param(
        [Parameter(Mandatory, Position = 0, ValueFromRemainingArguments)]
        [string[]]$Message
    )

    git add .
    if ($LASTEXITCODE -ne 0) { return }

    git commit -m ($Message -join ' ')
    if ($LASTEXITCODE -ne 0) { return }

    git push
}

function g {
    if (Test-Command '__zoxide_z') {
        __zoxide_z github
        return
    }

    $path = Join-Path $HOME 'github'

    if (Test-Path -LiteralPath $path -PathType Container) {
        Set-Location -LiteralPath $path
    }
    else {
        Write-Warning 'The GitHub directory was not found and Zoxide is unavailable.'
    }
}

# Preserve native aliases: gc = Get-Content; gp = Get-ItemProperty.

# ============================================================================
# 15. CLIPBOARD
# ============================================================================

function cpy {
    param([Parameter(ValueFromRemainingArguments)][string[]]$Text)

    $value = $Text -join ' '

    if ($IsWindows) {
        Set-Clipboard -Value $value
    }
    elseif ($IsMacOS -and (Get-Application pbcopy)) {
        $value | pbcopy
    }
    elseif ($IsLinux -and (Get-Application wl-copy)) {
        $value | wl-copy
    }
    elseif ($IsLinux -and (Get-Application xclip)) {
        $value | xclip -selection clipboard
    }
    elseif ($IsLinux -and (Get-Application xsel)) {
        $value | xsel --clipboard --input
    }
    else {
        Write-Warning 'No supported clipboard utility is available.'
    }
}

function pst {
    if ($IsWindows) {
        Get-Clipboard
    }
    elseif ($IsMacOS -and (Get-Application pbpaste)) {
        pbpaste
    }
    elseif ($IsLinux -and (Get-Application wl-paste)) {
        wl-paste
    }
    elseif ($IsLinux -and (Get-Application xclip)) {
        xclip -selection clipboard -o
    }
    elseif ($IsLinux -and (Get-Application xsel)) {
        xsel --clipboard --output
    }
    else {
        Write-Warning 'No supported clipboard utility is available.'
    }
}

# ============================================================================
# 16. PSREADLINE
# ============================================================================

function Set-PredictionSource {
    if (Test-Command 'Set-PredictionSource_Override') {
        Set-PredictionSource_Override
        return
    }

    Set-PSReadLineOption -PredictionSource HistoryAndPlugin -MaximumHistoryCount 10000
}

function Initialize-PSReadLine {
    if (
        -not $script:isInteractiveShell -or
        -not (Get-Module -ListAvailable -Name PSReadLine)
    ) {
        return
    }

    Import-Module PSReadLine -ErrorAction SilentlyContinue

    try {
        Set-PSReadLineOption -EditMode Windows `
            -HistoryNoDuplicates:$true `
            -HistorySearchCursorMovesToEnd:$true `
            -PredictionSource History `
            -PredictionViewStyle ListView `
            -BellStyle None `
            -MaximumHistoryCount 10000

        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
        Set-PSReadLineKeyHandler -Chord 'Ctrl+d' -Function DeleteChar
        Set-PSReadLineKeyHandler -Chord 'Ctrl+w' -Function BackwardDeleteWord
        Set-PSReadLineKeyHandler -Chord 'Alt+d' -Function DeleteWord
        Set-PSReadLineKeyHandler -Chord 'Ctrl+LeftArrow' -Function BackwardWord
        Set-PSReadLineKeyHandler -Chord 'Ctrl+RightArrow' -Function ForwardWord
        Set-PSReadLineKeyHandler -Chord 'Ctrl+z' -Function Undo
        Set-PSReadLineKeyHandler -Chord 'Ctrl+y' -Function Redo

        Set-PSReadLineOption -AddToHistoryHandler {
            param([string]$line)
            $line -notmatch '(?i)(password|secret|token|apikey|connectionstring)'
        }

        Set-PredictionSource
    }
    catch {
        Write-Verbose "PSReadLine initialization was incomplete: $_"
    }
}

# ============================================================================
# 17. COMMAND COMPLETION
# ============================================================================

function Register-CustomCompletion {
    if (-not $script:isInteractiveShell) {
        return
    }

    $completionMap = @{
        git  = @('status', 'add', 'commit', 'push', 'pull', 'clone', 'checkout')
        npm  = @('install', 'start', 'run', 'test', 'build')
        deno = @('run', 'compile', 'test', 'lint', 'fmt', 'cache', 'info', 'doc', 'upgrade')
    }

    $completer = {
        param($wordToComplete, $commandAst, $cursorPosition)

        $command = $commandAst.CommandElements[0].Value

        if ($completionMap.ContainsKey($command)) {
            $completionMap[$command] |
                Where-Object { $_ -like "$wordToComplete*" } |
                ForEach-Object {
                    [System.Management.Automation.CompletionResult]::new(
                        $_, $_, 'ParameterValue', $_
                    )
                }
        }
    }.GetNewClosure()

    Register-ArgumentCompleter -Native -CommandName git, npm, deno -ScriptBlock $completer

    if (Get-Application dotnet) {
        Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
            param($wordToComplete, $commandAst, $cursorPosition)

            & dotnet complete --position $cursorPosition $commandAst.ToString() |
                ForEach-Object {
                    [System.Management.Automation.CompletionResult]::new(
                        $_, $_, 'ParameterValue', $_
                    )
                }
        }
    }
}

# ============================================================================
# 18. ZOXIDE
# ============================================================================
# Zoxide initialization is exclusively owned by zoxide-config.ps1.
# This profile does not initialize, install, configure, or update Zoxide.

# ============================================================================
# 19. HELP
# ============================================================================

function Show-Help {
    @'
HETFS PowerShell Profile 2.3.0
==============================

Profile:
  Edit-Profile       Open the all-hosts profile.
  ep                 Alias for Edit-Profile.
  Invoke-Profile     Validate and reload the current-host profile.
  Get-ProfileStatus  Display profile and environment status.
  Update-Profile     Explicitly update the repository profile.
  Update-PowerShell  Update PowerShell using the supported package manager.

Git:
  g                  Go to the GitHub directory.
  ga                 git add .
  gcommit            git commit -m <message>
  gcl                git clone
  gcom               git add .; git commit
  gpush              git push
  gpull              git pull
  gs                 git status
  lazyg              git add .; git commit; git push

Utilities:
  cpy                Copy text to the clipboard.
  df                 Show disk information.
  docs/dtop          Go to Documents/Desktop.
  ff                 Find files recursively.
  flushdns           Flush the DNS cache.
  grep               Search files or piped input.
  head/tail          Read file contents.
  k9/pkill           Stop processes by name.
  la/ll              List directory contents.
  mkcd               Create and enter a directory.
  nf/touch           Create or update a file.
  pgrep              Find processes.
  pst                Read clipboard contents.
  sed                Replace text in a file.
  sysinfo            Show system information.
  trash              Move an item to the system trash.
  unzip              Extract a ZIP archive.
  uptime             Show system uptime.
  which              Find command definitions and paths.

Administration:
  admin              Open an elevated PowerShell session.
  su                 Alias for admin.

Personal customization:
  Use HETFSCustom.ps1 or the all-hosts profile.
  Do not modify repository-managed configuration directly.
'@ | Write-Host
}

# ============================================================================
# 20. STARTUP
# ============================================================================

Initialize-PSReadLine
Register-CustomCompletion

if ($script:showHelpOnLaunch) {
    Show-Help
}
elseif ($script:isInteractiveShell) {
    Write-Host "Use 'Show-Help' to display help." -ForegroundColor Yellow
}

# ============================================================================
# PERSONAL CUSTOMIZATION POLICY
# ============================================================================
#
# Repository-managed configuration belongs in this file.
# Personal configuration belongs in HETFSCustom.ps1 or the all-hosts profile.
#
# Supported overrides:
#   $debug_Override
#   $repo_root_Override
#   $timeFilePath_Override
#   $updateInterval_Override
#   $show_help_Override
#   $EDITOR_Override
#
# HETFSCustom.ps1 is user-owned and must never be overwritten.
#
# ============================================================================
