# ============================================================================
# Version 2.0.0 - HETFS PowerShell Profile
# Repository: https://github.com/hetfs/powershell-profile
# ----------------------------------------------------------------------------
# 1. INITIALIZATION AND CUSTOM PROFILE
# ============================================================================

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw 'HETFS PowerShell Profile requires PowerShell 7.0 or later.'
}

# Resolve profile root
$script:ProfileRoot = if ($PSScriptRoot) {
    $PSScriptRoot
}
else {
    Split-Path -Path $PROFILE.CurrentUserCurrentHost -Parent
}

# Locate and load optional HETFSCustom.ps1
$script:CustomProfile = Join-Path -Path $script:ProfileRoot -ChildPath 'HETFSCustom.ps1'

if (Test-Path -Path $script:CustomProfile -PathType Leaf) {
    . $script:CustomProfile
}


# ============================================================================
# 2. ENVIRONMENT DETECTION AND PROFILE HELPERS
# ============================================================================

# Test-InteractiveShell
function Test-InteractiveShell {
    try {
        $Host.Name -eq 'ConsoleHost' -and
            -not [Console]::IsInputRedirected -and
            -not [Console]::IsOutputRedirected
    }
    catch {
        $false
    }
}

# Get-ProfileDir
function Get-ProfileDir {
    Split-Path -Path $PROFILE.CurrentUserCurrentHost -Parent
}

# Test-Command
function Test-Command {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $null -ne (Get-Command -Name $Name -ErrorAction SilentlyContinue)
}

# Save-UriToFile
function Save-UriToFile {
    param(
        [Parameter(Mandatory)][uri]$Uri,
        [Parameter(Mandatory)][string]$OutFile
    )

    Invoke-WebRequest -Uri $Uri -OutFile $OutFile -ErrorAction Stop
}

# Get-UriContent
function Get-UriContent {
    param([Parameter(Mandatory)][uri]$Uri)

    (Invoke-WebRequest -Uri $Uri -ErrorAction Stop).Content
}


# ============================================================================
# 3. PROFILE CONFIGURATION
# ============================================================================

# Interactive shell detection
$isInteractiveShell = Test-InteractiveShell

# Debug configuration
$debug = if ($null -ne $debug_Override) {
    [bool]$debug_Override
}
else {
    $false
}

# Repository configuration
$repo_root = if ($repo_root_Override) {
    $repo_root_Override
}
else {
    'https://raw.githubusercontent.com/hetfs'
}

# Profile directory
$profileDir = Get-ProfileDir

# Update timestamp configuration
$timeFilePath = if ($timeFilePath_Override) {
    $timeFilePath_Override
}
else {
    Join-Path $profileDir 'LastExecutionTime.txt'
}

# Update interval
$updateInterval = if ($null -ne $updateInterval_Override) {
    [int]$updateInterval_Override
}
else {
    7
}

# Help configuration
$showHelpOnLaunch = if ($null -ne $show_help_Override) {
    [bool]$show_help_Override
}
else {
    $false
}


# ============================================================================
# 4. DEBUGGING
# ============================================================================

# Debug-Message
function Debug-Message {
    if (Get-Command -Name 'Debug-Message_Override' -ErrorAction SilentlyContinue) {
        Debug-Message_Override
        return
    }

    Write-Host '#######################################' -ForegroundColor Red
    Write-Host '#           Debug mode enabled        #' -ForegroundColor Red
    Write-Host '#          ONLY FOR DEVELOPMENT       #' -ForegroundColor Red
    Write-Host '#       Run Update-Profile to reset   #' -ForegroundColor Red
    Write-Host '#######################################' -ForegroundColor Red
}

# Initialize debug mode
if ($debug) {
    Debug-Message
}


# ============================================================================
# 5. PROFILE UPDATE MANAGEMENT
# ============================================================================

