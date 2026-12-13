# PowerShell Profile Setup: Installed Tools

This document describes the command-line tools, PowerShell modules, built-in Windows utilities, and optional Nerd Fonts associated with the PowerShell profile setup process.

The `setup.ps1` script uses WinGet to install missing command-line tools. Before installing a package, it checks whether the corresponding executable command is already available. Existing commands are skipped, regardless of their installation source.

## Core Command-Line Tools

The following 14 tools are defined in the setup script's `$Tools` collection.

| Tool | Command | Description | Installation Method | WinGet Package ID | Project |
|---|---|---|---|---|---|
| **gsudo** | `gsudo` | Windows sudo-like elevation tool for running commands with administrator privileges. | WinGet, if missing | `gerardog.gsudo` | [GitHub](https://github.com/gerardog/gsudo) |
| **Git** | `git` | Distributed version control system for tracking code changes. | WinGet, if missing | `Git.Git` | [Git](https://git-scm.com/) |
| **lazygit** | `lazygit` | Terminal-based user interface for Git operations. | WinGet, if missing | `JesseDuffield.lazygit` | [GitHub](https://github.com/jesseduffield/lazygit) |
| **Wget2** | `wget2` | HTTP/HTTPS downloader for retrieving files and resources. | WinGet, if missing | `GNU.Wget2` | [GitHub](https://github.com/rockdaboot/wget2) |
| **cURL** | `curl` | Command-line tool for transferring data using URLs and various network protocols. | WinGet, if missing | `cURL.cURL` | [cURL](https://curl.se/) |
| **less** | `less` | Terminal pager for viewing and navigating text output. | WinGet, if missing | `jftuga.less` | [GitHub](https://github.com/jftuga/less) |
| **fzf** | `fzf` | General-purpose command-line fuzzy finder. | WinGet, if missing | `junegunn.fzf` | [GitHub](https://github.com/junegunn/fzf) |
| **bat** | `bat` | `cat` replacement with syntax highlighting and Git integration. | WinGet, if missing | `sharkdp.bat` | [GitHub](https://github.com/sharkdp/bat) |
| **fd** | `fd` | Fast, user-friendly alternative to `find` for locating files and directories. | WinGet, if missing | `sharkdp.fd` | [GitHub](https://github.com/sharkdp/fd) |
| **ripgrep** | `rg` | Fast recursive text-search utility and alternative to `grep`. | WinGet, if missing | `BurntSushi.ripgrep.MSVC` | [GitHub](https://github.com/BurntSushi/ripgrep) |
| **delta** | `delta` | Syntax-highlighting pager for Git diffs. | WinGet, if missing | `dandavison.delta` | [GitHub](https://github.com/dandavison/delta) |
| **eza** | `eza` | Modern replacement for `ls` with colors, icons, and enhanced file information. | WinGet, if missing | `eza-community.eza` | [GitHub](https://github.com/eza-community/eza) |
| **zoxide** | `zoxide` | Smart directory-navigation utility that learns frequently used locations. | WinGet, if missing | `ajeetdsouza.zoxide` | [GitHub](https://github.com/ajeetdsouza/zoxide) |
| **Starship** | `starship` | Fast, cross-shell prompt with customizable context and minimal configuration. | WinGet, if missing | `Starship.Starship` | [Starship](https://starship.rs/) |

## PowerShell Modules

In addition to the command-line tools, `setup.ps1` installs the **Terminal-Icons** PowerShell module.

| Module | Purpose | Installation Method |
|---|---|---|
| **Terminal-Icons** | Adds file and directory icons to PowerShell directory listings in supported terminals. | PowerShell `Install-Module` |

Terminal-Icons is installed separately from the WinGet-based tools. It is not defined in the `$Tools` collection and is therefore excluded from the 14-tool inventory.

Project: [Terminal-Icons on GitHub](https://github.com/devblackops/Terminal-Icons)

## Built-in Windows Utilities

Windows provides certain command-line utilities that can satisfy the setup script's command-availability checks without requiring separate package installations.

| Utility | Command | Description | Implementation |
|---|---|---|---|
| **Tar** | `tar` | Archive creation and extraction utility. | Windows `bsdtar` (libarchive) |
| **cURL** | `curl` | HTTP and network data transfer utility. | Windows-provided executable, when available |

### Command Resolution

Windows may provide `tar.exe` and `curl.exe` through `C:\Windows\System32\`.

Because the setup script checks command availability before installing packages, these built-in executables can satisfy the corresponding command checks and cause WinGet installation to be skipped.

This detection checks command availability, not the executable's identity, origin, or version.

### Tar Implementation Verification

The following implementations were verified on the development machine:

| Source | Executable Path | Implementation |
|---|---|---|
| Windows | `C:\Windows\System32\tar.exe` | `bsdtar 3.5.2` |
| GnuWin32 | `C:\Program Files (x86)\GnuWin32\bin\tar.exe` | GNU Tar 1.13 |

The GnuWin32 package is excluded from the core installation because Windows already provides a working archive utility. The built-in implementation remains accessible through the `tar` command.

**Inventory clarification:** Tar is not included in the 14-tool `$Tools` collection. cURL, however, is included because it has an explicit WinGet package definition, even when an existing Windows executable prevents its installation.

## Optional Nerd Fonts

The PowerShell profile supports the following Nerd Font families for terminal rendering, prompt symbols, icons, and enhanced command-line presentation.

These fonts are optional and are **not installed, downloaded, or configured by `setup.ps1`**. They are independent of the core installation process.

| Font Family | Description | Installation |
|---|---|---|
| **Hack Nerd Font** | Monospaced font with programming-oriented glyphs and Nerd Font icons. | Separate installation |
| **FiraCode Nerd Font** | Monospaced programming font with programming ligatures and additional icons. | Separate installation |
| **JetBrainsMono Nerd Font** | Developer-focused monospaced font with programming ligatures and Nerd Font glyphs. | Separate installation |
| **CodeNewRoman Nerd Font** | Monospaced programming font with Nerd Font glyph support. | Separate installation |
| **Meslo Nerd Font** | Monospaced font commonly used with terminal prompts and Powerline-compatible symbols. | Separate installation |

**Official resources:** [Nerd Fonts](https://www.nerdfonts.com/) · [Nerd Fonts GitHub](https://github.com/ryanoasis/nerd-fonts)

### Installation Guidance

1. Choose a supported font family.
2. Download the desired font from the official Nerd Fonts project.
3. Install the font separately in Windows.
4. Open Windows Terminal settings.
5. Select the installed font under the terminal profile's font settings.

For consistent prompt and icon rendering, use a Nerd Font variant rather than the original font family.

**Installation boundary:** Nerd Fonts are supported profile dependencies, not setup-script dependencies. Installing the PowerShell profile does not install or modify system fonts.

## Installation Behavior

The setup script follows a command-detection approach:

1. Reads each tool definition from the `$Tools` collection.
2. Checks whether the configured executable command is available.
3. Skips installation when the command already exists.
4. Uses the configured WinGet package ID when the command is missing.
5. Reports installation failures through the setup process.

**Important:** Command detection does not verify that an executable belongs to its configured WinGet package. An existing executable from Windows, another package manager, or a manual installation can cause the WinGet installation to be skipped.

The `Cmd` property identifies the executable checked by the installer, while the package ID identifies the corresponding WinGet package.

## Core Tools Summary

The following table summarizes the 14 configured command-line tools by category.

| Category | Tools | Count |
|---|---|---:|
| Version control | Git, lazygit | 2 |
| Download and transfer | Wget2, cURL | 2 |
| Paging | less | 1 |
| Search and navigation | fzf, fd, ripgrep, zoxide | 4 |
| File viewing and listing | bat, eza | 2 |
| Git enhancement | delta | 1 |
| Shell prompt | Starship | 1 |
| Privilege elevation | gsudo | 1 |
| **Total** | | **14** |

**Inventory clarification:** The total represents configured WinGet tool definitions, not the number of packages guaranteed to be installed. Actual installation attempts depend on command availability on the target machine.

## Installation Scope

The following table distinguishes the components managed by `setup.ps1` from external dependencies and existing system utilities.

| Component | Management Method | Included in Core Tool Count |
|---|---|---|
| 14 command-line tools | WinGet, if the configured command is missing | Yes |
| Terminal-Icons | PowerShell `Install-Module` | No |
| Windows Tar | Windows-provided executable | No |
| Windows cURL | Existing executable may satisfy the WinGet command check | Yes |
| Nerd Fonts | Manual installation | No |

This separation keeps the core tool inventory distinct from PowerShell modules, built-in Windows utilities, and optional terminal dependencies.
