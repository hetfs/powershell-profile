# Repository Structure

This document defines the directory layout and organizational conventions of the HETFS PowerShell Profile repository.

It serves as the reference for locating scripts, configuration files, documentation, and supporting resources.

## 1. Repository Overview

```text
powershell-profile/
├── .editorconfig
├── .gitattributes
├── .gitignore
├── .mailmap
├── .markdownlint.yaml
├── cliff.toml
├── Contributing.md
├── LICENSE
├── Microsoft.PowerShell_profile.ps1
├── README.md
├── STRUCTURE.md
├── setprofile.ps1
├── setup.ps1
│
├── docs/
│   ├── architecture/
│   │   ├── configuration-ownership.md
│   │   ├── HETFScustom.md
│   │   └── setup-profil-tools.md
│   │
│   └── guides/
│       └── tools/
│           ├── 00-pwsh-profile-tools.md
│           ├── bat-config.md
│           └── fzf-config.md
│
└── scripts/
    └── windows/
        ├── bat-config.ps1
        ├── eza-config.ps1
        ├── fzf-config.ps1
        ├── ghostscript-config.ps1
        ├── git-config.ps1
        ├── nerdfonts-install.ps1
        ├── starship-config.ps1
        ├── winutil.ps1
        └── zoxide-config.ps1
```

## 2. Root-Level Files

The repository root contains the primary profile, setup entry points, project documentation, and repository-wide configuration.

| File | Responsibility |
|---|---|
| `.editorconfig` | Defines consistent editor behavior and formatting conventions. |
| `.gitattributes` | Defines Git attributes, including file handling and normalization rules. |
| `.gitignore` | Specifies files and directories Git should ignore. |
| `.mailmap` | Normalizes contributor identities in Git history. |
| `.markdownlint.yaml` | Configures Markdown linting rules. |
| `cliff.toml` | Configures Git-cliff changelog generation. |
| `Contributing.md` | Documents contribution requirements and workflows. |
| `LICENSE` | Defines the repository's licensing terms. |
| `Microsoft.PowerShell_profile.ps1` | Main repository-managed PowerShell profile. |
| `README.md` | Introduces the project, its purpose, setup, and usage. |
| `STRUCTURE.md` | Documents the repository layout and directory responsibilities. |
| `setprofile.ps1` | Handles installation and management of the repository-managed profile. |
| `setup.ps1` | Installs the profile and its supporting dependencies on Windows. |

## 3. Documentation Directory

The `docs/` directory contains project documentation organized by purpose.

### 3.1 Architecture

Location: `docs/architecture/`

This directory documents architectural decisions, ownership rules, and implementation behavior.

| File | Responsibility |
|---|---|
| `configuration-ownership.md` | Defines configuration ownership, safety, idempotency, and resource management requirements. |
| `HETFScustom.md` | Documents supported user customization mechanisms and override hooks. |
| `setup-profil-tools.md` | Documents the setup workflow, installed tools, modules, and system configuration. |

Architecture documentation should describe established behavior and approved design decisions. Proposed or unimplemented capabilities must be identified as such.

### 3.2 Guides

Location: `docs/guides/`

This directory contains practical documentation for using and configuring repository features.

#### Tools

Location: `docs/guides/tools/`

| File | Responsibility |
|---|---|
| `00-pwsh-profile-tools.md` | Provides an overview of the tools integrated with the PowerShell profile. |
| `bat-config.md` | Documents the bat configuration integration. |
| `fzf-config.md` | Documents the fzf configuration integration. |

New tool guides should be placed in this directory and named consistently with the tool or integration they describe.

## 4. Scripts Directory

The `scripts/` directory contains standalone scripts for installing, configuring, and integrating external tools.

### 4.1 Windows Integrations

Location: `scripts/windows/`

This directory contains Windows-specific integration and installation scripts.

| Script | Responsibility |
|---|---|
| `bat-config.ps1` | Configures bat integration. |
| `eza-config.ps1` | Configures eza integration. |
| `fzf-config.ps1` | Configures fzf integration. |
| `ghostscript-config.ps1` | Configures Ghostscript integration. |
| `git-config.ps1` | Configures Git integration. |
| `nerdfonts-install.ps1` | Installs Nerd Fonts. |
| `starship-config.ps1` | Configures Starship integration. |
| `winutil.ps1` | Integrates WinUtil commands into the PowerShell profile. |
| `zoxide-config.ps1` | Configures zoxide integration. |

These scripts are Windows-specific. Their platform requirements should be declared and validated by each script.

The main PowerShell profile and repository-level documentation are not restricted to Windows merely because this directory exists.

## 5. Directory Ownership and Responsibilities

The repository uses the following organizational boundaries:

| Location | Responsibility |
|---|---|
| Repository root | Main profile, setup entry points, project metadata, and repository-wide configuration. |
| `docs/architecture/` | Architecture, ownership policies, and implementation contracts. |
| `docs/guides/` | User-facing instructions and operational guides. |
| `docs/guides/tools/` | Tool-specific usage and configuration documentation. |
| `scripts/windows/` | Windows-specific tool installation and configuration integrations. |

Files should be placed according to their primary responsibility. Avoid duplicating scripts, documentation, or configuration across directories.

## 6. File Naming Conventions

Use the following conventions when adding repository files:

- Use descriptive names that identify the file's responsibility.
- Use lowercase kebab-case for new documentation filenames.
- Preserve existing filenames unless a deliberate migration is approved.
- Use `.ps1` for PowerShell scripts.
- Use `.md` for Markdown documentation.
- Keep repository-wide configuration files at the root.
- Place platform-specific scripts under their corresponding platform directory.

Existing filenames such as `Contributing.md` and `HETFScustom.md` remain unchanged until an explicit rename is approved.

## 7. Documentation and Implementation Alignment

Repository documentation must reflect the actual implementation.

When adding or changing a resource:

1. Place it in the directory matching its responsibility.
2. Update this structure document if the repository layout changes.
3. Update the relevant architecture or guide documentation.
4. Correct internal links affected by file moves or renames.
5. Verify referenced files exist.
6. Run the applicable documentation and validation checks.

Do not document planned directories, scripts, registries, or capabilities as implemented until they exist.

## 8. Maintenance

Update `STRUCTURE.md` whenever:

- A directory is added, removed, or renamed.
- A root-level file is added, removed, or renamed.
- A script is introduced or relocated.
- Documentation is reorganized.
- File ownership or directory responsibilities change.

This document is the canonical repository layout reference. Other documentation should link to it rather than maintain separate, potentially inconsistent copies of the complete repository tree.