# Test-ProfileUpdateDue
function Test-ProfileUpdateDue {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [int]$IntervalDays
    )

    if ($IntervalDays -lt 0 -or -not (Test-Path -Path $Path -PathType Leaf)) {
        return $true
    }

    $rawDate = (Get-Content -Path $Path -Raw -ErrorAction SilentlyContinue).Trim()

    if ([string]::IsNullOrWhiteSpace($rawDate)) {
        return $true
    }

    $lastRun = [datetime]::MinValue

    if (-not [datetime]::TryParseExact(
            $rawDate,
            'yyyy-MM-dd',
            [Globalization.CultureInfo]::InvariantCulture,
            [Globalization.DateTimeStyles]::None,
            [ref]$lastRun
        )) {
        return $true
    }

    return ((Get-Date).Date - $lastRun.Date).TotalDays -ge $IntervalDays
}

# Test-ProfileIsSymlink
function Test-ProfileIsSymlink {
    $profileItem = Get-Item -LiteralPath $PROFILE.CurrentUserCurrentHost -Force -ErrorAction SilentlyContinue

    return $profileItem -and $profileItem.LinkType -eq 'SymbolicLink'
}

# Update-Profile
function Update-Profile {
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([bool])]
    param(
        [switch]$Force
    )

    if (Get-Command -Name 'Update-Profile_Override' -ErrorAction SilentlyContinue) {
        Update-Profile_Override @PSBoundParameters
        return $true
    }

    $url = "$repo_root/powershell-profile/main/Microsoft.PowerShell_profile.ps1"
    $target = $PROFILE.CurrentUserCurrentHost
    $tempFile = Join-Path ([IO.Path]::GetTempPath()) "Microsoft.PowerShell_profile.$PID.$([guid]::NewGuid().ToString('N')).ps1"

    try {
        if (Test-ProfileIsSymlink) {
            Write-Warning 'The managed profile is a symbolic link. Update the linked source instead.'
            return $false
        }

        if (-not $PSCmdlet.ShouldProcess($target, 'Update PowerShell profile')) {
            return $true
        }

        Save-UriToFile -Uri $url -OutFile $tempFile

        $targetExists = Test-Path -Path $target -PathType Leaf

        $oldHash = if ($targetExists) {
            (Get-FileHash -Path $target).Hash
        }
        else {
            $null
        }

        $newHash = (Get-FileHash -Path $tempFile).Hash

        if (-not $Force -and $targetExists -and $oldHash -eq $newHash) {
            if ($isInteractiveShell) {
                Write-Host 'Profile is up to date.' -ForegroundColor Green
            }

            return $true
        }

        $targetDir = Split-Path -Path $target -Parent

        if (-not (Test-Path -Path $targetDir)) {
            New-Item -Path $targetDir -ItemType Directory -Force | Out-Null
        }

        Copy-Item -Path $tempFile -Destination $target -Force
        Write-Host 'Profile has been updated. Restart your shell to use the new version.' -ForegroundColor Magenta
        return $true
    }
    catch {
        Write-Warning "Unable to check for profile updates: $_"
        return $false
    }
    finally {
        Remove-Item -Path $tempFile -ErrorAction SilentlyContinue
    }
}

# Invoke-ScheduledProfileUpdate
function Invoke-ScheduledProfileUpdate {
    if (
        $debug -or
        -not $isInteractiveShell -or
        (Test-ProfileIsSymlink) -or
        -not (Test-ProfileUpdateDue -Path $timeFilePath -IntervalDays $updateInterval)
    ) {
        return
    }

    if (Update-Profile) {
        $timeDir = Split-Path -Path $timeFilePath -Parent

        if (-not (Test-Path -Path $timeDir)) {
            New-Item -Path $timeDir -ItemType Directory -Force | Out-Null
        }

        Get-Date -Format 'yyyy-MM-dd' | Set-Content -Path $timeFilePath
    }
}


# ============================================================================
# 6. POWERSHELL UPDATE AND CACHE MANAGEMENT
# ============================================================================

# Update-PowerShell
function Update-PowerShell {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (Get-Command -Name 'Update-PowerShell_Override' -ErrorAction SilentlyContinue) {
        Update-PowerShell_Override @PSBoundParameters
        return
    }

    $manager = if ($IsWindows -and (Test-Command winget)) {
        'winget'
    }
    elseif ($IsMacOS -and (Test-Command brew)) {
        'brew'
    }
    else {
        $null
    }

    if (-not $manager) {
        Write-Warning 'Use your operating system package manager to update PowerShell.'
        return
    }

    if (-not $PSCmdlet.ShouldProcess('PowerShell', 'Upgrade to the latest release')) {
        return
    }

    if ($manager -eq 'winget') {
        winget upgrade --id Microsoft.PowerShell --exact --accept-source-agreements --accept-package-agreements
    }
    else {
        brew upgrade --cask powershell
    }

    if ($LASTEXITCODE -ne 0) {
        Write-Error "$manager failed to update PowerShell. Exit code: $LASTEXITCODE"
        return
    }

    Write-Host 'PowerShell has been updated. Restart your shell to use the new version.' -ForegroundColor Magenta
}

