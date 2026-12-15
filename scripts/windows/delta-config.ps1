#!/usr/bin/env pwsh
#Requires -Version 7.0

<#
.SYNOPSIS
    Configures Delta as the global Git pager.

.DESCRIPTION
    Manages the Delta-specific Git integration settings declared in this
    script.

    This script does not install Git or Delta. Both must be installed
    separately.

    The script exclusively manages these 13 global Git settings:

      - core.pager
      - interactive.diffFilter
      - delta.navigate
      - delta.line-numbers
      - delta.side-by-side
      - delta.syntax-theme
      - delta.features
      - pager.log
      - pager.diff
      - pager.show
      - delta.decorations.commit-decoration-style
      - delta.decorations.file-style
      - delta.decorations.file-decoration-style

    Existing conflicting values are preserved unless -Force is supplied.

    -Reset removes only settings whose current values match the managed
    defaults. Unrelated or conflicting values are preserved.

    The script does not replace .gitconfig, modify repository-local Git
    configuration, or modify PowerShell profile files.

.PARAMETER CheckOnly
    Inspects Delta and the managed Git settings without making changes.

.PARAMETER Force
    Replaces conflicting values for the managed settings.

.PARAMETER Reset
    Removes managed settings only when their current values match the
    defaults declared in this script.

.PARAMETER Quiet
    Suppresses informational and success messages.

.PARAMETER Help
    Displays usage information.

.EXAMPLE
    .\delta-config.ps1

    Applies the Delta Git integration.

.EXAMPLE
    .\delta-config.ps1 -CheckOnly

    Checks Delta availability and the managed Git settings.

.EXAMPLE
    .\delta-config.ps1 -Force

    Replaces conflicting values for the managed settings.

.EXAMPLE
    .\delta-config.ps1 -Reset

    Removes settings that match the managed defaults.

.EXAMPLE
    .\delta-config.ps1 -WhatIf

    Shows the configuration changes that would be made.

.NOTES
    Author: Fredaw Lomdo
    Repository: https://github.com/hetfs/powershell-profile
    Platform: Windows
    PowerShell: 7.0+

    Delta:
    https://github.com/dandavison/delta

    Git configuration documentation:
    https://git-scm.com/docs/git-config
#>

[CmdletBinding(
    SupportsShouldProcess,
    ConfirmImpact = 'Medium'
)]
param(
    [switch]$CheckOnly,

    [switch]$Force,

    [switch]$Reset,

    [switch]$Quiet,

    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================================
# 1. Script configuration
# ============================================================================

$script:QuietMode = $Quiet.IsPresent
$script:GitCommand = $null
$script:DeltaCommand = $null
$script:InitialSettings = @{}

# All 13 Delta settings are exclusively owned by this script.
$script:ManagedSettings = [ordered]@{
    'core.pager'                                  = 'delta'
    'interactive.diffFilter'                      = 'delta --color-only'

    'delta.navigate'                             = 'true'
    'delta.line-numbers'                          = 'true'
    'delta.side-by-side'                          = 'true'
    'delta.syntax-theme'                          = 'Monokai Extended'
    'delta.features'                             = 'decorations'

    'pager.log'                                   = 'delta'
    'pager.diff'                                  = 'delta'
    'pager.show'                                  = 'delta'

    'delta.decorations.commit-decoration-style'   = 'bold yellow box ul'
    'delta.decorations.file-style'                = 'bold yellow'
    'delta.decorations.file-decoration-style'     = 'none'
}

# ============================================================================
# 2. Help
# ============================================================================

if ($Help) {
    Get-Help -Name $PSCommandPath -Detailed
    return
}

# ============================================================================
# 3. Validate parameters and platform
# ============================================================================

if ($CheckOnly -and $Reset) {
    throw 'The -CheckOnly and -Reset parameters cannot be used together.'
}

if ($CheckOnly -and $Force) {
    throw 'The -CheckOnly and -Force parameters cannot be used together.'
}

if ($Force -and $Reset) {
    throw 'The -Force and -Reset parameters cannot be used together.'
}

if (-not $IsWindows) {
    throw 'This configuration script currently supports Windows only.'
}

# ============================================================================
# 4. Logging
# ============================================================================

function Write-DeltaInfo {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $script:QuietMode) {
        Write-Host "[INFO] $Message" -ForegroundColor Cyan
    }
}

function Write-DeltaSuccess {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $script:QuietMode) {
        Write-Host "[OK]   $Message" -ForegroundColor Green
    }
}

function Write-DeltaWarning {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $script:QuietMode) {
        Write-Host "[WARN] $Message" -ForegroundColor Yellow
    }
}

