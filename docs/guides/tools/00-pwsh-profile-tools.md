# PowerShell Profile Setup: Installed Tools

This document describes the command-line tools, PowerShell modules, Windows utilities, and optional Nerd Fonts associated with the `powershell-profile` setup process.

The repository uses separate installation responsibilities:

- `setup.ps1` installs the PowerShell profile, configured command-line tools, and the Terminal-Icons module.
- `scripts/windows/nerdfonts-install.ps1` independently installs selected Nerd Fonts for the current Windows user.
- Existing system utilities may satisfy command-availability checks without requiring another package installation.

The inventory below reflects the current scripts. It does not imply that every configured package is installed on every machine.

## 1. Core Command-Line Tools

The `setup.ps1` script defines **15 command-line tools** in its `$Tools` collection.

Each definition contains:

- `Name`: Display name.
- `Cmd`: Executable command checked by the installer.
- `Id`: WinGet package identifier used when the executable is unavailable.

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

**Inventory clarification:** Tar is part of the 15 configured tools. It is not excluded from `$Tools`. Its installation is skipped when an executable named `tar` is already available.

## 2. PowerShell Modules

In addition to the command-line tools, `setup.ps1` invokes PowerShell Gallery installation for the **Terminal-Icons** module.

| Module | Purpose | Installation Method |
|---|---|---|
| **Terminal-Icons** | Adds file and directory icons to PowerShell directory listings in supported terminals. | PowerShell `Install-Module` from PSGallery |

