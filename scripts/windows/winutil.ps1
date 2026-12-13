#Requires -Version 7.0

# Windows-only utilities.
if (-not $IsWindows) {
    return
}

function winutil {
    $uri = 'https://christitus.com/win'

    $scriptContent = Invoke-RestMethod -Uri $uri -ErrorAction Stop

    if ([string]::IsNullOrWhiteSpace([string]$scriptContent)) {
        throw "WinUtil returned an empty script from '$uri'."
    }

    $scriptBlock = [ScriptBlock]::Create([string]$scriptContent)

    & $scriptBlock @args
}

function winutildev {
    $override = Get-Command -Name 'WinUtilDev_Override' -ErrorAction SilentlyContinue

    if ($override) {
        & $override @args
        return
    }

    $uri = 'https://christitus.com/windev'

    $scriptContent = Invoke-RestMethod -Uri $uri -ErrorAction Stop

    if ([string]::IsNullOrWhiteSpace([string]$scriptContent)) {
        throw "WinUtil development endpoint returned an empty script from '$uri'."
    }

    $scriptBlock = [ScriptBlock]::Create([string]$scriptContent)

    & $scriptBlock @args
}

function windev {
    $repositoryUrl = 'https://github.com/ChrisTitusTech/winutil.git'
    $winutilRepo = Join-Path $HOME 'github\winutil'
    $compileScript = Join-Path $winutilRepo 'Compile.ps1'
    $compiledScript = Join-Path $winutilRepo 'winutil.ps1'

    # Locate Git.
    $git = Get-Command -Name 'git.exe' -CommandType Application -ErrorAction SilentlyContinue

    if (-not $git) {
        throw 'Git is required to clone the WinUtil repository. Install Git and try again.'
    }

    # Clone the repository only when it does not exist.
    if (-not (Test-Path -LiteralPath $winutilRepo -PathType Container)) {
        $repositoryParent = Split-Path -Path $winutilRepo -Parent

        if (-not (Test-Path -LiteralPath $repositoryParent -PathType Container)) {
            New-Item -ItemType Directory -Path $repositoryParent -Force |
                Out-Null
        }

        Write-Host 'Cloning the WinUtil repository...' -ForegroundColor Cyan

        & $git.Source clone $repositoryUrl $winutilRepo

        if ($LASTEXITCODE -ne 0) {
            throw "Failed to clone the WinUtil repository. Git exited with code $LASTEXITCODE."
        }
    }

    # Validate the local repository.
    if (-not (Test-Path -LiteralPath $compileScript -PathType Leaf)) {
        throw "WinUtil's Compile.ps1 was not found at '$compileScript'. Verify the local repository."
    }

    # Locate PowerShell 7.
    $pwsh = Get-Command -Name 'pwsh.exe' -CommandType Application -ErrorAction Stop

    # Compile the local repository.
    Write-Host 'Compiling WinUtil...' -ForegroundColor Cyan

    Push-Location -LiteralPath $winutilRepo

    try {
        & $compileScript

        if (-not $?) {
            throw 'WinUtil compilation failed.'
        }
    }
    finally {
        Pop-Location
    }

    # Validate the generated script.
    if (-not (Test-Path -LiteralPath $compiledScript -PathType Leaf)) {
        throw "WinUtil compilation did not create '$compiledScript'."
    }

    # Launch the compiled WinUtil script in a separate PowerShell 7 process.
    Write-Host 'Launching WinUtil...' -ForegroundColor Green

    Start-Process -FilePath $pwsh.Source -WorkingDirectory $winutilRepo -ArgumentList @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', "`"$compiledScript`""
    )
}