function Write-DeltaFailure {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

# ============================================================================
# 5. Command detection
# ============================================================================

function Get-DeltaApplication {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    Get-Command -Name $Name `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

# ============================================================================
# 6. Git configuration helpers
# ============================================================================

function Get-DeltaGitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key
    )

    $output = @(
        & $script:GitCommand.Source config --global --get-all $Key 2>$null
    )

    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 0) {
        return $output
    }

    # Git returns exit code 1 when the key does not exist.
    if ($exitCode -eq 1) {
        return @()
    }

    throw "Unable to read Git setting '$Key'. Git exit code: $exitCode"
}

function Set-DeltaGitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Value
    )

    & $script:GitCommand.Source config `
        --global `
        --replace-all `
        $Key `
        $Value

    $exitCode = $LASTEXITCODE

    if ($exitCode -ne 0) {
        throw "Failed to configure Git setting '$Key'. Git exit code: $exitCode"
    }
}

function Remove-DeltaGitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Key
    )

    & $script:GitCommand.Source config `
        --global `
        --unset-all `
        $Key

    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 0) {
        return
    }

    # Git returns 5 when no matching key exists.
    if ($exitCode -eq 5) {
        return
    }

    throw "Failed to remove Git setting '$Key'. Git exit code: $exitCode"
}

# ============================================================================
# 7. Configuration comparison helpers
# ============================================================================

function Test-DeltaValuesMatch {
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()]
        [string[]]$CurrentValues = @(),

        [Parameter(Mandatory)]
        [string]$ExpectedValue
    )

    if ($CurrentValues.Count -eq 0) {
        return $false
    }

    foreach ($value in $CurrentValues) {
        if ($value -cne $ExpectedValue) {
            return $false
        }
    }

    return $true
}

function Test-DeltaSingleValue {
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()]
        [string[]]$CurrentValues = @(),

        [Parameter(Mandatory)]
        [string]$ExpectedValue
    )

    return (
        $CurrentValues.Count -eq 1 -and
        $CurrentValues[0] -ceq $ExpectedValue
    )
}

