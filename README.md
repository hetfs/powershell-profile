![HETFS PowerShell Profile](./assets/PowerShell-profile.png)

<div align="center">

# PowerShell Profile

## HETFS LTD Edition

**A consistent, modular, and developer-focused PowerShell environment.**

[![PowerShell](https://img.shields.io/badge/PowerShell-7.0%2B-5391FE?logo=powershell&logoColor=white)](https://github.com/PowerShell/PowerShell)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Linux%20%7C%20macOS-blue)](#platform-support)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

**Same workflow. Same muscle memory. Any OS.**

</div>

---

## Overview

The [HETFS PowerShell Profile](https://github.com/hetfs/powershell-profile) repository provides a modular PowerShell environment for software engineering, DevOps, infrastructure management, and everyday command-line productivity.

It combines a repository-managed profile with independent tool integrations, setup scripts, and explicit configuration ownership rules.

### What the project provides

- A modular, repository-managed PowerShell profile.
- Setup scripts for installing the profile and supporting tools.
- Productivity functions, aliases, and command-line integrations.
- Dedicated configuration scripts for supported applications.
- PowerShell customization points for personal settings.
- Configuration ownership, safety, and idempotency policies.
- Documentation for installation, configuration, and maintenance.

The project prioritizes maintainability, predictable behavior, configuration ownership, and reproducible environments.

## Architecture

The repository has three primary areas of responsibility.

| Area | Responsibility |
|---|---|
| PowerShell profile | Shell initialization, productivity commands, aliases, and customization hooks. |
| Setup and installation | Profile deployment, dependency installation, and selected system configuration. |
| Tool integrations | Independent scripts for managing supported command-line applications and utilities. |

Each tool integration has a defined responsibility and should manage only the configuration resources it owns.

## PowerShell Profile

The repository-managed profile provides shell enhancements for everyday development and system administration.

### Features

- **Modular organization:** Separates initialization and functionality into maintainable sections.
- **PSReadLine integration:** Enhances command-line editing, history, and predictions.
- **Git productivity:** Provides shortcuts and helpers for common Git workflows.
- **Directory navigation:** Supports zoxide and navigation helpers.
- **File utilities:** Provides convenience commands for common terminal operations.
- **Process management:** Includes process and system information helpers.
- **Customization hooks:** Supports documented variable and function overrides.
- **Profile diagnostics:** Provides commands for inspecting profile status and troubleshooting configuration.
- **Tool integrations:** Connects supported applications through dedicated configuration and launcher scripts.

Optional features depend on the availability of their respective applications and modules.

### Commands and Help

Use the profile's help and diagnostic commands to discover available functionality.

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

The available commands depend on the profile version and installed tools.

For the installed command-line tool inventory, see [PowerShell Profile Setup: Installed Tools](./docs/guides/tools/00-pwsh-profile-tools.md).

---

## Customization

Personal configuration should remain separate from repository-managed profile files.

**Do not edit the repository-managed `Microsoft.PowerShell_profile.ps1` directly.**

Changes to managed files may be replaced during repository updates or setup operations.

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

The file is optional. Its resolved path and availability are reported through `Get-ProfileStatus`.

### Supported Overrides

The current profile exposes the following variable overrides.

| Variable | Purpose |
|---|---|
| `$debug_Override` | Overrides the profile debug setting. |
| `$repo_root_Override` | Overrides the repository root URL. |
| `$timeFilePath_Override` | Overrides the profile time-file path. |
| `$updateInterval_Override` | Overrides the declared update interval setting. |
| `$show_help_Override` | Overrides the help display setting. |
| `$EDITOR_Override` | Overrides the editor selection. |

Supported function overrides:

- `Debug-Message_Override`
- `Update-Profile_Override`
- `Update-PowerShell_Override`
- `Clear-Cache_Override`
- `Set-PredictionSource_Override`

Only documented hooks should be treated as supported override points.

Avoid calling an original function from inside its corresponding override unless the implementation explicitly supports that behavior. Otherwise, the call may resolve to the override again and cause recursion.

For implementation details and examples, see the [HETFSCustom customization guide](./docs/architecture/HETFScustom.md).

---

## Quick Start

### Requirements

- Windows for the repository's main setup workflow.
- PowerShell 7.0 or later.
- Internet connectivity for downloading the profile and installing dependencies.
- Administrator privileges for machine-wide configuration performed by the setup script.
- WinGet for installing missing command-line tools.

**Runtime compatibility:** The repository's policy requires PowerShell 7+. Ensure the `setup.ps1` compatibility declaration is aligned with that policy. Its use of `$IsWindows` also requires PowerShell 7.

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

The current setup implementation backs up an existing destination profile before replacing it with the downloaded repository profile.

A backup does not establish ownership or permission to replace user-owned content. Review an existing profile before running setup if it contains personal configuration.

See the [Configuration Ownership, Safety, and Idempotency Policy](./docs/architecture/configuration-ownership.md) for the repository's ownership requirements.

---

## Manual Installation

Clone the repository:

```powershell
git clone https://github.com/hetfs/powershell-profile.git "$env:TEMP\powershell-profile"

Set-Location "$env:TEMP\powershell-profile"
```

Run the setup script:

```powershell
./setup.ps1
```

Review the setup output and restart PowerShell when installation is complete.

The setup script is Windows-focused. The presence of cross-platform integration scripts does not make the complete setup workflow cross-platform.

---

## Command-Line Tools

The setup script defines the following 15 command-line tool packages.

| Category | Tools |
|---|---|
| Version control | Git, LazyGit |
| Download and transfer | Wget2, cURL |
| Archive management | Tar |
| Paging | less |
| Search and navigation | fzf, fd, ripgrep, zoxide |
| File viewing and listing | bat, eza |
| Git enhancement | delta |
| Shell prompt | Starship |
| Privilege elevation | gsudo |

Terminal-Icons is installed separately through PowerShell Gallery.

Nerd Fonts have their own installer and are not part of `setup.ps1`.

For package identifiers, installation behavior, and implementation limitations, see the [installed tools guide](./docs/guides/tools/00-pwsh-profile-tools.md).

---

## Tool Integrations

Tool integrations are maintained independently from the core profile.

Each integration should:

- Define its configuration ownership.
- Validate its inputs and target paths.
- Preserve user-owned configuration.
- Avoid unnecessary writes.
- Support safe installation and removal.
- Provide meaningful validation results.
- Document its dependencies and platform requirements.

### LazyGit

<details>
<summary>LazyGit integration details</summary>

The HETFS LazyGit integration provides managed configuration deployment and a PowerShell launcher.

**Repository files:**

```text
.config/
└── lazygit/
    └── hetfs.yml

scripts/
└── lazygit/
    ├── lazygit-config.ps1
    └── lazygit.ps1
```

**Configuration ownership:**

| Resource | Owner |
|---|---|
| `hetfs.yml` | HETFS |
| `config.yml` | User |
| Repository-specific configuration | Repository |
| Marked `lg` profile block | HETFS |
| Profile content outside the managed block | User |

The integration provides:

- Catppuccin Mocha theme.
- Configured editor integration.
- Delta diff rendering.
- Managed PowerShell `lg` launcher.
- Configuration validation and lifecycle management.
- Preservation of user-owned configuration.

**Install or update:**

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Install
```

**Validate:**

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Test
```

**Preview changes:**

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Install -WhatIf
```

**Remove:**

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Remove
```

**Launch LazyGit:**

```powershell
lg
```

**Check the installed version:**

```powershell
lg --version
```

The `lg` function resolves the repository launcher through `HETFS_POWERSHELL_PROFILE_ROOT`, avoiding a hardcoded local repository path in the managed profile.

The integration has passed configuration deployment, validation, profile integration, launcher, argument forwarding, theme, editor, Delta rendering, and interactive Git operation tests

See the [LazyGit integration guide](./docs/guides/tools/lazygit.md) for architecture, configuration ownership, lifecycle management, and validation details.

</details>

### Windows Integrations

The repository also provides dedicated scripts under `scripts/windows/`.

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

These scripts have individual platform requirements, dependencies, and configuration responsibilities. Review each script before execution.

Available documentation includes:

- [bat configuration](./docs/guides/tools/bat-config.md)
- [fzf configuration](./docs/guides/tools/fzf-config.md)

---

## Platform Support

The repository follows a PowerShell 7+ runtime policy.

Platform support must be evaluated for each component rather than inferred from the presence of PowerShell scripts.

| Component | Windows | Linux | macOS |
|---|---|---|---|
| Core PowerShell profile | Supported | Component-dependent | Component-dependent |
| Main setup workflow | Supported | Not currently supported | Not currently supported |
| LazyGit integration | Validated | Requires validation | Requires validation |
| Windows-specific integrations | Supported | Not applicable | Not applicable |

Cross-platform support is an implementation and testing requirement, not an automatic guarantee.

---

## Repository Structure

The repository's directory layout and file organization are documented separately.

See [STRUCTURE.md](./STRUCTURE.md) for the complete repository structure.

---

## Configuration Ownership

The repository follows three configuration ownership categories.

1. **Installer-owned configuration files:** Files that an installer is authorized to create or replace under the applicable ownership rules.
2. **Installer-managed profile sections:** Clearly marked sections within a profile that an integration may maintain without changing content outside their boundaries.
3. **User-owned configuration:** Personal files and content that repository scripts must preserve.

The ownership policy defines requirements for installation, updates, removal, validation, and recovery.

Read the [Configuration Ownership, Safety, and Idempotency Policy](./docs/architecture/configuration-ownership.md) before creating or modifying an integration.

---

## Design Principles

The project follows these principles:

- **Clear ownership:** Repository-managed and user-owned configuration remain separate.
- **Modularity:** Profile functionality and tool integrations have distinct responsibilities.
- **Idempotency:** Repeated configuration runs should avoid unnecessary changes.
- **Safe modification:** Managed profile sections must not overwrite unrelated user content.
- **Explicit dependencies:** Scripts should identify required tools and platform capabilities.
- **Verifiable outcomes:** Installation and configuration results should be reported accurately.
- **Maintainability:** Documentation and implementation should describe the same behavior.
- **Cross-platform awareness:** Platform support must be declared and verified for each component.

These are project requirements and design goals. They should not be interpreted as a claim that every existing script already implements every requirement.

---

## Documentation

| Document | Description |
|---|---|
| [Contributing.md](./Contributing.md) | Contribution workflow and repository conventions. |
| [configuration-ownership.md](./docs/architecture/configuration-ownership.md) | Configuration ownership, safety, and idempotency policy. |
| [HETFScustom.md](./docs/architecture/HETFScustom.md) | Personal profile customization and supported overrides. |
| [setup-profil-tools.md](./docs/architecture/setup-profil-tools.md) | Setup and profile tools architecture. |
| [00-pwsh-profile-tools.md](./docs/guides/tools/00-pwsh-profile-tools.md) | Installed command-line tools and setup behavior. |
| [lazygit.md](./docs/guides/tools/lazygit.md) | LazyGit integration, configuration ownership, and validation. |
| [bat-config.md](./docs/guides/tools/bat-config.md) | bat integration guide. |
| [fzf-config.md](./docs/guides/tools/fzf-config.md) | fzf integration guide. |
| [STRUCTURE.md](./STRUCTURE.md) | Repository structure and file organization. |

---

## Acknowledgments

This project acknowledges the work and ideas of the PowerShell and command-line tooling communities.

Projects used or integrated by this repository include:

- [Zoxide](https://github.com/ajeetdsouza/zoxide)
- [Starship](https://starship.rs/)
- [Nerd Fonts](https://www.nerdfonts.com/)
- [PSReadLine](https://github.com/PowerShell/PSReadLine)
- [Terminal-Icons](https://github.com/devblackops/Terminal-Icons)
- [LazyGit](https://github.com/jesseduffield/lazygit)
- [Delta](https://github.com/dandavison/delta)
- [Chris Titus Tech](https://github.com/ChrisTitusTech)

---

## Support and Contributions

- Report issues and request features through [GitHub Issues](https://github.com/hetfs/powershell-profile/issues).
- Review contribution requirements in [Contributing.md](./Contributing.md).
- Use `Get-ProfileHelp` and `Get-ProfileStatus` for profile assistance and diagnostics.

---

## Happy PowerShelling!

<div align="center">

[![Star History Chart](https://api.star-history.com/svg?repos=hetfs/powershell-profile&legend=top-left)](https://www.star-history.com/#hetfs/powershell-profile&legend=top-left)

**HETFS LTD. — Code for a Brighter Future**

</div>