# Clear-Cache
function Clear-Cache {
    if (Get-Command -Name 'Clear-Cache_Override' -ErrorAction SilentlyContinue) {
        Clear-Cache_Override @PSBoundParameters
        return
    }

    Write-Warning 'No safe, shared PowerShell cache directory exists across Windows, Linux, and macOS. Define Clear-Cache_Override in HETFSCustom.ps1 for your preferred cache locations.'
}


# ============================================================================
# 7. OPTIONAL MODULES AND EDITOR CONFIGURATION
# ============================================================================

# Initialize-OptionalModule
function Initialize-OptionalModule {
    if (-not $isInteractiveShell) {
        return
    }

    if (Get-Module -ListAvailable -Name Terminal-Icons) {
        Import-Module -Name Terminal-Icons -ErrorAction SilentlyContinue
    }
    elseif ($isInteractiveShell) {
        Write-Warning 'Terminal-Icons module is not installed. Run setup.ps1 to install dependencies.'
    }

    if ($IsWindows -and $env:ChocolateyInstall) {
        $chocolateyProfile = Join-Path $env:ChocolateyInstall 'helpers/chocolateyProfile.psm1'
        if (Test-Path -LiteralPath $chocolateyProfile -PathType Leaf) {
            Import-Module $chocolateyProfile -ErrorAction SilentlyContinue
        }
    }
}

# Resolve-Editor
function Resolve-Editor {
    foreach ($editor in $EDITOR_Override, $env:VISUAL, $env:EDITOR) {
        if ($editor -and (Test-Command $editor)) {
            return $editor
        }
    }

    foreach ($candidate in 'nvim', 'vim', 'vi', 'code', 'codium', 'nano', 'micro', 'notepad++', 'notepad') {
        if (Test-Command $candidate) {
            return $candidate
        }
    }

    return $null
}

# Initialize optional modules
Initialize-OptionalModule

# Detect administrator privileges
$isAdmin = if ($IsWindows) {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
else {
    [Environment]::UserName -eq 'root'
}

# Configure default editor
$EDITOR = Resolve-Editor

# Provide vim as an alias only when Neovim is the selected editor and Vim is absent.
if ($EDITOR -eq 'nvim' -and -not (Test-Command vim)) {
    Set-Alias -Name vim -Value nvim -Force
}

# Set console title
if ($isInteractiveShell) {
    try {
        $adminSuffix = if ($isAdmin) {
            ' [ADMIN]'
        }
        else {
            ''
        }

        $Host.UI.RawUI.WindowTitle = "PowerShell $($PSVersionTable.PSVersion)$adminSuffix"
    }
    catch {
        Write-Verbose "Unable to set console title: $_"
    }
}


# ============================================================================
# 8. PROMPT CONFIGURATION
# ============================================================================

# Configure PowerShell prompt
function prompt {
    $marker = if ($isAdmin) {
        '#'
    }
    else {
        '$'
    }

    "[$(Get-Location)] $marker "
}


# ============================================================================
# 9. PROFILE MANAGEMENT COMMANDS
# ============================================================================

# Edit-Profile
function Edit-Profile {
    $path = $PROFILE.CurrentUserAllHosts
    $directory = Split-Path -Path $path -Parent

    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        New-Item -Path $directory -ItemType Directory -Force | Out-Null
        New-Item -Path $path -ItemType File -Force | Out-Null
    }

    if (-not $EDITOR) {
        throw 'No supported editor was found. Set $env:EDITOR or $EDITOR_Override.'
    }

    & $EDITOR $path
}

# ep alias
Set-Alias -Name ep -Value Edit-Profile -Force

# Invoke-Profile
function Invoke-Profile {
    . $PROFILE.CurrentUserCurrentHost
}


