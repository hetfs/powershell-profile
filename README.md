# PowerShell Profile & DevTools

## **HETFS LTD Edition**

A production-grade PowerShell environment with a **bootstrap-first DevTools system** for managing developer tools at scale.

</div>

A **fully modular PowerShell environment** that transforms your terminal into a **powerful, reproducible, developer-focused workspace**.

This repository unifies a **modern PowerShell profile** with **DevTools**, a data-driven toolkit for bootstrapping and managing developer tools efficiently.

It is designed for **maintainability**, **extensibility**, and **long-term productivity**.

---

## Overview

This project provides:

- A **modular PowerShell profile** optimized for daily development.
- A **bootstrap-first DevTools system** for installing, validating, and managing developer tools.
- Safe defaults with explicit override points for customization.
- First-class support for **local usage**, **CI pipelines**, and **automation**.

Each component works seamlessly together while remaining fully usable independently.

---

## PowerShell Profile

The PowerShell profile enhances your shell with modern tooling, **smart defaults**, and productivity shortcuts without sacrificing reliability or maintainability.

Check out the [Installed Tools](./docs/pwsh-profile-tools.md) document.

### Key Features

1. **Modular architecture** clear separation of concerns with readable, maintainable sections.
2. **Starship prompt** fast, cross-shell prompt with rich context and deep customization.
3. **Smart navigation** zoxide-powered directory jumping.
4. **Terminal icons** improved file and folder visibility.
5. **Auto-updating** built-in checks for PowerShell and profile updates.
6. **Override system** safe customization without modifying core files.
7. **Developer-focused defaults** Git shortcuts, completions, and quality-of-life enhancements.
8. **Debug-friendly** dedicated debug mode for quickly isolating profile issues.

### What's Included

The profile includes productivity features and helper commands for everyday terminal workflows.

- **PSReadLine enhancements:** Custom colors, list-view predictions, and shell-friendly key bindings.
- **Optional integrations:** `Terminal-Icons`, `oh-my-posh`, and `zoxide` startup support.
- **Git shortcuts:** `gs`, `ga`, `gcom`, `gp`, `gpull`, `gcl`, and `lazyg`.
- **File helpers:** `touch`, `mkcd`, `trash`, `ff`, `head`, `sed`, and `which`.
- **Process and system helpers:** `pgrep`, `pkill`, `k9`, `uptime`, `windev`, `winutil`, and `winutildev`.
- **Navigation and listing:** `g`, `docs`, `la`, and `ll`.

Run `Show-Help` in PowerShell to see the available commands and their descriptions.

### Theme

The profile uses **Catppuccin Mocha** as its default visual theme, providing a consistent terminal experience.

### Customize

Keep personal customizations separate from the managed profile.

**Do not edit `Microsoft.PowerShell_profile.ps1` directly.** Repository updates may replace managed profile files, so direct changes can be lost.

Use the `Edit-Profile` command or its `ep` shortcut to open the all-hosts profile and add personal settings.

You can also create a separate `HETFSCustom.ps1` file beside `Microsoft.PowerShell_profile.ps1`. The profile loads this file before applying its override settings, allowing personal variables and function overrides to be defined without modifying the managed profile.

This separation makes profile updates easier to maintain while preserving your personal configuration.

### Supported Overrides

The profile provides explicit override points for supported variables and functions.

**Variable overrides**

- `$EDITOR_Override`
- `$debug_Override`
- `$repo_root_Override`
- `$show_help_Override`
- `$timeFilePath_Override`
- `$updateInterval_Override`

**Function overrides**

- `Debug-Message_Override`
- `Update-Profile_Override`
- `Update-PowerShell_Override`
- `Clear-Cache_Override`
- `Get-Theme_Override`
- `WinUtilDev_Override`
- `Set-PredictionSource_Override`

Define these overrides in `HETFSCustom.ps1` or your personal profile.

**Important:** Avoid calling the original function from inside its corresponding override. Doing so can cause recursive calls instead of executing the original implementation.

For detailed examples and customization guidance, see the [HETFSCustom.ps1 Complete Customization Guide](./docs/HETFScustom.md).

---

## Quick Start

### Prerequisites

- PowerShell 7.0 or newer
- Internet access for downloads
- Administrator privileges for full installation
- Winget (Windows 10 1809+ or Windows 11)

### One-Line Installation

Run as Administrator:

