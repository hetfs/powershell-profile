# PowerShell bat Integration: Technical Review and Documentation

## 1. Purpose and Scope

The bat setup script installs and configures [bat](https://github.com/sharkdp/bat), a syntax-highlighting file viewer, for PowerShell 7.0 and later.

It provides a consistent bat configuration across Windows, Linux, and macOS, with automatic dependency installation through WinGet on Windows.

The implementation manages three configuration resources:

- The bat configuration file.
- The Catppuccin Mocha theme file.
- A designated environment-variable block in the current user's all-hosts PowerShell profile.

The script also supports Delta as the preferred bat pager, with `less` as a fallback.

### 1.1 Responsibilities

| Responsibility | Implementation |
|---|---|
| Discover bat executables | Supports `bat`, `bat.exe`, `batcat`, and `batcat.exe` |
| Install bat | Uses WinGet on Windows |
| Configure the theme | Downloads Catppuccin Mocha |
| Maintain bat configuration | Generates an installer-owned configuration file |
| Configure the theme environment | Sets `BAT_THEME` in the managed PowerShell profile block |
| Configure the pager | Prefers Delta, then less |
| Verify installation | Checks executable, configuration, theme, and profile integration |
| Protect profile content | Replaces only the marked section |
| Avoid unnecessary writes | Compares existing and desired file content |
| Manage downloaded files | Uses temporary files and replacement |

### 1.2 Configuration ownership

The script uses an explicit ownership model.

| Resource | Ownership | Management behavior |
|---|---|---|
| `~/.config/bat/config` | Installer-owned | Replaced when generated content changes |
| `~/.config/bat/themes/Catppuccin Mocha.tmTheme` | Installer-owned | Downloaded and replaced when the remote theme changes |
| `$PROFILE.CurrentUserAllHosts` | User-owned | Only the marked bat section is modified |
| Content outside the managed profile section | User-owned | Preserved |
| Installed bat executable | System or user environment | Discovered or installed through WinGet |

The script does not create automatic backups. Installer-owned files may be replaced directly when their desired content changes.

### 1.3 Supported parameter

| Parameter | Type | Description |
|---|---|---|
| `-SkipToolInstallation` | Switch | Prevents automatic installation of bat through WinGet |

The script also supports PowerShell's `-WhatIf` and `-Confirm` common parameters through `SupportsShouldProcess`.

## 2. Requirements and Platform Support

### 2.1 Requirements

- PowerShell 7.0 or later.
- A supported operating system: Windows, Linux, or macOS.
- bat installed locally, or WinGet available on Windows for automatic installation.
- Network access to download the Catppuccin Mocha theme.
- Write access to the user's configuration directory and PowerShell profile directory.

### 2.2 Platform support

| Capability | Windows | Linux | macOS |
|---|---:|---:|---:|
| bat executable discovery | Yes | Yes | Yes |
| `batcat` executable discovery | Yes | Yes | Yes |
| Automatic bat installation | WinGet | Not implemented | Not implemented |
| Process PATH adjustment | Yes | No | No |
| Theme download | Yes | Yes | Yes |
| bat configuration generation | Yes | Yes | Yes |
| PowerShell profile integration | Yes | Yes | Yes |
| Installation verification | Yes | Yes | Yes |

The configuration workflow is cross-platform. Automatic dependency installation is not.

On Linux and macOS, bat must already be installed. If the executable is missing, the script stops and provides a link to the bat releases page.

### 2.3 Configuration paths

The script derives its paths from `$HOME`.

```text
~/.config/
└── bat/
    ├── config
    └── themes/
        └── Catppuccin Mocha.tmTheme
```

The PowerShell integration target is:

```powershell
$PROFILE.CurrentUserAllHosts
```

The script uses UTF-8 without a BOM when writing text files.

## 3. Architecture and Execution Flow

The script is organized into ten sections:

| Section | Responsibility |
|---|---|
| 1. Configuration | Defines package metadata, paths, theme information, and profile markers |
| 2. Logging | Provides status messages and section headings |
| 3. Executable Discovery | Finds bat and updates the Windows process PATH |
| 4. Safe File Operations | Writes configuration files and downloads themes |
| 5. bat Installation | Installs bat through WinGet |
| 6. Catppuccin Mocha Theme | Downloads, validates, and installs the theme |
| 7. bat Configuration | Generates and writes the bat configuration |
| 8. PowerShell Profile Integration | Updates the managed `BAT_THEME` profile block |
| 9. Installation Verification | Checks the installed executable and configuration |
| 10. Main | Coordinates the setup workflow |

### 3.1 Execution sequence

```text
Start
  |
  v
Display setup information
  |
  v
Update Windows process PATH
  |
  v
Discover bat executable
  |
  +---- Found ---------------------------+
  |                                      |
  +---- Not found                        |
          |                              |
          v                              |
      Skip installation?                |
          |                              |
          +---- Yes -> Stop              |
          |                              |
          +---- No                       |
                  |                      |
                  v                      |
            Windows platform?            |
                  |                      |
                  +---- No -> Stop        |
                  |                      |
                  +---- Yes              |
                          |              |
                          v              |
                    Install through      |
                    WinGet               |
                          |              |
                          v              |
                    Refresh PATH         |
                          |              |
                          +--------------+
                                  |
                                  v
                         Resolve bat executable
                                  |
                                  v
                         Download and validate
                         Catppuccin Mocha theme
                                  |
                                  v
                         Rebuild bat theme cache
                         if theme changed
                                  |
                                  v
                         Generate bat configuration
                                  |
                                  v
                         Write installer-owned config
                                  |
                                  v
                         Validate and update
                         managed profile block
                                  |
                                  v
                         Verify installation
                                  |
                                  v
                         Report result and next steps
```

The actual execution is controlled by `ShouldProcess`. When an operation is declined or skipped, subsequent stages may still execute. For example, declining theme installation does not automatically prevent the configuration and profile stages from running.

### 3.2 Startup behavior

The script is an installation and configuration script, not a PowerShell profile startup module.

Its installation-time responsibilities include:

- Executable discovery.
- Optional package installation.
- Theme download and validation.
- Theme cache generation.
- Configuration file generation.
- Profile integration.
- Installation verification.

The managed profile block only sets `BAT_THEME`. It does not download files, install packages, or rebuild caches.

## 4. Configuration and Metadata

The script defines its settings in `$script:Config`.

Important properties include:

| Property | Purpose |
|---|---|
| `PackageId` | WinGet package identifier: `sharkdp.bat` |
| `RepositoryUrl` | bat source repository |
| `ReleaseUrl` | bat release downloads |
| `ThemeUrl` | Catppuccin Mocha theme source |
| `Directory` | bat configuration directory |
| `ThemeDirectory` | Theme storage directory |
| `ConfigFile` | Installer-owned bat configuration |
| `ThemeName` | `Catppuccin Mocha` |
| `Profile` | Current-user all-hosts PowerShell profile |
| `BeginMarker` | Beginning of the managed profile block |
| `EndMarker` | End of the managed profile block |
| `ThemeFile` | Destination path for the downloaded theme |

The theme filename is derived from `ThemeName`:

```powershell
$script:Config.ThemeFile = Join-Path `
    $script:Config.ThemeDirectory `
    "$($script:Config.ThemeName).tmTheme"
```

The script also initializes a shared UTF-8 encoding instance:

```powershell
$script:Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
```

This encoding is used by the text-file writer.

## 5. Logging

The script defines two logging functions.

### 5.1 `Write-Status`

```powershell
Write-Status -Message 'Configuration updated.' -Type Success
```

Supported message types:

| Type | Symbol | Color |
|---|---|---|
| Info | `•` | Cyan |
| Success | `✓` | Green |
| Warning | `⚠` | Yellow |
| Error | `✗` | Red |

The function uses `Write-Host`, so status messages are intended for interactive output rather than pipeline data.

### 5.2 `Write-Section`

```powershell
Write-Section 'bat configuration'
```

Prints a blank line followed by a section heading.

These functions provide consistent output across discovery, installation, configuration, and verification.

## 6. Executable Discovery

The script separates generic application discovery from bat-specific discovery.

### 6.1 `Get-Application`

This function accepts one or more executable names and searches for the first available application.

```powershell
Get-Application -Name @('bat', 'bat.exe')
```

It uses:

```powershell
Get-Command -CommandType Application
```

This restricts discovery to external executable applications rather than aliases, functions, or PowerShell cmdlets.

The function returns the first matching application object or `$null`.

### 6.2 `Test-Application`

Provides a Boolean check for one or more executable names.

```powershell
Test-Application -Name @('delta', 'delta.exe')
```

It delegates discovery to `Get-Application`.

### 6.3 `Find-BatExecutable`

This function searches for bat using the following names:

1. `bat`
2. `bat.exe`
3. `batcat`
4. `batcat.exe`

The additional `batcat` names support Linux distributions that package bat under that executable name.

On Windows, if normal command discovery fails, the function checks:

```text
%LOCALAPPDATA%\Microsoft\WindowsApps\bat.exe
```

If the file exists, it returns a custom object containing its name and path.

This fallback supports the default WindowsApps location. It does not perform a general filesystem search for bat installations.

### 6.4 `Update-ProcessPath`

This function adjusts the current PowerShell process PATH on Windows.

It checks two directories:

| Directory | Purpose |
|---|---|
| `%LOCALAPPDATA%\Microsoft\WindowsApps` | Windows application execution aliases |
| `%LOCALAPPDATA%\Microsoft\WinGet\Links` | WinGet executable links |

The function:

1. Returns immediately on non-Windows platforms.
2. Builds a list of candidate directories.
3. Checks whether each directory exists.
4. Compares each candidate against existing PATH entries.
5. Adds missing directories to the beginning of the process PATH.

The comparison uses `OrdinalIgnoreCase`, which is appropriate for Windows path comparisons.

**Important:** The function changes only `$env:PATH` in the current PowerShell process. It does not modify the persistent user or system PATH.

It is called before initial discovery and again after the installation stage.

## 7. Safe File Operations

The script uses two functions for file management:

- `Write-AtomicTextFile`
- `Install-AtomicDownload`

Both use temporary files in the destination directory and replace the destination only after the new content has been written.

### 7.1 `Write-AtomicTextFile`

This function writes installer-managed text files.

Parameters:

| Parameter | Type | Description |
|---|---|---|
| `Path` | String | Destination file path |
| `Content` | String | Desired file content; an empty string is allowed |

Its workflow is:

1. Resolve the destination's parent directory.
2. Reject an existing destination that is not a file.
3. Read existing content when the destination exists.
4. Compare existing and desired content using case-sensitive comparison.
5. Return `$false` if the content is unchanged.
6. Create the parent directory when necessary.
7. Generate a unique temporary filename.
8. Write the desired content as UTF-8 without a BOM.
9. Replace the existing destination or move the temporary file into place.
10. Remove any remaining temporary file in a `finally` block.

Return values:

| Value | Meaning |
|---|---|
| `$true` | The file was written or replaced |
| `$false` | The existing content already matched |

The function is used for the bat configuration and PowerShell profile.

### 7.2 `Install-AtomicDownload`

This function downloads a file to a temporary location before replacing the destination.

Parameters:

| Parameter | Type | Description |
|---|---|---|
| `Uri` | URI | Remote download location |
| `Destination` | String | Local destination path |

Its workflow is:

1. Create the destination directory if necessary.
2. Generate a unique temporary filename.
3. Download the file using `Invoke-WebRequest`.
4. Confirm that the downloaded file exists.
5. Reject an empty download.
6. Read the downloaded content.
7. Parse it as XML.
8. Calculate its SHA-256 hash.
9. Compare it with the existing destination, if present.
10. Return `$false` when both hashes match.
11. Replace the destination when the content differs.
12. Remove any remaining temporary file.

The XML validation is important because the Catppuccin theme is a `.tmTheme` XML file. Invalid downloaded content is rejected before it replaces the existing theme.

### 7.3 Hash-based change detection

The theme downloader calculates SHA-256 hashes for the downloaded and existing theme files.

This avoids replacing an identical theme file.

The hash comparison is based on file content rather than modification timestamps.

### 7.4 Atomic replacement limitations

The implementation uses .NET file replacement operations, including:

```powershell
[IO.File]::Move($temporaryPath, $Destination, $true)
```

The temporary file is created in the destination directory, which helps keep the operation on the same filesystem.

This is an atomic-style replacement strategy. Actual atomicity and replacement behavior depend on the operating system and filesystem. It should not be described as an unconditional guarantee on every platform.

### 7.5 Backup policy

The script does not create automatic backups.

This is intentional:

- The bat configuration file is installer-owned.
- The Catppuccin theme file is installer-owned.
- The PowerShell profile remains user-owned outside the managed section.

The profile writer preserves content outside its managed block rather than creating a whole-file backup.

## 8. bat Installation

The `Install-Bat` function installs bat through WinGet.

### 8.1 Platform behavior

The function immediately rejects non-Windows platforms.

Its error message directs the user to install bat through their platform's package manager or download a release.

The release page is:

https://github.com/sharkdp/bat/releases

### 8.2 WinGet discovery

The function searches for:

```powershell
Get-Application -Name @('winget', 'winget.exe')
```

If WinGet is unavailable, installation stops with a manual installation message.

### 8.3 Installation command

The script invokes:

```powershell
& $winget.Source install `
    --id $script:Config.PackageId `
    --exact `
    --source winget `
    --accept-package-agreements `
    --accept-source-agreements `
    --silent
```

The package identifier is:

```text
sharkdp.bat
```

After installation, the script checks `$LASTEXITCODE`.

A nonzero exit code causes an exception.

The function then refreshes the process PATH and attempts to locate bat again. If the executable remains unavailable, it reports that PowerShell may need to be restarted before running setup again.

### 8.4 Skipping installation

The `-SkipToolInstallation` parameter prevents automatic installation.

If bat is missing and this switch is supplied, the main workflow stops and provides the release URL.

The switch does not skip theme installation or configuration when bat is already installed.

## 9. Catppuccin Mocha Theme

The `Install-CatppuccinTheme` function manages the Catppuccin Mocha theme.

### 9.1 Theme source

The script downloads the theme from:

https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Mocha.tmTheme

The destination is:

```text
~/.config/bat/themes/Catppuccin Mocha.tmTheme
```

### 9.2 Installation process

The function:

1. Calls `Install-AtomicDownload`.
2. Downloads the remote theme.
3. Validates the downloaded XML.
4. Compares its SHA-256 hash with the existing theme.
5. Replaces the destination only when the content differs.
6. Rebuilds the bat theme cache only after a change.

### 9.3 Theme cache

When the theme changes, the script runs:

```powershell
& $BatCommand cache --build
```

It checks `$LASTEXITCODE` and stops if cache generation fails.

When the theme content is already current, cache generation is skipped.

This avoids unnecessary cache rebuilds during repeated setup runs.

### 9.4 Cache behavior

| Theme state | Download | Replace file | Rebuild cache |
|---|---:|---:|---:|
| Theme missing | Yes | Yes | Yes |
| Remote theme changed | Yes | Yes | Yes |
| Remote theme unchanged | Yes | No | No |
| Download invalid | Attempted | No | No |

The implementation downloads the remote theme to determine whether it has changed. It does not rely on timestamps or a locally stored version identifier.

## 10. bat Configuration

The `Get-BatConfiguration` function generates the contents of the installer-owned configuration file.

The `Configure-Bat` function writes the generated content to:

```text
~/.config/bat/config
```

### 10.1 Pager selection

The script checks for Delta first.

```powershell
Test-Application -Name @('delta', 'delta.exe')
```

If Delta is found, it selects:

```ini
--pager=delta
```

Otherwise, it checks for less:

```powershell
Test-Application -Name @('less', 'less.exe')
```

If less is available, it selects:

```ini
--pager=less
```

If neither application is available, no pager option is generated. bat retains its default pager behavior.

The selection policy is:

| Delta | less | Generated pager |
|---|---|---|
| Available | Available | Delta |
| Available | Missing | Delta |
| Missing | Available | less |
| Missing | Missing | bat default behavior |

Delta and less are optional. The script does not install either one.

### 10.2 Core behavior

The generated configuration includes:

```ini
--paging=auto
--color=auto
--strip-ansi=auto
```

These options configure automatic paging, color handling, and ANSI escape sequence stripping.

### 10.3 Git integration

```ini
--diff-context=3
```

Sets the number of surrounding context lines displayed for diff output.

### 10.4 Display style

```ini
--style=numbers,changes,header,grid
--wrap=auto
```

The style options enable:

| Style | Purpose |
|---|---|
| `numbers` | Displays line numbers |
| `changes` | Displays change markers |
| `header` | Displays file headers |
| `grid` | Displays a grid separator |

`--wrap=auto` enables bat's automatic line-wrapping behavior.

### 10.5 Syntax mappings

The configuration defines additional syntax mappings:

```ini
--map-syntax ".ignore:Git Ignore"
--map-syntax "*.conf:INI"
--map-syntax "*.env:INI"
--map-syntax "Dockerfile*:Dockerfile"
--map-syntax "Jenkinsfile*:Groovy"
--map-syntax "Makefile:Makefile"
--map-syntax "*.mk:Makefile"
```

| Pattern | Syntax |
|---|---|
| `.ignore` | Git Ignore |
| `*.conf` | INI |
| `*.env` | INI |
| `Dockerfile*` | Dockerfile |
| `Jenkinsfile*` | Groovy |
| `Makefile` | Makefile |
| `*.mk` | Makefile |

These mappings help bat select appropriate syntax highlighting for files that may not be detected correctly through their extensions.

### 10.6 Generated configuration

The complete configuration is assembled from a static here-string.

If Delta or less is found, the selected pager option is appended.

The result is trimmed and terminated with the platform's newline convention:

```powershell
return $configuration.Trim() + [Environment]::NewLine
```

### 10.7 Writing the configuration

`Configure-Bat` calls:

```powershell
Write-AtomicTextFile `
    -Path $script:Config.ConfigFile `
    -Content $configuration
```

The function reports whether the configuration changed or was already current.

The file is installer-owned. Manual edits to it are not a persistent customization mechanism because a later setup run can replace them.

## 11. PowerShell Profile Integration

The script configures the Catppuccin Mocha theme through the `BAT_THEME` environment variable.

The integration target is:

```powershell
$PROFILE.CurrentUserAllHosts
```

### 11.1 Managed profile markers

The script defines two markers:

```powershell
# ===== BEGIN BAT_THEME CONFIGURATION =====
# ===== END BAT_THEME CONFIGURATION =====
```

The installer manages only the content between these markers, including the markers themselves.

### 11.2 Generated profile block

`Get-BatProfileBlock` returns:

```powershell
# ===== BEGIN BAT_THEME CONFIGURATION =====

# Configure the Catppuccin Mocha theme for bat.
# Preserve existing PowerShell commands and aliases.

$env:BAT_THEME = 'Catppuccin Mocha'

# ===== END BAT_THEME CONFIGURATION =====
```

The block sets the environment variable when the profile is loaded.

It does not download the theme, install bat, or rebuild the cache.

### 11.3 Profile marker validation

`Update-BatProfile` reads the current profile and counts occurrences of the begin and end markers.

The validation rules are:

| Existing marker state | Behavior |
|---|---|
| Neither marker exists | Append a new managed block |
| One begin and one end marker in valid order | Replace the existing managed block |
| Duplicate begin marker | Stop without modifying the profile |
| Duplicate end marker | Stop without modifying the profile |
| Only one marker exists | Stop without modifying the profile |
| Reversed marker order | Stop without modifying the profile |
| Markers not arranged as a valid block | Stop without modifying the profile |

The function uses a regular expression to verify that the begin and end markers occur as a complete block on separate lines.

If the existing block cannot be matched exactly once, the function throws an error.

It does not attempt automatic repair.

### 11.4 Profile newline handling

`Get-ProfileNewLine` determines whether the existing profile uses CRLF or LF.

The generated profile block is normalized to that newline convention before insertion or replacement.

The profile updater also handles the separator between existing content and a newly appended block.

It avoids normalizing the existing profile content outside the managed section.

### 11.5 Updating the profile

The update process is:

1. Resolve the current-user all-hosts profile path.
2. Reject a profile path that exists but is not a file.
3. Read existing profile content.
4. Count the begin and end markers.
5. Reject duplicate or asymmetric marker states.
6. Determine the existing newline convention.
7. Generate the managed profile block.
8. Replace the existing block or append a new block.
9. Write the result using `Write-AtomicTextFile`.

### 11.6 Profile encoding

The profile is read using:

```powershell
[IO.File]::ReadAllText($profilePath)
```

The updated profile is written using the shared UTF-8 encoding without a BOM.

This preserves the textual content outside the managed block, but it does not guarantee preservation of the profile's original encoding.

For example, an existing UTF-16 profile will be rewritten as UTF-8 without a BOM if the script changes it.

### 11.7 Important execution-order consideration

Profile marker validation occurs inside `Update-BatProfile`.

In the main workflow, the theme and bat configuration stages run before the profile integration stage.

Therefore, an invalid profile marker arrangement prevents the profile from being modified, but it does not necessarily prevent earlier theme or configuration operations from completing.

The implementation should not be described as validating profile markers before every configuration change.

## 12. Installation Verification

The `Test-BatInstallation` function checks whether the expected installation artifacts exist.

### 12.1 Executable discovery

The function calls:

```powershell
$bat = Find-BatExecutable
```

If no executable is found, verification fails.

If bat is found, its path is displayed.

### 12.2 Version check

The script runs:

```powershell
& $bat.Source --version
```

It captures the output and checks `$LASTEXITCODE`.

A successful command displays the version output.

A nonzero exit code produces a warning.

The function does not parse the version into a semantic version or enforce a minimum bat version.

### 12.3 Configuration checks

The function checks for three resources:

| Resource | Verification |
|---|---|
| bat configuration | File exists |
| Catppuccin Mocha theme | File exists |
| PowerShell profile | Contains one valid managed block |

The profile check verifies:

- Exactly one begin marker.
- Exactly one end marker.
- Exactly one matching managed block.

### 12.4 Overall verification result

The function returns `$true` only when:

- bat is discoverable.
- The bat configuration file exists.
- The Catppuccin Mocha theme file exists.
- The profile contains one valid managed block.

The version command's exit code does not participate in the final Boolean expression. It is reported separately.

The verification function also does not:

- Execute bat against a sample file.
- Confirm that the theme is listed by bat.
- Confirm that the theme cache contains the installed theme.
- Validate the syntax of the bat configuration.
- Verify that Delta or less can actually be launched as the configured pager.

These are possible additions to a future verification stage.

## 13. Main Workflow and `ShouldProcess`

The main section coordinates setup.

It begins by displaying the setup name and updating the process PATH on Windows.

### 13.1 Discovery and installation

The script attempts to locate bat.

If found, it uses the discovered executable.

If not found:

- `-SkipToolInstallation` causes setup to stop with manual installation instructions.
- Without the switch, the script requests approval through `ShouldProcess`.
- If approved, it calls `Install-Bat`.
- If declined, it reports that installation was skipped.

After this stage, it refreshes the process PATH and performs executable discovery again.

If bat remains unavailable, setup stops.

### 13.2 Theme stage

The script requests approval to download and update the theme.

If approved, it calls `Install-CatppuccinTheme`.

If declined, it sets `$themeChanged` to `$false`.

The `$themeChanged` variable is assigned but is not subsequently used by the main workflow.

### 13.3 Configuration stage

The script requests approval to update the installer-owned bat configuration.

If approved, it calls `Configure-Bat`.

### 13.4 Profile stage

The script requests approval to update the installer-managed profile section.

If approved, it calls `Update-BatProfile`.

This is where profile marker validation takes place.

### 13.5 Verification stage

If `$WhatIfPreference` is true, the script skips verification and reports that preview mode completed.

Otherwise, it calls `Test-BatInstallation`.

The final message distinguishes between successful verification and outstanding verification issues.

### 13.6 `-WhatIf` behavior

Example:

```powershell
.\bat-config.ps1 -WhatIf
```

The `ShouldProcess` checks prevent the approved installation, theme, configuration, and profile operations from being executed.

However, the script calls `Update-ProcessPath` outside those checks.

Therefore, `-WhatIf` can still modify the current PowerShell process PATH on Windows.

It does not persist that PATH change to the operating system.

The script also performs discovery and prints status messages during preview.

### 13.7 `-Confirm` behavior

Example:

```powershell
.\bat-config.ps1 -Confirm
```

Because the script uses `SupportsShouldProcess` with `ConfirmImpact = 'Medium'`, PowerShell can request confirmation before protected operations.

The script has separate approval points for:

- Installing bat.
- Downloading or updating the theme.
- Updating the bat configuration.
- Updating the PowerShell profile.

Declining one operation does not necessarily terminate the entire workflow. Later stages may still run, and verification may report missing or outdated resources.

## 14. Operational Usage

### 14.1 Run setup

```powershell
.\bat-config.ps1
```

This discovers bat, installs it through WinGet if necessary on Windows, configures the theme, writes the bat configuration, updates the profile, and verifies the resulting state.

### 14.2 Skip automatic installation

```powershell
.\bat-config.ps1 -SkipToolInstallation
```

Use this when bat is already installed or when package installation is managed separately.

If bat is missing, the script stops and displays manual installation instructions.

### 14.3 Preview operations

```powershell
.\bat-config.ps1 -WhatIf
```

This previews protected operations without applying their changes. On Windows, the current process PATH can still be updated as described above.

### 14.4 Require confirmation

```powershell
.\bat-config.ps1 -Confirm
```

PowerShell requests confirmation for operations protected by `ShouldProcess`.

### 14.5 Reload the profile

After successful setup:

```powershell
. $PROFILE.CurrentUserAllHosts
```

This loads the managed environment-variable configuration.

### 14.6 Verify bat

```powershell
bat --version
```

On systems where bat is exposed as `batcat`:

```powershell
batcat --version
```

### 14.7 Verify the active theme

```powershell
bat --list-themes | Select-String 'Catppuccin'
```

This checks whether bat lists the Catppuccin theme.

### 14.8 Inspect the environment variable

```powershell
$env:BAT_THEME
```

Expected value:

```text
Catppuccin Mocha
```

### 14.9 Inspect configuration paths

```powershell
$HOME/.config/bat/config
$HOME/.config/bat/themes/Catppuccin Mocha.tmTheme
```

These are the files managed by the installer.

## 15. Troubleshooting

### 15.1 bat is not found

Check executable discovery:

```powershell
Get-Command bat, bat.exe, batcat, batcat.exe `
    -CommandType Application `
    -ErrorAction SilentlyContinue
```

On Windows, check whether WinGet is available:

```powershell
Get-Command winget -CommandType Application
```

If bat was installed recently, restart PowerShell and run setup again.

### 15.2 WinGet installation fails

Check WinGet:

```powershell
winget --version
```

Try installing bat directly:

```powershell
winget install --id sharkdp.bat --exact --source winget
```

Consult the official release page if WinGet is unavailable:

https://github.com/sharkdp/bat/releases

### 15.3 Theme download fails

Check network access to the configured theme source:

https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Mocha.tmTheme

The downloader rejects empty files and invalid XML.

An invalid download is not allowed to replace the existing theme file.

### 15.4 Theme does not appear in bat

Rebuild the theme cache manually:

```powershell
bat cache --build
```

Then inspect available themes:

```powershell
bat --list-themes | Select-String 'Catppuccin'
```

### 15.5 Delta is not selected

Check whether Delta is discoverable:

```powershell
Get-Command delta, delta.exe `
    -CommandType Application `
    -ErrorAction SilentlyContinue
```

If Delta is unavailable, the generated configuration selects less when it can be discovered.

If neither is available, the pager option is omitted.

### 15.6 Profile marker error

The script stops when it finds:

- A missing begin or end marker.
- Duplicate markers.
- Reversed markers.
- A malformed managed block.

Inspect the profile:

```powershell
notepad $PROFILE.CurrentUserAllHosts
```

Repair the markers manually before rerunning setup.

Do not remove or rewrite unrelated profile content.

### 15.7 Theme variable is not active

Reload the profile:

```powershell
. $PROFILE.CurrentUserAllHosts
```

Then inspect:

```powershell
$env:BAT_THEME
```

The script writes the environment-variable assignment to the profile. It does not set `BAT_THEME` in the current session as part of the installation workflow.

## 16. Implementation Findings and Recommendations

The following observations distinguish the current implementation from possible improvements.

### 16.1 Profile validation happens late

**Current behavior:** Profile marker validation occurs in `Update-BatProfile`, after the theme and bat configuration stages.

**Implication:** Invalid profile markers do not prevent earlier installer-owned files from being updated.

**Recommendation:** If the desired safety contract is to reject an invalid profile before any installation or configuration changes, introduce a dedicated profile validation step before the first mutating operation. Keep the validation inside `Update-BatProfile` as a second check to protect against changes between validation and writing.

### 16.2 Theme cache verification

**Current behavior:** The cache is rebuilt when the downloaded theme differs from the existing theme.

**Limitation:** Verification checks the theme file's existence but does not verify that the cache contains the current theme.

**Recommendation:** Consider a separate cache verification step if cache correctness is a required installation guarantee.

### 16.3 Pager verification

**Current behavior:** The script discovers Delta or less and writes the selected pager option.

**Limitation:** It does not test whether the selected pager can execute successfully.

**Recommendation:** Keep pager discovery separate from installation verification, or add an optional smoke test.

### 16.4 `batcat` compatibility

**Current behavior:** The script discovers both `bat` and `batcat`.

**Limitation:** The generated pager and cache commands use the resolved executable path, but the documentation's manual commands use `bat`.

**Recommendation:** When documenting Linux systems that expose only `batcat`, show the appropriate executable name in manual commands.

### 16.5 Unused configuration metadata

**Current behavior:** `RepositoryUrl` is defined in `$script:Config` but is not referenced elsewhere in the supplied script.

**Recommendation:** Remove it if it is not intended for future use, or use it in diagnostics and documentation generation.

### 16.6 Unused theme-change result

**Current behavior:** `$themeChanged` receives the result from `Install-CatppuccinTheme`, but the main workflow does not use it afterward.

**Recommendation:** Remove the assignment if no later operation needs it, or use it to report whether the theme changed.

### 16.7 Profile encoding

**Current behavior:** Modified profile content is written as UTF-8 without a BOM.

**Limitation:** The original encoding is not preserved.

**Recommendation:** Decide whether encoding preservation is part of the profile safety contract. If it is, detect the existing encoding and retain it during replacement.

### 16.8 `-WhatIf` process behavior

**Current behavior:** `Update-ProcessPath` executes outside the `ShouldProcess` checks.

**Limitation:** Preview mode can still change the current process PATH.

**Recommendation:** If strict preview semantics are required, avoid process PATH changes while `$WhatIfPreference` is true, or move the PATH adjustment behind an appropriate `ShouldProcess` check.

### 16.9 Configuration syntax verification

**Current behavior:** Verification checks that the bat configuration file exists.

**Limitation:** It does not ask bat to parse the configuration or verify every configured option.

**Recommendation:** Add a separate configuration smoke test using the installed bat executable if configuration validity must be verified automatically.

### 16.10 Remote theme integrity

**Current behavior:** The script validates XML and calculates a SHA-256 hash for change detection.

**Limitation:** The hash is compared with the existing local file. It is not checked against a trusted, independently published checksum or signature.

**Recommendation:** If supply-chain integrity is a requirement, pin a trusted release or commit and verify a separately obtained checksum or signature.

## 17. Recommended Component Architecture

The current script is a single-file installer with logically separated functions.

If it grows, the following responsibilities could be separated without changing the ownership model.

| Component | Responsibility |
|---|---|
| Configuration | Paths, package metadata, theme source, and profile markers |
| Logging | Status output and section headings |
| Discovery | bat, WinGet, Delta, and less discovery |
| Platform | Windows-specific PATH and installation behavior |
| FileSystem | Atomic text writes and downloads |
| Installation | WinGet installation |
| Theme | Theme download, validation, replacement, and cache generation |
| BatConfiguration | Configuration generation and file management |
| ProfileIntegration | Marker validation and managed profile updates |
| Verification | Executable and configuration checks |
| Setup | Main workflow and operation orchestration |

This is a proposed organizational model. The supplied implementation currently keeps these responsibilities in one script.

## 18. Repository Documentation

A dedicated tool guide should describe the behavior of the actual installer.

Recommended location:

```text
docs/
└── guides/
    └── tools/
        └── bat.md
```

Suggested sections:

1. Overview and supported platforms.
2. Requirements and dependencies.
3. Installation behavior.
4. Configuration paths.
5. Catppuccin Mocha theme.
6. Pager selection.
7. PowerShell profile integration.
8. Configuration ownership and safety.
9. Setup commands.
10. Verification and troubleshooting.
11. Known limitations.

The guide should distinguish between installation-time behavior and profile startup behavior.

It should also explain that Delta and less are optional and are not installed by this script.

## 19. References

- [bat repository](https://github.com/sharkdp/bat)
- [bat releases](https://github.com/sharkdp/bat/releases)
- [bat documentation](https://github.com/sharkdp/bat#readme)
- [Catppuccin bat theme](https://github.com/catppuccin/bat)
- [Catppuccin Mocha theme file](https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Mocha.tmTheme)
- [PowerShell profile documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_profiles)
- [PowerShell common parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_commonparameters)
- [PowerShell `ShouldProcess` guidance](https://learn.microsoft.com/en-us/powershell/scripting/learn/deep-dives/everything-about-shouldprocess)

## 20. Final Assessment

The supplied bat setup script provides a focused configuration and installation workflow for PowerShell 7.0 and later.

Its strongest implementation decisions are:

- It discovers both `bat` and `batcat`.
- It limits automatic installation to Windows and WinGet.
- It separates the installer-owned bat configuration from the user-owned PowerShell profile.
- It validates downloaded theme content as XML before replacing the existing file.
- It uses SHA-256 hashes to avoid unnecessary theme replacement.
- It rebuilds the theme cache only when the theme changes.
- It selects Delta before less as the optional pager.
- It validates profile markers before modifying the managed profile section.
- It avoids rewriting files when their content is unchanged.
- It uses temporary files and replacement for configuration and theme updates.
- It supports `-WhatIf` and `-Confirm` for protected operations.

The implementation is cross-platform at the configuration level, but automatic bat installation is Windows-specific.

A few distinctions matter when describing its safety guarantees: profile marker validation occurs after the theme and configuration stages; profile encoding is not preserved; `-WhatIf` can still update the current process PATH on Windows; and verification checks file existence rather than full runtime behavior.

**Assessment scope:** This documentation reflects the supplied script's code and execution flow. It is a code-level review, not evidence of runtime testing or cross-platform validation on Windows, Linux, and macOS.