# ============================================================================
# 10. FILESYSTEM AND DIRECTORY UTILITIES
# ============================================================================

# touch
function touch {
    param(
        [Parameter(Mandatory)]
        [string]$File
    )

    if (Test-Path -Path $File) {
        (Get-Item -Path $File).LastWriteTime = Get-Date
    }
    else {
        New-Item -Path $File -ItemType File -Force | Out-Null
    }
}

# mkcd
function mkcd {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    New-Item -Path $Path -ItemType Directory -Force | Out-Null
    Set-Location -Path $Path
}

# ff
function ff {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-ChildItem -Recurse -Filter "*$Name*" -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty FullName
}

# unzip
function unzip {
    param(
        [Parameter(Mandatory)]
        [string]$File
    )

    if (-not (Test-Path -Path $File -PathType Leaf)) {
        Write-Error "File not found: $File"
        return
    }

    Expand-Archive -Path $File -DestinationPath (Get-Location) -Force
}

# nf
function nf {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    New-Item -ItemType File -Path . -Name $Name -Force | Out-Null
}

# trash
function trash {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$Path)

    $item = Get-Item -LiteralPath $Path -ErrorAction Stop
    $fullPath = $item.FullName

    if (-not $PSCmdlet.ShouldProcess($fullPath, 'Move to trash')) {
        return
    }

    if ($IsWindows) {
        $parentPath = if ($item.PSIsContainer) { $item.Parent.FullName } else { $item.DirectoryName }
        if (-not $parentPath) { Write-Error 'Cannot move a filesystem root to the Recycle Bin.'; return }
        $shell = New-Object -ComObject 'Shell.Application'
        $folder = $shell.NameSpace($parentPath)
        $shellItem = $folder.ParseName($item.Name)
        if ($shellItem) { $shellItem.InvokeVerb('delete') }
        else { Write-Error "Could not move item to Recycle Bin: $fullPath" }
    }
    elseif ($IsMacOS -and (Get-Command trash -CommandType Application -ErrorAction SilentlyContinue)) {
        & (Get-Command trash -CommandType Application).Source "$fullPath"
    }
    elseif ($IsMacOS -and (Test-Command osascript)) {
        $escapedPath = $fullPath.Replace('\', '\\').Replace('"', '\"')
        osascript -e "tell application \"Finder\" to delete POSIX file \"$escapedPath\""
    }
    elseif ($IsLinux -and (Test-Command gio)) {
        gio trash -- "$fullPath"
    }
    elseif ($IsLinux -and (Test-Command trash-put)) {
        trash-put -- "$fullPath"
    }
    else {
        Write-Warning 'No supported trash utility is installed. Nothing was deleted.'
    }
}

# docs
function docs {
    $path = [Environment]::GetFolderPath('MyDocuments')
    if (-not $path -or -not (Test-Path -LiteralPath $path)) { $path = Join-Path $HOME 'Documents' }
    if (Test-Path -LiteralPath $path) { Set-Location -LiteralPath $path }
    else { Write-Warning 'Documents directory was not found.' }
}

# dtop
function dtop {
    $path = [Environment]::GetFolderPath('Desktop')
    if (-not $path -or -not (Test-Path -LiteralPath $path)) { $path = Join-Path $HOME 'Desktop' }
    if (Test-Path -LiteralPath $path) { Set-Location -LiteralPath $path }
    else { Write-Warning 'Desktop directory was not found.' }
}


# ============================================================================
# 11. SYSTEM AND PROCESS UTILITIES
# ============================================================================

# pubip
function pubip {
    (Get-UriContent -Uri 'https://ifconfig.me/ip').Trim()
}

# admin
function admin {
    $cwd = (Get-Location).Path

    if ($IsWindows) {
        $arguments = @('-NoExit')
        if ($args.Count) { $arguments += @('-Command', ($args -join ' ')) }
        if (Test-Command wt) {
            Start-Process wt -Verb RunAs -ArgumentList (@('-d', $cwd, 'pwsh') + $arguments)
        }
        else {
            Start-Process pwsh -Verb RunAs -WorkingDirectory $cwd -ArgumentList $arguments
        }
        return
    }

    if (-not (Test-Command sudo)) {
        Write-Warning 'sudo is required to start an elevated PowerShell session.'
        return
    }

    $arguments = @('-NoExit', '-WorkingDirectory', $cwd)
    if ($args.Count) { $arguments += @('-Command', ($args -join ' ')) }
    sudo pwsh @arguments
}

