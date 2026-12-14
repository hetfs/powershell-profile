# PowerShell Profile Setup: Installed Tools

This document describes the command-line tools, PowerShell modules, profile installation, and system configuration managed by [`setup.ps1`](../../setup.ps1).

The setup script installs the HETFS PowerShell profile and its supporting dependencies on Windows. It uses WinGet for command-line tools and PowerShell Gallery for the Terminal-Icons module.

Nerd Fonts are handled separately and are not installed by this script.

## 1. Setup Requirements

The script declares the following requirements:

| Requirement | Purpose |
|---|---|
| Windows | The setup script targets Windows. |
| Windows PowerShell 5.1 or PowerShell 7+ | Runtime requirement declared in the script header. |
| Administrator privileges | Required for machine-wide environment configuration and the setup workflow. |
| Internet connectivity | Required to retrieve the profile and install dependencies. |
| WinGet | Required for installing missing command-line tools. |

**Runtime compatibility note:** The script declares Windows PowerShell 5.1 or PowerShell 7+, but its platform check uses `$IsWindows`, which is a PowerShell 7 variable. Windows PowerShell 5.1 does not define this variable. The declared compatibility and actual platform validation are therefore not fully aligned.

The repository's configuration policy requires PowerShell 7.0 or later. The setup script's runtime requirements should be updated to match that policy.

## 2. Core Command-Line Tools

The setup script defines **15 command-line tools** in its `$Tools` collection.

Each tool definition contains three properties:

- `Name`: Display name used in installation messages.
- `Cmd`: Executable command checked by the installer.
- `Id`: WinGet package identifier used when installation is required.

