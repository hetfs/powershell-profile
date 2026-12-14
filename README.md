![HETFS PowerShell Profile](./assets/PowerShell-profile.png)

<div align="center">

# PowerShell Profile

## HETFS LTD Edition

</div>

A modular PowerShell environment designed to provide a consistent, practical, and developer-focused command-line experience.

The [`hetfs/powershell-profile`](https://github.com/hetfs/powershell-profile) repository provides:

- A repository-managed PowerShell profile.
- A setup script for installing the profile and supporting tools.
- PowerShell productivity functions, aliases, and command-line integrations.
- Separate Windows integration scripts for configuring supported tools.
- Explicit customization points that keep personal settings separate from managed profile code.
- Documentation for configuration ownership, installation, and customization.

The project prioritizes maintainability, predictable behavior, and clear ownership of configuration files.

---

## Overview

The repository contains three main areas of functionality.

| Area | Responsibility |
|---|---|
| PowerShell profile | Provides shell initialization, productivity commands, and supported customization hooks. |
| Setup and installation | Downloads the managed profile, installs missing command-line tools, and configures selected system settings. |
| Tool integrations | Provides individual scripts for configuring supported command-line applications and Windows-specific utilities. |

The profile and its supporting scripts are maintained in the same repository, but each integration has a separate responsibility.

## PowerShell Profile

The repository-managed profile provides functions, aliases, and shell enhancements for everyday development and system administration.

### Features

- **Modular profile organization:** Separates profile initialization and functionality into maintainable sections.
- **PSReadLine integration:** Provides command-line editing, history, and prediction enhancements.
- **Git productivity:** Includes shortcuts and helpers for common Git workflows.
- **Directory navigation:** Supports zoxide integration and navigation helpers.
- **File and directory utilities:** Provides convenience commands for common terminal operations.
- **Process and system utilities:** Includes helpers for process management and system information.
- **Customization hooks:** Supports documented variable and function overrides.
- **Profile diagnostics:** Provides commands for inspecting profile status and troubleshooting configuration.

Optional tools and integrations depend on their availability and the relevant configuration scripts.

### Commands and Help

Use the profile's help and diagnostic commands to discover available functionality:

```powershell
# Display profile help
Get-ProfileHelp

# Display profile status
Get-ProfileStatus

# Display formatted profile status
Show-ProfileStatus

# Find a profile command
Find-ProfileCommand -Name 'git'
```

The available commands depend on the profile version and the tools installed on the system.

For the installed command-line tool inventory, see [PowerShell Profile Setup: Installed Tools](./docs/guides/tools/00-pwsh-profile-tools.md).

---

## Customization

Personal configuration should remain separate from repository-managed profile files.

**Do not edit the repository-managed `Microsoft.PowerShell_profile.ps1` directly.** Changes to managed files can be replaced by repository updates or the setup process.

There are two supported locations for personal customization.

### 1. All-hosts Profile

Use `Edit-Profile` or its `ep` alias to open the current user's all-hosts profile.

```powershell
# Open the all-hosts profile
Edit-Profile

# Shortcut
ep
```

Use this file for personal settings that should apply across PowerShell hosts.

### 2. HETFSCustom.ps1

Create `HETFSCustom.ps1` in the same directory as the current-host profile.

The managed profile loads this file during initialization, before defining its core functions. This provides a separate location for supported variable and function overrides.

The file is optional. The profile reports its resolved path and availability through `Get-ProfileStatus`.

### Supported Overrides

The current profile exposes the following variable overrides:

| Variable | Purpose |
|---|---|
| `$debug_Override` | Overrides the profile debug setting. |
| `$repo_root_Override` | Overrides the repository root URL. |
| `$timeFilePath_Override` | Overrides the profile time-file path. |
| `$updateInterval_Override` | Overrides the declared update interval setting. |
| `$show_help_Override` | Overrides the help display setting. |
| `$EDITOR_Override` | Overrides the editor selection. |

The following function overrides are supported:

- `Debug-Message_Override`
- `Update-Profile_Override`
- `Update-PowerShell_Override`
- `Clear-Cache_Override`
- `Set-PredictionSource_Override`

Only these documented hooks should be treated as supported override points. Do not assume that similarly named functions or undocumented hooks are available.

Avoid calling the original function from inside its corresponding override unless the implementation explicitly supports that behavior. Otherwise, the call may resolve to the override again and cause recursion.

For implementation details and examples, see the [HETFSCustom customization guide](./docs/architecture/HETFScustom.md).

---

## Quick Start

### Requirements

- Windows for the repository's main setup workflow.
- PowerShell 7.0 or later, in accordance with the repository configuration policy.
- Internet connectivity for downloading the profile and installing dependencies.
- Administrator privileges for machine-wide configuration performed by the setup script.
- WinGet for installing missing command-line tools.

**Important:** The current `setup.ps1` header still declares Windows PowerShell 5.1 compatibility, while its platform validation uses `$IsWindows`, a PowerShell 7 variable. The script's declared runtime compatibility must be aligned with the repository's PowerShell 7+ policy.

### Installation

Run PowerShell as Administrator and execute:

```powershell
irm https://raw.githubusercontent.com/hetfs/powershell-profile/main/setup.ps1 | iex
```

The setup script currently:

1. Configures the PowerShell telemetry opt-out at machine scope.
2. Downloads and installs the repository-managed profile.
3. Installs missing command-line tools through WinGet when available.
4. Installs the Terminal-Icons module from PowerShell Gallery.
5. Displays a completion message and recommends restarting PowerShell.

The setup script defines 15 WinGet package entries. It checks executable availability before attempting installation, so it does not guarantee that every package is installed through WinGet.

### Existing Profile Warning

The current setup implementation backs up an existing destination profile and then replaces it with the downloaded repository profile.

A backup does not establish ownership or permission to replace user-owned content. Review the existing profile before running setup if it contains personal configuration.

See the [Configuration Ownership, Safety, and Idempotency Policy](./docs/architecture/configuration-ownership.md) for the repository's required ownership rules.

---

## Manual Installation

Clone the repository:

```powershell
git clone https://github.com/hetfs/powershell-profile.git "$env:TEMP\powershell-profile"

Set-Location "$env:TEMP\powershell-profile"
```

Run the setup script:

```powershell
.\setup.ps1
```

Review the setup output and restart PowerShell when installation is complete.

The setup script is Windows-focused. The presence of cross-platform integration scripts does not make the complete setup workflow cross-platform.

---

## Command-Line Tools

The setup script defines the following 15 command-line tool packages:

| Category | Tools |
|---|---|
| Version control | Git, lazygit |
| Download and transfer | Wget2, cURL |
| Archive management | Tar |
| Paging | less |
| Search and navigation | fzf, fd, ripgrep, zoxide |
| File viewing and listing | bat, eza |
| Git enhancement | delta |
| Shell prompt | Starship |
| Privilege elevation | gsudo |

Terminal-Icons is installed separately through PowerShell Gallery. Nerd Fonts have their own installer and are not part of `setup.ps1`.

For package identifiers, installation behavior, and implementation limitations, see the [installed tools guide](./docs/guides/tools/00-pwsh-profile-tools.md).

---

## Windows Tool Integrations

The repository provides individual scripts under `scripts/windows/`.

| Script | Responsibility |
|---|---|
| `bat-config.ps1` | bat configuration integration. |
| `eza-config.ps1` | eza configuration integration. |
| `fzf-config.ps1` | fzf configuration integration. |
| `ghostscript-config.ps1` | Ghostscript integration. |
| `git-config.ps1` | Git configuration integration. |
| `nerdfonts-install.ps1` | Nerd Fonts installation. |
| `starship-config.ps1` | Starship configuration integration. |
| `winutil.ps1` | WinUtil profile integration. |
| `zoxide-config.ps1` | zoxide configuration integration. |

These scripts have their own platform requirements, dependencies, and configuration responsibilities. Check each script before execution.

Tool-specific documentation is available for:

- [bat configuration](./docs/guides/tools/bat-config.md)
- [fzf configuration](./docs/guides/tools/fzf-config.md)

---

## Repository Structure

The repository's directory layout and file organization are documented separately.

See [`structure.md`](./structure.md) for the complete repository structure.

---

## Configuration Ownership

The repository follows three configuration ownership categories:

1. **Installer-owned configuration files:** Files that an installer is authorized to create or replace under the applicable ownership rules.
2. **Installer-managed profile sections:** Clearly marked sections within a profile that an integration may maintain without changing content outside their boundaries.
3. **User-owned configuration:** Personal files and content that repository scripts must preserve.

The ownership policy defines the requirements for installation, updates, removal, validation, and recovery.

Read the [Configuration Ownership, Safety, and Idempotency Policy](./docs/architecture/configuration-ownership.md) before creating or modifying an integration.

---

## Design Principles

The project follows these principles:

- **Clear ownership:** Repository-managed and user-owned configuration remain separate.
- **Modularity:** Profile functionality and tool integrations have distinct responsibilities.
- **Idempotency:** Repeated configuration runs should avoid unnecessary changes.
- **Safe modification:** Managed profile sections must not overwrite unrelated user content.
- **Explicit dependencies:** Scripts should identify the tools and platform capabilities they require.
- **Verifiable outcomes:** Installation and configuration results should be reported accurately.
- **Maintainability:** Documentation and implementation should describe the same behavior.
- **Cross-platform awareness:** Platform support must be declared and verified for each component.

These are project requirements and design goals. They should not be interpreted as a claim that every existing script already implements every requirement.

---

## Documentation

| Document | Description |
|---|---|
| [`Contributing.md`](./Contributing.md) | Contribution workflow and repository conventions. |
| [`configuration-ownership.md`](./docs/architecture/configuration-ownership.md) | Configuration ownership, safety, and idempotency policy. |
| [`HETFScustom.md`](./docs/architecture/HETFScustom.md) | Personal profile customization and supported overrides. |
| [`setup-profil-tools.md`](./docs/architecture/setup-profil-tools.md) | Setup and profile tools architecture documentation. |
| [`00-pwsh-profile-tools.md`](./docs/guides/tools/00-pwsh-profile-tools.md) | Installed command-line tools and setup behavior. |
| [`bat-config.md`](./docs/guides/tools/bat-config.md) | bat integration guide. |
| [`fzf-config.md`](./docs/guides/tools/fzf-config.md) | fzf integration guide. |

---

## Acknowledgments

This project acknowledges the work and ideas of the PowerShell and command-line tooling communities.

Projects used or integrated by this repository include:

- [Zoxide](https://github.com/ajeetdsouza/zoxide)
- [Starship](https://starship.rs/)
- [Nerd Fonts](https://www.nerdfonts.com/)
- [PSReadLine](https://github.com/PowerShell/PSReadLine)
- [Terminal-Icons](https://github.com/devblackops/Terminal-Icons)
- [Chris Titus Tech](https://github.com/ChrisTitusTech)

---

## Support and Contributions

- Report issues and request features through [GitHub Issues](https://github.com/hetfs/powershell-profile/issues).
- Review the contribution requirements in [`Contributing.md`](./Contributing.md).
- Use `Get-ProfileHelp` and `Get-ProfileStatus` for profile assistance and diagnostics.

---

## Happy PowerShelling!

[![Star History Chart](https://api.star-history.com/svg?repos=hetfs/powershell-profile&legend=top-left)](https://www.star-history.com/#hetfs/powershell-profile&legend=top-left)