# su alias
Set-Alias -Name su -Value admin -Force

# uptime
function uptime {
    (Get-Uptime) | Select-Object Days, Hours, Minutes, Seconds
}

# pkill
function pkill {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Process -Name $Name -ErrorAction SilentlyContinue |
        Stop-Process -Force
}

# pgrep
function pgrep {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Process -Name $Name -ErrorAction SilentlyContinue
}

# k9
function k9 {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    pkill $Name
}

# sysinfo
function sysinfo {
    if ($IsWindows) {
        Get-ComputerInfo
    }
    else {
        [pscustomobject]@{
            ComputerName = [Environment]::MachineName
            User         = [Environment]::UserName
            OS           = [Runtime.InteropServices.RuntimeInformation]::OSDescription
            Architecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture
            PowerShell   = $PSVersionTable.PSVersion.ToString()
        }
    }
}

# flushdns
function flushdns {
    if ($IsWindows) {
        Clear-DnsClientCache
    }
    elseif (-not $isAdmin -and -not (Test-Command sudo)) {
        Write-Warning 'Run this command as root or install sudo to flush the DNS cache.'
        return
    }
    elseif ($IsMacOS) {
        if ($isAdmin) { dscacheutil -flushcache; killall -HUP mDNSResponder }
        else { sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder }
    }
    elseif (Test-Command resolvectl) {
        if ($isAdmin) { resolvectl flush-caches } else { sudo resolvectl flush-caches }
    }
    elseif (Test-Command systemd-resolve) {
        if ($isAdmin) { systemd-resolve --flush-caches } else { sudo systemd-resolve --flush-caches }
    }
    elseif (Test-Command nscd) {
        if ($isAdmin) { nscd -i hosts } else { sudo nscd -i hosts }
    }
    else {
        Write-Warning 'No supported DNS cache service was detected.'
        return
    }

    if ($LASTEXITCODE -eq 0 -or $IsWindows) { Write-Host 'DNS cache flush requested.' }
}

# df
function df {
    if ($IsWindows) { Get-Volume }
    else { & (Get-Command df -CommandType Application -ErrorAction Stop).Source -h }
}


# ============================================================================
# 12. TEXT AND ENVIRONMENT UTILITIES
# ============================================================================

# grep
function grep {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Pattern,

        [Parameter(Position = 1)]
        [string]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject
    )

    begin {
        $pipelineInput = [System.Collections.Generic.List[object]]::new()
    }

    process {
        if ($PSBoundParameters.ContainsKey('InputObject')) {
            $pipelineInput.Add($InputObject)
        }
    }

    end {
        if ($Path) {
            Get-ChildItem -Path $Path -Recurse -File -ErrorAction SilentlyContinue |
                Select-String -Pattern $Pattern
        }
        elseif ($pipelineInput.Count -gt 0) {
            $pipelineInput | Select-String -Pattern $Pattern
        }
        else {
            Write-Error 'Usage: grep <pattern> [path] or pipe input to grep'
        }
    }
}

# sed
function sed {
    param(
        [Parameter(Mandatory)]
        [string]$File,

        [Parameter(Mandatory)]
        [string]$Find,

        [Parameter(Mandatory)]
        [string]$Replace
    )

    (Get-Content -LiteralPath $File -Raw).Replace($Find, $Replace) |
        Set-Content -LiteralPath $File
}

# which
function which {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Command -Name $Name |
        Select-Object -ExpandProperty Definition
}

# export
function export {
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [string]$Value
    )

    Set-Item -Path "env:$Name" -Value $Value -Force
}

# head
function head {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [int]$n = 10
    )

    Get-Content -Path $Path -Head $n
}

# tail
function tail {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [int]$n = 10,

        [switch]$f
    )

    Get-Content -Path $Path -Tail $n -Wait:$f
}


# ============================================================================
# 13. DIRECTORY LISTING UTILITIES
# ============================================================================

# la
function la {
    Get-ChildItem | Format-Table -AutoSize
}

# ll
function ll {
    Get-ChildItem -Force | Format-Table -AutoSize
}