Project: [Terminal-Icons on GitHub](https://github.com/devblackops/Terminal-Icons)

The setup script uses:

- Repository: `PSGallery`
- Scope: `CurrentUser`
- `-Force`
- `-SkipPublisherCheck`

Terminal-Icons is installed separately from the WinGet tools. It is not defined in `$Tools` and is excluded from the 15-tool inventory.

The current implementation invokes `Install-Module` during each setup run. It does not perform an explicit installed-module version check before invoking the installation command.

## 3. Existing Windows Utilities

Windows may provide executables that satisfy the setup script's command-availability checks.

Two relevant commands are:

| Utility | Command | Description | Possible Windows Implementation |
|---|---|---|---|
| **Tar** | `tar` | Archive creation and extraction utility. | Windows-provided `bsdtar` through libarchive |
| **cURL** | `curl` | HTTP and network data transfer utility. | Windows-provided cURL executable |

Windows installations may provide these executables through:

- `C:\Windows\System32\tar.exe`
- `C:\Windows\System32\curl.exe`

The exact executable path and implementation depend on the Windows installation.

### 3.1 Command Availability Detection

The setup script uses `Get-Command` with `-CommandType Application` to check for executable commands.

When a command is available, the installer skips the corresponding WinGet installation.

This behavior applies to all configured tools, including `tar` and `curl`.

Command availability does not establish:

- The executable's package provenance.
- Its installation source.
- Its version.
- Whether it meets a particular version requirement.
- Whether it is the implementation expected by the configured package definition.

The current setup script checks executable availability, not package identity or version compliance.

### 3.2 Tar and cURL Inventory

Tar and cURL both have explicit entries in `$Tools`.

| Command | WinGet Package ID | Installer Behavior |
|---|---|---|
| `tar` | `GnuWin32.Tar` | Skips WinGet installation when an executable named `tar` is available. |
| `curl` | `cURL.cURL` | Skips WinGet installation when an executable named `curl` is available. |

The presence of Windows-provided executables can therefore prevent the corresponding WinGet packages from being installed.

The configured package definitions remain part of the core inventory regardless of whether installation is skipped.

## 4. Optional Nerd Fonts

Nerd Fonts provide additional glyphs for terminal rendering, prompt symbols, file icons, and enhanced command-line presentation.

The repository provides a separate installer:

`scripts/windows/nerdfonts-install.ps1`

This script is independent of `setup.ps1`.

### 4.1 Supported Font Families

The installer supports five font families:

| Font Family | Description | Supported Alias |
|---|---|---|
| **Hack Nerd Font** | Monospaced font with programming-oriented glyphs and Nerd Font icons. | None |
| **FiraCode Nerd Font** | Monospaced programming font with programming ligatures and additional icons. | None |
| **JetBrainsMono Nerd Font** | Developer-focused monospaced font with programming ligatures and Nerd Font glyphs. | None |
| **CodeNewRoman Nerd Font** | Monospaced programming font with Nerd Font glyph support. | `Code Pro` |
| **Meslo Nerd Font** | Monospaced font commonly used with terminal prompts and Powerline-compatible symbols. | `MesloLGS NF` |

Official resources:

- [Nerd Fonts](https://www.nerdfonts.com/)
- [Nerd Fonts GitHub](https://github.com/ryanoasis/nerd-fonts)
- [Nerd Fonts Releases](https://github.com/ryanoasis/nerd-fonts/releases)

### 4.2 Installation Behavior

The Nerd Fonts installer:

1. Requires Windows and PowerShell 7.0 or later.
2. Defaults to all five configured font families.
3. Downloads archives from the official Nerd Fonts release.
4. Downloads the official `SHA-256.txt` checksum manifest.
5. Verifies each selected archive against its published SHA-256 checksum.
6. Extracts matching patched TTF and OTF font files.
7. Installs fonts in the current user's Windows Fonts directory.
8. Registers installed fonts under the current user's Windows font registry.
9. Skips identical installed font files unless `-Force` is specified.
10. Reports installation, update, skipped, pending-restart, and failure results.

The installer does not require administrator privileges for normal per-user font installation. Administrator privileges are required when Windows must schedule a locked font file for replacement after a restart.

### 4.3 Installation Scope

The installer manages fonts for the current Windows user.

It does not install fonts system-wide.

Its default installation directory is:

`$env:LOCALAPPDATA\Microsoft\Windows\Fonts`

The script also uses the current user's font registry:

`HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts`

### 4.4 Installer Parameters

| Parameter | Purpose |
|---|---|
| `-Fonts` | Selects one or more supported font families or aliases. Defaults to all configured families. |
| `-Force` | Reinstalls selected font files, including files that are already identical. |
| `-DownloadAttempts` | Sets the number of download attempts per asset. Defaults to `3`. |
| `-DownloadTimeoutSeconds` | Sets the HTTP request timeout. Defaults to `120` seconds. |

The installer verifies downloaded archives against the official release checksum manifest. This verifies archive integrity against the published checksum; it does not independently establish the publisher's identity.

### 4.5 Installation Boundary

Nerd Fonts are optional profile dependencies.

They are not part of the 15-tool WinGet collection and are not installed by `setup.ps1`.

The separate Nerd Fonts installer is Windows-specific and can be run independently of the main profile setup process.

For consistent prompt and icon rendering, select a Nerd Font variant rather than the original font family.

## 5. Main Setup Script Behavior

The `setup.ps1` script performs more than command-line tool installation.

Its current workflow includes:

1. Checks the execution environment.
2. Checks administrator privileges.
3. Checks internet connectivity by contacting GitHub.
4. Sets the PowerShell telemetry opt-out at machine scope.
5. Downloads the repository's current-host PowerShell profile.
6. Creates the profile directory when necessary.
7. Downloads the profile to a temporary file in the destination directory.
8. Creates a timestamped backup when the destination profile already exists.
9. Replaces the destination profile with the downloaded profile.
10. Checks and installs configured command-line tools.
11. Invokes Terminal-Icons installation from PowerShell Gallery.

### 5.1 Setup Requirements

The script's declared requirements include:

- Windows.
- Windows PowerShell 5.1 or PowerShell 7+.
- Administrator privileges.
- Internet connectivity.
- WinGet for developer tool installation.

The repository's current profile and individual integration scripts may impose stricter runtime requirements than the setup script's header. Check the requirements of the script being executed rather than assuming that every repository component supports Windows PowerShell 5.1.

### 5.2 Profile Installation and Backup

The main setup script targets:

`$PROFILE.CurrentUserCurrentHost`

It downloads the repository profile from:

`https://raw.githubusercontent.com/hetfs/powershell-profile/main/Microsoft.PowerShell_profile.ps1`

When a destination profile already exists, the setup script creates a timestamped backup in the same directory before replacing it.

The backup filename follows this pattern:

`oldprofile-yyyyMMdd-HHmmss-fff.ps1`

The downloaded profile is staged in a temporary file in the destination directory before replacement.

**Ownership consideration:** The current implementation backs up and replaces an existing profile without first establishing whether that destination is repository-owned or user-owned. The existence of a backup does not establish authorization to replace user-owned content. This behavior must be considered when applying the repository's configuration ownership policy.

### 5.3 Telemetry Preference

The setup script sets:

`POWERSHELL_TELEMETRY_OPTOUT=1`

The environment variable is written at machine scope through the .NET environment API.

This operation requires the elevated privileges expected by the setup script.

### 5.4 Installation Failure Reporting

The setup script checks WinGet's native exit code after package installation and reports failed package installations.

However, the overall setup process does not provide a centralized verification report for every installed component. A completed setup message should not be interpreted as proof that every configured tool, module, and profile operation succeeded.

## 6. Command-Line Tool Installation Logic

The configured tools use a command-detection approach.

For each entry in `$Tools`, the installer:

1. Checks whether WinGet is available.
2. Checks whether the configured executable command is available.
3. Skips the package when the executable already exists.
4. Invokes WinGet with the configured package ID when the executable is missing.
5. Checks the WinGet process exit code.
6. Reports installation failures.

The WinGet installation uses the package ID and exact-match options, accepts the source and package agreements, and requests silent installation.

### 6.1 Command Detection Versus Package Provenance

The `Cmd` property identifies the executable checked by the installer.

The `Id` property identifies the corresponding WinGet package.

These properties represent different things.

For example, an executable may already be available through:

- Windows.
- Another package manager.
- A manually installed application.
- A different software distribution method.

The setup script skips installation when the executable is available, regardless of its origin.

It does not verify that the existing executable belongs to the configured WinGet package.

### 6.2 Dependency Verification Limitations

The current setup script does not perform a general version-compliance check for the configured tools.

Executable availability is not equivalent to:

- Version verification.
- Package provenance verification.
- Functional testing.
- Confirmation that the executable meets a minimum supported version.

These checks must be implemented separately if they become requirements.

## 7. Core Tools Summary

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

The total represents configured WinGet tool definitions, not the number of packages guaranteed to be installed.

Actual installation attempts depend on executable availability and the result of the WinGet operation.

## 8. Installation Scope Summary

The following table distinguishes the components managed by the main setup script from separate installers and existing system utilities.

| Component | Management Method | Included in Core Tool Count |
|---|---|---|
| 15 command-line tools | WinGet, when the configured executable is missing | Yes |
| Terminal-Icons | PowerShell `Install-Module` from PSGallery | No |
| Windows-provided Tar | Existing executable may satisfy the command check | Yes |
| Windows-provided cURL | Existing executable may satisfy the command check | Yes |
| Nerd Fonts | Separate `scripts/windows/nerdfonts-install.ps1` installer | No |
| PowerShell telemetry preference | Machine-scope environment variable | No |
| PowerShell profile | Downloaded and installed by `setup.ps1` | No |

This separation keeps the core command-line tool inventory distinct from PowerShell modules, profile installation, system configuration, optional fonts, and existing Windows utilities.

## 9. Related Repository Resources

| Resource | Responsibility |
|---|---|
| `setup.ps1` | Main profile setup, command-line tool installation, Terminal-Icons installation, and telemetry preference. |
| `Microsoft.PowerShell_profile.ps1` | Repository-managed PowerShell profile. |
| `scripts/windows/nerdfonts-install.ps1` | Independent Nerd Fonts installer for Windows. |
| `scripts/windows/bat-config.ps1` | bat configuration integration. |
| `scripts/windows/eza-config.ps1` | eza configuration integration. |
| `scripts/windows/fzf-config.ps1` | fzf configuration integration. |
| `scripts/windows/starship-config.ps1` | Starship configuration integration. |
| `scripts/windows/zoxide-config.ps1` | zoxide configuration integration. |

For ownership rules governing installer-managed files and PowerShell profile sections, see the [Configuration Ownership, Safety, and Idempotency Policy](../../architecture/configuration-ownership.md).

For personal profile customization, see the [PowerShell Profile Customization Guide](../../architecture/HETFScustom.md).

---

**Maintenance note:** Update this inventory whenever `$Tools`, the Terminal-Icons installation behavior, the Nerd Fonts installer, or the main setup workflow changes. Tool counts and installation claims must always match the current scripts.