| Tool | Command | Description | Installation Method | WinGet Package ID | Project |
|---|---|---|---|---|---|
| **gsudo** | `gsudo` | Windows sudo-like elevation tool for running commands with administrator privileges. | WinGet, if missing | `gerardog.gsudo` | [GitHub](https://github.com/gerardog/gsudo) |
| **Git** | `git` | Distributed version control system for tracking code changes. | WinGet, if missing | `Git.Git` | [Git](https://git-scm.com/) |
| **lazygit** | `lazygit` | Terminal-based interface for Git operations. | WinGet, if missing | `JesseDuffield.lazygit` | [GitHub](https://github.com/jesseduffield/lazygit) |
| **Wget2** | `wget2` | HTTP/HTTPS downloader for retrieving files and resources. | WinGet, if missing | `GNU.Wget2` | [GitHub](https://github.com/rockdaboot/wget2) |
| **cURL** | `curl` | Command-line tool for transferring data using URLs and network protocols. | WinGet, if missing | `cURL.cURL` | [cURL](https://curl.se/) |
| **Tar** | `tar` | Archive creation and extraction utility. | WinGet, if missing | `GnuWin32.Tar` | [GnuWin32](https://gnuwin32.sourceforge.net/packages/gtar.htm) |
| **less** | `less` | Terminal pager for viewing and navigating text output. | WinGet, if missing | `jftuga.less` | [GitHub](https://github.com/jftuga/less) |
| **fzf** | `fzf` | General-purpose command-line fuzzy finder. | WinGet, if missing | `junegunn.fzf` | [GitHub](https://github.com/junegunn/fzf) |
| **bat** | `bat` | `cat` replacement with syntax highlighting and Git integration. | WinGet, if missing | `sharkdp.bat` | [GitHub](https://github.com/sharkdp/bat) |
| **fd** | `fd` | Fast, user-friendly alternative to `find` for locating files and directories. | WinGet, if missing | `sharkdp.fd` | [GitHub](https://github.com/sharkdp/fd) |
| **ripgrep** | `rg` | Fast recursive text-search utility and alternative to `grep`. | WinGet, if missing | `BurntSushi.ripgrep.MSVC` | [GitHub](https://github.com/BurntSushi/ripgrep) |
| **delta** | `delta` | Syntax-highlighting pager for Git diffs. | WinGet, if missing | `dandavison.delta` | [GitHub](https://github.com/dandavison/delta) |
| **eza** | `eza` | Modern replacement for `ls` with colors, icons, and enhanced file information. | WinGet, if missing | `eza-community.eza` | [GitHub](https://github.com/eza-community/eza) |
| **zoxide** | `zoxide` | Smart directory-navigation utility that learns frequently used locations. | WinGet, if missing | `ajeetdsouza.zoxide` | [GitHub](https://github.com/ajeetdsouza/zoxide) |
| **Starship** | `starship` | Fast, cross-shell prompt with customizable context and minimal configuration. | WinGet, if missing | `Starship.Starship` | [Starship](https://starship.rs/) |

The inventory contains 15 configured WinGet package definitions. It does not represent the number of packages guaranteed to be installed on a particular machine.

## 3. PowerShell Module

The setup script installs the **Terminal-Icons** PowerShell module separately from the WinGet tools.

| Module | Purpose | Installation Method |
|---|---|---|
| **Terminal-Icons** | Adds file and directory icons to PowerShell directory listings in supported terminals. | PowerShell `Install-Module` from PSGallery |

Project: [Terminal-Icons on GitHub](https://github.com/devblackops/Terminal-Icons)

The installation command specifies:

| Setting | Value |
|---|---|
| Module | `Terminal-Icons` |
| Repository | `PSGallery` |
| Scope | `CurrentUser` |
| Force | Enabled |
| Skip publisher check | Enabled |
| Error handling | `Stop` |

The module is not part of the `$Tools` collection and is excluded from the 15-tool count.

The current implementation invokes `Install-Module` during each setup run. It does not explicitly check the installed module version before invoking the installation command.

## 4. Profile Installation

The setup script downloads the repository-managed PowerShell profile from:

`https://raw.githubusercontent.com/hetfs/powershell-profile/main/Microsoft.PowerShell_profile.ps1`

It installs the downloaded file at:

`$PROFILE.CurrentUserCurrentHost`

This is the current user's profile for the active PowerShell host.

### 4.1 Installation Workflow

The `Install-Profile` function performs these operations:

1. Resolves the destination profile directory.
2. Creates the directory if it does not exist.
3. Generates a unique temporary filename in the destination directory.
4. Downloads the remote profile into the temporary file.
5. Checks that the downloaded file exists.
6. Rejects an empty downloaded file.
7. Creates a timestamped backup if the destination profile already exists.
8. Moves the downloaded file into the destination path, replacing an existing file.
9. Removes any remaining temporary file during cleanup.

The temporary file is created in the destination directory so that the final move occurs on the same filesystem.

### 4.2 Profile Backup

When the destination profile already exists, the setup script creates a timestamped backup before replacing it.

The backup filename follows this pattern:

`oldprofile-yyyyMMdd-HHmmss-fff.ps1`

The backup is stored in the destination profile directory.

If the destination profile does not exist, no backup is created.

### 4.3 Ownership Consideration

The current implementation replaces the destination profile after creating a backup. It does not establish whether the existing profile is repository-owned, installer-managed, or user-owned before replacement.

Creating a backup does not establish authorization to replace user-owned content.

This behavior must be reconciled with the repository's [Configuration Ownership, Safety, and Idempotency Policy](configuration-ownership.md).

The profile installation workflow should explicitly establish ownership and handle existing user profiles before replacement.

## 5. System Configuration

The setup script configures the PowerShell telemetry preference at machine scope.

### 5.1 Telemetry Opt-Out

The `Set-PowerShellTelemetryPreference` function writes the following environment variable:

| Variable | Value | Scope |
|---|---|---|
| `POWERSHELL_TELEMETRY_OPTOUT` | `1` | Machine |

The function uses the .NET environment API with `EnvironmentVariableTarget.Machine`.

This setting applies at machine scope rather than only to the current PowerShell session.

The function reports success when the environment API call completes without throwing an exception. It does not perform a separate read-back verification of the stored value.

## 6. Installation Behavior

### 6.1 Environment Validation

Before starting the main installation, the script:

1. Checks whether the session is running on Windows.
2. Checks whether the current process has administrator privileges.
3. Tests internet connectivity by sending an HTTP `HEAD` request to GitHub.
4. Stops the setup workflow when one of these checks fails.

The internet check uses a 10-second request timeout.

### 6.2 TLS Configuration

The `Enable-Tls12` helper adds TLS 1.2 to the configured .NET security protocols.

This is intended to support network operations in older Windows PowerShell environments.

Failure to configure TLS 1.2 explicitly produces a verbose message rather than terminating the script.

### 6.3 Command Availability Detection

The setup script uses `Get-Command` with `-CommandType Application` to determine whether an executable is available.

This prevents PowerShell aliases and functions from being treated as installed applications.

For each configured tool:

1. Check whether WinGet is available.
2. Check whether the executable command is available.
3. Skip installation when the executable exists.
4. Invoke WinGet with the configured package ID when the executable is missing.
5. Inspect the native process exit code.
6. Report an installation failure when WinGet returns a nonzero exit code.

The `Cmd` property identifies the executable checked by the installer. The `Id` property identifies the WinGet package.

These values represent different aspects of the installation.

### 6.4 Package Provenance and Version Limitations

The current implementation checks command availability, not package provenance or version compliance.

An existing executable may come from:

- Windows.
- WinGet.
- Another package manager.
- A manual installation.
- Another software distribution method.

When the executable is available, the setup script skips the corresponding WinGet installation regardless of its source.

The script does not establish that the detected executable belongs to the configured WinGet package or meets a required version.

### 6.5 WinGet Unavailable

If WinGet is unavailable, `Install-Tools` reports that developer tool installation will be skipped.

The main setup workflow continues to the Terminal-Icons installation step.

The absence of WinGet does not prevent the script from attempting profile installation or PowerShell module installation.

### 6.6 Installation Failure Reporting

The `Install-WinGetPackage` function checks `$LASTEXITCODE` after invoking WinGet.

A nonzero exit code is reported as a package installation failure.

The helper returns a Boolean result, but `Install-Tools` does not aggregate these results into an overall installation status. It continues processing the remaining tools.

The Terminal-Icons installation helper also returns a Boolean result, but the main installation workflow does not use that result to determine its final completion message.

Consequently, the final setup completion message does not prove that every configured dependency was installed successfully.

## 7. Installation Sequence

The main installation block executes these operations in order:

| Order | Operation | Function or Mechanism |
|---:|---|---|
| 1 | Configure machine-wide telemetry opt-out | `Set-PowerShellTelemetryPreference` |
| 2 | Resolve the current-host profile path | `$PROFILE.CurrentUserCurrentHost` |
| 3 | Download and install the repository profile | `Install-Profile` |
| 4 | Install missing command-line tools | `Install-Tools` |
| 5 | Install Terminal-Icons | `Install-TerminalIconsModule` |

The setup script prints a completion message and instructs the user to restart PowerShell after the main installation block finishes.

## 8. Core Tools Summary

The 15 configured command-line tools are grouped below by their primary purpose.

| Category | Tools | Count |
|---|---|---:|
| Version control | Git, lazygit | 2 |
| Download and transfer | Wget2, cURL | 2 |
| Archive management | Tar | 1 |
| Paging | less | 1 |
| Search and navigation | fzf, fd, ripgrep, zoxide | 4 |
| File viewing and listing | bat, eza | 2 |
| Git enhancement | delta | 1 |
| Shell prompt | Starship | 1 |
| Privilege elevation | gsudo | 1 |
| **Total** | | **15** |

The total represents configured WinGet definitions, not confirmed installations.

## 9. Installation Scope

The following table separates the resources managed by `setup.ps1` from independently managed components.

| Component | Management Method | Included in Core Tool Count |
|---|---|---|
| 15 command-line tools | WinGet, when the configured executable is missing | Yes |
| Terminal-Icons | PowerShell `Install-Module` from PSGallery | No |
| PowerShell profile | Downloaded from the HETFS repository and installed at the current-host profile path | No |
| Profile backup | Timestamped copy when an existing destination profile is present | No |
| PowerShell telemetry preference | Machine-scope environment variable | No |
| Nerd Fonts | Separate installer, not part of `setup.ps1` | No |

## 10. Separate Nerd Fonts Installer

Nerd Fonts are not installed by `setup.ps1`.

The repository provides a separate Windows installer:

[`scripts/windows/nerdfonts-install.ps1`](../../scripts/windows/nerdfonts-install.ps1)

That script is responsible for its own font selection, download, checksum verification, extraction, and per-user installation behavior.

The supported font families are:

- Hack Nerd Font.
- FiraCode Nerd Font.
- JetBrainsMono Nerd Font.
- CodeNewRoman Nerd Font.
- Meslo Nerd Font.

See the [Nerd Fonts project](https://www.nerdfonts.com/) for font information and downloads.

The separate installer must be executed independently when Nerd Fonts are required.

## 11. Related Repository Resources

| Resource | Responsibility |
|---|---|
| [`setup.ps1`](../../setup.ps1) | Main profile setup, command-line tool installation, Terminal-Icons installation, and telemetry preference. |
| [`Microsoft.PowerShell_profile.ps1`](../../Microsoft.PowerShell_profile.ps1) | Repository-managed PowerShell profile. |
| [`configuration-ownership.md`](configuration-ownership.md) | Configuration ownership, safety, and idempotency requirements. |
| [`HETFScustom.md`](HETFScustom.md) | PowerShell profile customization guide. |
| [`00-pwsh-profile-tools.md`](../guides/tools/00-pwsh-profile-tools.md) | PowerShell profile tools guide. |
| [`scripts/windows/bat-config.ps1`](../../scripts/windows/bat-config.ps1) | bat configuration integration. |
| [`scripts/windows/eza-config.ps1`](../../scripts/windows/eza-config.ps1) | eza configuration integration. |
| [`scripts/windows/fzf-config.ps1`](../../scripts/windows/fzf-config.ps1) | fzf configuration integration. |
| [`scripts/windows/ghostscript-config.ps1`](../../scripts/windows/ghostscript-config.ps1) | Ghostscript configuration integration. |
| [`scripts/windows/git-config.ps1`](../../scripts/windows/git-config.ps1) | Git configuration integration. |
| [`scripts/windows/nerdfonts-install.ps1`](../../scripts/windows/nerdfonts-install.ps1) | Independent Nerd Fonts installer for Windows. |
| [`scripts/windows/starship-config.ps1`](../../scripts/windows/starship-config.ps1) | Starship configuration integration. |
| [`scripts/windows/winutil.ps1`](../../scripts/windows/winutil.ps1) | WinUtil profile integration. |
| [`scripts/windows/zoxide-config.ps1`](../../scripts/windows/zoxide-config.ps1) | zoxide configuration integration. |

For additional tool-specific documentation, see the [bat configuration guide](../guides/tools/bat-config.md) and [fzf configuration guide](../guides/tools/fzf-config.md).

## 12. Maintenance Requirements

Update this document whenever any of the following changes:

- The `$Tools` collection.
- A tool's executable command or WinGet package ID.
- The Terminal-Icons installation behavior.
- Profile download or replacement behavior.
- Profile backup behavior.
- Machine-wide system configuration.
- Setup validation and runtime requirements.
- The separate Nerd Fonts installer or its supported families.

Documented behavior must match the implementation. In particular, do not describe command availability as package verification, a completion message as proof of successful installation, or a backup as proof of safe ownership transfer.