# ============================================================================
# 14. GIT SHORTCUTS
# ============================================================================

# gs
function gs {
    git status
}

# ga
function ga {
    git add .
}

# gc
function gc {
    git commit -m ($args -join ' ')
}

# gpush
function gpush {
    git push @args
}

# gpull
function gpull {
    git pull @args
}

# gcl
function gcl {
    git clone @args
}

# g
function g {
    if (Get-Command __zoxide_z -ErrorAction SilentlyContinue) {
        __zoxide_z github
    }
    elseif (Test-Path -LiteralPath (Join-Path $HOME 'github')) {
        Set-Location -LiteralPath (Join-Path $HOME 'github')
    }
}

# gcom
function gcom {
    git add .
    git commit -m ($args -join ' ')
}

# lazyg
function lazyg {
    git add .
    git commit -m ($args -join ' ')
    git push
}


# ============================================================================
# 15. CLIPBOARD UTILITIES
# ============================================================================

# cpy
function cpy {
    $text = $args -join ' '
    if ($IsWindows) { Set-Clipboard -Value $text }
    elseif ($IsMacOS -and (Test-Command pbcopy)) { $text | pbcopy }
    elseif ($IsLinux -and (Test-Command wl-copy)) { $text | wl-copy }
    elseif ($IsLinux -and (Test-Command xclip)) { $text | xclip -selection clipboard }
    elseif ($IsLinux -and (Test-Command xsel)) { $text | xsel --clipboard --input }
    else { Write-Warning 'No supported clipboard utility is available.' }
}

# pst
function pst {
    if ($IsWindows) { Get-Clipboard }
    elseif ($IsMacOS -and (Test-Command pbpaste)) { pbpaste }
    elseif ($IsLinux -and (Test-Command wl-paste)) { wl-paste }
    elseif ($IsLinux -and (Test-Command xclip)) { xclip -selection clipboard -o }
    elseif ($IsLinux -and (Test-Command xsel)) { xsel --clipboard --output }
    else { Write-Warning 'No supported clipboard utility is available.' }
}


# ============================================================================
# 16. PSREADLINE CONFIGURATION
# ============================================================================

# Set-PredictionSource
function Set-PredictionSource {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (Get-Command -Name 'Set-PredictionSource_Override' -ErrorAction SilentlyContinue) {
        Set-PredictionSource_Override
        return
    }

    if ($PSCmdlet.ShouldProcess('PSReadLine', 'Set prediction source')) {
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin -MaximumHistoryCount 10000
    }
}