```powershell
irm https://raw.githubusercontent.com/hetfs/powershell-profile/main/setup.ps1 | iex
```

This installs the profile, required tools, and optional enhancements automatically.

---

## Manual Installation

Clone or download the repository:

```powershell
git clone https://github.com/hetfs/powershell-profile.git "$env:TEMP\powershell-profile"
Set-Location "$env:TEMP\powershell-profile"
```

Run the setup script:

```powershell
.\setup.ps1
```

Restart your terminal when complete.

---

## Essential Commands

```powershell
# Quick help
Show-Help

# Profile management
ep               # Edit profile
Update-Profile   # Update from repository
reload-profile   # Reload profile without restarting

# Git workflow
gs               # git status
ga               # git add .
gc "msg"         # git commit -m "msg"
lazyg "msg"      # add, commit, and push

# Navigation
z <folder>       # Smart directory jump
docs             # Go to Documents
dtop             # Go to Desktop
la               # List all files

# System
admin | su       # Open elevated terminal
uptime           # System uptime
sysinfo          # System information
```

---

## Configuration Files

| File | Purpose | Location |
|---|---|---|
| Main Profile | Core profile logic | `$PROFILE` |
| Custom Overrides | Personal settings | `$HOME\Documents\PowerShell\profile.ps1` |
| Extended Custom | Extra functions and overrides | `$HOME\Documents\PowerShell\HETFSCustom.ps1` |
| Starship Config | Prompt styling | `$HOME\.config\starship.toml` |

For additional customization, see [HETFSCustom.ps1 Complete Customization Guide](./docs/HETFScustom.md).

---

## DevTools

**DevTools** is a modular, **data-driven PowerShell toolkit** for bootstrapping, installing, validating, and managing developer tools in a reproducible way.

- **Bootstrap-first workflow:** Execute locally or directly from GitHub with zero setup.
- **Declarative tool definitions:** Tools describe themselves as data, separating logic from configuration.
- **Extendable and testable:** Easy to maintain as your toolchain evolves.

---

## Design Goals

- **Bootstrap-driven:** Minimal loader detects local versus online execution.
- **Declarative:** Tool definitions describe themselves as data.
- **Scalable:** Add tools without modifying core logic.
- **CI-safe:** Runs consistently in local shells, CI pipelines, and automation.
- **Backend-agnostic:** Supports WinGet, Chocolatey, and GitHub Releases.

---

## DevTools Quick Start (Recommended)

Run DevTools directly from GitHub:

```powershell
iex (irm https://raw.githubusercontent.com/hetfs/powershell-profile/main/DevToolsBootstrap.ps1)
```

This process:

- Detects a local DevTools checkout if available.
- Otherwise executes DevTools directly from GitHub.
- Initializes the environment and loads tool registries.
- Runs with safe defaults, with no cloning required.

---

## Local Usage (Optional)

For customization or offline workflows:

```bash
git clone https://github.com/hetfs/powershell-profile.git
cd powershell-profile
```

Run the bootstrap locally:

```powershell
.\DevToolsBootstrap.ps1
```

Or invoke DevTools directly:

```powershell
.\DevTools\DevTools.ps1
```

---

## Supported Tooling

Optional but supported backends:

- [Git](https://git-scm.com/)
- [Winget](https://learn.microsoft.com/windows/package-manager/winget/)
- [Chocolatey](https://chocolatey.org/)
- [PowerShell](https://learn.microsoft.com/powershell/scripting/install/installing-powershell)

---

## Acknowledgments

Inspired by the work of [Chris Titus Tech](https://github.com/ChrisTitusTech/powershell-profile).

Built with and powered by:

- [Zoxide](https://github.com/ajeetdsouza/zoxide)
- [Starship](https://starship.rs/)
- [Nerd Fonts](https://www.nerdfonts.com/)
- [PSReadLine](https://github.com/PowerShell/PSReadLine)
- [Terminal-Icons](https://github.com/devblackops/Terminal-Icons)

---

## Support

- Issues and feature requests: [GitHub Issues](https://github.com/hetfs/powershell-profile/issues)
- Quick help inside PowerShell:

```powershell
Show-Help
```

---

<div align="center">

# **Happy PowerShelling!**

</div>

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=hetfs/powershell-profile\&type=date\&legend=top-left)](https://www.star-history.com/#hetfs/powershell-profile&type=date&legend=top-left)