function Test-DeltaValuesUnchanged {
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()]
        [string[]]$OriginalValues = @(),

        [AllowEmptyCollection()]
        [string[]]$CurrentValues = @()
    )

    if ($OriginalValues.Count -ne $CurrentValues.Count) {
        return $false
    }

    if ($OriginalValues.Count -eq 0) {
        return $true
    }

    $differences = @(
        Compare-Object `
            -ReferenceObject $OriginalValues `
            -DifferenceObject $CurrentValues `
            -CaseSensitive
    )

    return ($differences.Count -eq 0)
}

# ============================================================================
# 8. Validate Git and Delta availability
# ============================================================================

Write-DeltaInfo 'Checking Git and Delta availability...'

$script:GitCommand = Get-DeltaApplication -Name 'git'

if ($null -eq $script:GitCommand) {
    throw 'Git was not found. Install Git before configuring Delta.'
}

$gitVersion = @(
    & $script:GitCommand.Source --version 2>&1
)

$gitExitCode = $LASTEXITCODE

if ($gitExitCode -ne 0) {
    throw "Git version verification failed. Exit code: $gitExitCode"
}

$script:DeltaCommand = Get-DeltaApplication -Name 'delta'
$deltaVersion = @()

# Reset only removes Git settings. It does not require Delta to be installed.
if (-not $Reset) {
    if ($null -eq $script:DeltaCommand) {
        throw @'
Delta was not found.

Install Delta separately, make sure it is available on PATH, and run
this script again.

No Git configuration changes were made.
'@
    }

    $deltaVersion = @(
        & $script:DeltaCommand.Source --version 2>&1
    )

    $deltaExitCode = $LASTEXITCODE

    if ($deltaExitCode -ne 0) {
        throw "Delta version verification failed. Exit code: $deltaExitCode"
    }
}

Write-DeltaSuccess ($gitVersion -join ' ')

if ($script:DeltaCommand) {
    Write-DeltaSuccess 'Delta is available.'

    if ($deltaVersion.Count -gt 0) {
        Write-DeltaInfo ($deltaVersion -join ' ')
    }
}
else {
    Write-DeltaWarning 'Delta is not available on PATH. This is acceptable for -Reset.'
}

# ============================================================================
# 9. Inspect current configuration
# ============================================================================

Write-DeltaInfo 'Inspecting global Git configuration...'

foreach ($setting in $script:ManagedSettings.GetEnumerator()) {
    $key = [string]$setting.Key

    $values = @(
        Get-DeltaGitConfig -Key $key
    )

    $script:InitialSettings[$key] = [pscustomobject]@{
        Values   = [string[]]$values
        Expected = [string]$setting.Value
    }
}

# ============================================================================
# 10. Display configuration status
# ============================================================================

function Show-DeltaConfiguration {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host 'Delta Git configuration' -ForegroundColor Cyan
    Write-Host '-----------------------' -ForegroundColor Cyan

    foreach ($setting in $script:ManagedSettings.GetEnumerator()) {
        $key = [string]$setting.Key
        $expected = [string]$setting.Value
        $current = [string[]]$script:InitialSettings[$key].Values

        if ($current.Count -eq 0) {
            $status = 'Missing'
            $color = 'Yellow'
            $displayValue = '<not configured>'
        }
        elseif (Test-DeltaSingleValue `
            -CurrentValues $current `
            -ExpectedValue $expected) {
            $status = 'Correct'
            $color = 'Green'
            $displayValue = $current[0]
        }
        elseif (Test-DeltaValuesMatch `
            -CurrentValues $current `
            -ExpectedValue $expected) {
            $status = 'Duplicate values'
            $color = 'Yellow'
            $displayValue = $current -join ', '
        }
        else {
            $status = 'Conflict'
            $color = 'Yellow'
            $displayValue = $current -join ', '
        }

        Write-Host ''
        Write-Host "  $key" -ForegroundColor White
        Write-Host "    Current:  $displayValue"
        Write-Host "    Expected: $expected"
        Write-Host "    Status:   $status" -ForegroundColor $color
    }

    Write-Host ''
}

Show-DeltaConfiguration

# ============================================================================
# 11. Check-only mode
# ============================================================================

if ($CheckOnly) {
    $checkFailed = $false

    if ($null -eq $script:DeltaCommand) {
        Write-DeltaFailure 'Delta is not available.'
        $checkFailed = $true
    }

    foreach ($setting in $script:ManagedSettings.GetEnumerator()) {
        $key = [string]$setting.Key
        $expected = [string]$setting.Value
        $current = [string[]]$script:InitialSettings[$key].Values

        if (-not (Test-DeltaSingleValue `
            -CurrentValues $current `
            -ExpectedValue $expected)) {
            Write-DeltaWarning "$key does not match the expected value."
            $checkFailed = $true
        }
    }

    if ($checkFailed) {
        Write-DeltaFailure 'Delta configuration requires attention.'
        throw 'Delta configuration verification failed.'
    }

    Write-DeltaSuccess 'Delta configuration is correct.'
    return
}

# ============================================================================
# 12. Reset managed configuration
# ============================================================================

if ($Reset) {
    Write-DeltaInfo 'Resetting managed Delta Git settings...'

    $resetCount = 0
    $preservedCount = 0
    $previewCount = 0

    foreach ($setting in $script:ManagedSettings.GetEnumerator()) {
        $key = [string]$setting.Key
        $expected = [string]$setting.Value
        $current = [string[]]$script:InitialSettings[$key].Values

        if ($current.Count -eq 0) {
            Write-DeltaInfo "$key is already absent."
            continue
        }

        # Preserve values that do not match the managed default.
        if (-not (Test-DeltaValuesMatch `
            -CurrentValues $current `
            -ExpectedValue $expected)) {
            Write-DeltaWarning "Preserving '$key' because its current value differs from the managed default."
            $preservedCount++
            continue
        }

        # Re-read before modification to detect concurrent changes.
        $latestValues = @(
            Get-DeltaGitConfig -Key $key
        )

        if (-not (Test-DeltaValuesUnchanged `
            -OriginalValues $current `
            -CurrentValues $latestValues)) {
            Write-DeltaWarning "Preserving '$key' because it changed during reset."
            $preservedCount++
            continue
        }

        if ($PSCmdlet.ShouldProcess(
            "Git global setting '$key'",
            'Remove managed Delta configuration'
        )) {
            Remove-DeltaGitConfig -Key $key

            # Verify that the setting is absent.
            $verifiedValues = @(
                Get-DeltaGitConfig -Key $key
            )

            if ($verifiedValues.Count -ne 0) {
                throw "Reset verification failed for Git setting '$key'."
            }

            Write-DeltaSuccess "Removed $key."
            $resetCount++
        }
        elseif ($WhatIfPreference) {
            Write-DeltaInfo "Would remove $key."
            $previewCount++
        }
        else {
            Write-DeltaInfo "Skipped $key."
        }
    }

    Write-Host ''

    Write-DeltaInfo "Settings removed:   $resetCount"
    Write-DeltaInfo "Settings preserved: $preservedCount"

    if ($WhatIfPreference) {
        Write-DeltaInfo "Settings previewed:  $previewCount"
        Write-DeltaSuccess 'Reset preview completed. No Git settings were changed.'
        return
    }

    Write-DeltaSuccess 'Delta configuration reset operation completed.'
    return
}

# ============================================================================
# 13. Apply managed configuration
# ============================================================================

Write-DeltaInfo 'Applying Delta Git configuration...'

$updatedCount = 0
$unchangedCount = 0
$conflictCount = 0
$previewCount = 0
$skippedCount = 0

foreach ($setting in $script:ManagedSettings.GetEnumerator()) {
    $key = [string]$setting.Key
    $expected = [string]$setting.Value
    $current = [string[]]$script:InitialSettings[$key].Values

    # Already correct: no write is necessary.
    if (Test-DeltaSingleValue `
        -CurrentValues $current `
        -ExpectedValue $expected) {
        Write-DeltaSuccess "$key is already configured correctly."
        $unchangedCount++
        continue
    }

    # Duplicate values that all match the expected value can be normalized.
    # Differing values are conflicts and require -Force.
    $hasConflict = (
        $current.Count -gt 0 -and
        -not (Test-DeltaValuesMatch `
            -CurrentValues $current `
            -ExpectedValue $expected)
    )

    if ($hasConflict -and -not $Force) {
        Write-DeltaWarning "Preserving conflicting setting '$key'."
        Write-DeltaWarning "Use -Force to replace it with '$expected'."
        $conflictCount++
        continue
    }

    if ($PSCmdlet.ShouldProcess(
        "Git global setting '$key'",
        "Set value to '$expected'"
    )) {
        # Re-read immediately before modification to avoid overwriting
        # a value changed after the initial inspection.
        $latestValues = @(
            Get-DeltaGitConfig -Key $key
        )

        if (-not (Test-DeltaValuesUnchanged `
            -OriginalValues $current `
            -CurrentValues $latestValues)) {
            Write-DeltaWarning "Skipping '$key' because it changed during configuration."
            $conflictCount++
            continue
        }

        Set-DeltaGitConfig -Key $key -Value $expected

        # Verify the setting after writing it.
        $verifiedValues = @(
            Get-DeltaGitConfig -Key $key
        )

        if (-not (Test-DeltaSingleValue `
            -CurrentValues $verifiedValues `
            -ExpectedValue $expected)) {
            throw "Verification failed for Git setting '$key'."
        }

        Write-DeltaSuccess "Configured $key."
        $updatedCount++
    }
    elseif ($WhatIfPreference) {
        Write-DeltaInfo "Would configure $key."
        $previewCount++
    }
    else {
        Write-DeltaInfo "Skipped $key."
        $skippedCount++
    }
}

# ============================================================================
# 14. WhatIf completion
# ============================================================================

if ($WhatIfPreference) {
    Write-Host ''

    Write-Host '==================================================' -ForegroundColor DarkCyan
    Write-Host ' DELTA CONFIGURATION PREVIEW' -ForegroundColor Cyan
    Write-Host '==================================================' -ForegroundColor DarkCyan
    Write-Host ''

    Write-DeltaInfo "Settings already correct: $unchangedCount"
    Write-DeltaInfo "Settings to configure:    $previewCount"
    Write-DeltaInfo "Conflicts preserved:      $conflictCount"

    Write-DeltaSuccess 'Preview completed. No Git settings were changed.'
    return
}

# ============================================================================
# 15. Final verification
# ============================================================================

Write-Host ''
Write-DeltaInfo 'Verifying Delta Git configuration...'

$verificationFailed = $false

foreach ($setting in $script:ManagedSettings.GetEnumerator()) {
    $key = [string]$setting.Key
    $expected = [string]$setting.Value

    $current = @(
        Get-DeltaGitConfig -Key $key
    )

    if (Test-DeltaSingleValue `
        -CurrentValues $current `
        -ExpectedValue $expected) {
        Write-DeltaSuccess "$key verified."
    }
    else {
        Write-DeltaWarning "$key does not match the expected value."
        $verificationFailed = $true
    }
}

# ============================================================================
# 16. Completion
# ============================================================================

Write-Host ''

Write-Host '==================================================' -ForegroundColor DarkCyan
Write-Host ' DELTA CONFIGURATION FINISHED' -ForegroundColor Green
Write-Host '==================================================' -ForegroundColor DarkCyan
Write-Host ''

Write-DeltaInfo "Settings updated:   $updatedCount"
Write-DeltaInfo "Settings unchanged: $unchangedCount"
Write-DeltaInfo "Conflicts preserved: $conflictCount"
Write-DeltaInfo "Settings skipped:    $skippedCount"

if ($verificationFailed) {
    Write-DeltaFailure 'Some Delta settings require attention.'
    throw 'Delta configuration completed with verification errors.'
}

if ($conflictCount -gt 0) {
    Write-DeltaWarning 'Some conflicting settings were preserved.'
    Write-DeltaInfo 'Review the warnings or rerun with -Force if replacement is intended.'
}
else {
    Write-DeltaSuccess 'All managed Delta settings are configured correctly.'
}

Write-Host ''
Write-Host 'Useful commands:' -ForegroundColor Cyan
Write-Host '  .\delta-config.ps1 -CheckOnly'
Write-Host '  .\delta-config.ps1 -Force'
Write-Host '  .\delta-config.ps1 -Reset'
Write-Host ''