# Initialize-PSReadLine
function Initialize-PSReadLine {
    if (-not $isInteractiveShell -or -not (Get-Module -ListAvailable -Name PSReadLine)) {
        return
    }

    $options = @{
        EditMode                      = 'Windows'
        HistoryNoDuplicates           = $true
        HistorySearchCursorMovesToEnd = $true
        PredictionSource              = 'History'
        PredictionViewStyle           = 'ListView'
        BellStyle                     = 'None'
        Colors                        = @{
            Command   = '#87CEEB'
            Parameter = '#98FB98'
            Operator  = '#FFB6C1'
            Variable  = '#DDA0DD'
            String    = '#FFDAB9'
            Number    = '#B0E0E6'
            Type      = '#F0E68C'
            Comment   = '#D3D3D3'
            Keyword   = '#8367c7'
            Error     = '#FF6347'
        }
    }

    try { Set-PSReadLineOption @options }
    catch { Write-Verbose "Some PSReadLine options were unavailable: $_" }

    try {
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
    catch { Write-Verbose "PSReadLine initialization was incomplete: $_" }
}


# ============================================================================
# 17. COMMAND COMPLETION
# ============================================================================

# Register-CustomCompletion
function Register-CustomCompletion {
    if (-not $isInteractiveShell) {
        return
    }

    $completionMap = @{
        git  = @('status', 'add', 'commit', 'push', 'pull', 'clone', 'checkout')
        npm  = @('install', 'start', 'run', 'test', 'build')
        deno = @('run', 'compile', 'bundle', 'test', 'lint', 'fmt', 'cache', 'info', 'doc', 'upgrade')
    }

    $nativeCompletion = {
        param(
            $wordToComplete,
            $commandAst,
            $cursorPosition
        )

        $null = $cursorPosition

        $command = $commandAst.CommandElements[0].Value

        if ($completionMap.ContainsKey($command)) {
            $completionMap[$command] |
                Where-Object { $_ -like "$wordToComplete*" } |
                ForEach-Object {
                    [System.Management.Automation.CompletionResult]::new(
                        $_,
                        $_,
                        'ParameterValue',
                        $_
                    )
                }
        }
    }.GetNewClosure()

    Register-ArgumentCompleter `
        -Native `
        -CommandName git, npm, deno `
        -ScriptBlock $nativeCompletion

    if (Test-Command dotnet) {
        Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
            param(
                $wordToComplete,
                $commandAst,
                $cursorPosition
            )

            $null = $wordToComplete

            dotnet complete --position $cursorPosition $commandAst.ToString() |
                ForEach-Object {
                    [System.Management.Automation.CompletionResult]::new(
                        $_,
                        $_,
                        'ParameterValue',
                        $_
                    )
                }
        }
    }
}


# ============================================================================
# 18. ZOXIDE INITIALIZATION
# ============================================================================

# Initialize zoxide
if ($isInteractiveShell -and (Test-Command zoxide)) {
    Invoke-Expression (& { (zoxide init --cmd z powershell | Out-String) })
}
elseif ($isInteractiveShell) {
    Write-Warning 'zoxide is not installed. Run setup.ps1 to install dependencies.'
}


# ============================================================================
# 19. PROFILE HELP
# ============================================================================

# Show-Help
function Show-Help {
    @'
PowerShell Profile Help
=======================

Profile:
  Edit-Profile       Open the current user's all-hosts profile for editing.
  Invoke-Profile     Reload this profile in the current session.
  Update-Profile     Check for profile updates.
  Update-PowerShell  Update PowerShell with the platform package manager.

Git:
  g                  Go to the GitHub directory with zoxide fallback.
  ga                 git add .
  gc <message>       git commit -m <message>
  gcl <repo>         git clone <repo>
  gcom <message>     git add .; git commit -m <message>
  gp/gpush           git push
  gpull              git pull
  gs                 git status
  lazyg <message>    git add .; git commit -m <message>; git push

Shortcuts:
  cpy <text>         Copy text to the clipboard.
  df                 Show disk or volume information.
  docs/dtop          Go to Documents/Desktop.
  ff <name>          Find files recursively by name.
  flushdns           Request a DNS cache flush.
  grep <regex> [p]   Search files or piped input.
  head/tail          Show the first or last lines of a file.
  k9/pkill <name>    Kill processes by name.
  la/ll              List visible/all files.
  mkcd <dir>         Create and enter a directory.
  nf/touch <file>    Create a file.
  pgrep <name>       Find processes by name.
  pst                Paste clipboard text.
  sed <f> <a> <b>    Replace text in a file.
  sysinfo            Show system information.
  unzip <file>       Extract a zip file here.
  uptime             Show system uptime.
  which <name>       Show command path.
  windev             Compile and run the local WinUtil checkout.
  winutil            Run the latest WinUtil release script.
  winutildev         Run the latest WinUtil prerelease script.
'@ | Write-Host
}


# ============================================================================
# 20. PROFILE STARTUP
# ============================================================================

# Register Git push alias
Set-Alias -Name gp -Value gpush -Force

# Initialize PSReadLine
Initialize-PSReadLine

# Register custom completions
Register-CustomCompletion

# Display help or startup hint
if ($showHelpOnLaunch) {
    Show-Help
}
elseif ($isInteractiveShell) {
    Write-Host "Use 'Show-Help' to display help" -ForegroundColor Yellow
}

# ============================================================
# PERSONAL CUSTOMIZATION
# ============================================================
#
# Do not edit Microsoft.PowerShell_profile.ps1 directly.
# This file is maintained and updated by the repository.
#
# Add personal customizations using either method:
#
# 1. Run Edit-Profile or ep to edit your all-hosts profile.
#
# 2. Create HETFSCustom.ps1 beside Microsoft.PowerShell_profile.ps1.
#    This file is loaded before the profile processes override
#    variables and functions.
#
# Keep personal customizations separate from repository-managed
# configuration to avoid losing changes during updates.
#
# ============================================================

