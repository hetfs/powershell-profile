# LazyGit Integration

The HETFS PowerShell profile repository provides a managed LazyGit integration for Windows, Linux, and macOS PowerShell environments.

The integration separates configuration deployment from application execution:

- `lazygit-config.ps1` manages HETFS-owned configuration and PowerShell profile integration.
- `lazygit.ps1` launches an existing LazyGit executable with the HETFS configuration.
- The `lg` PowerShell function provides a convenient entry point.

## Architecture

```text
powershell-profile/
├── .config/
│   └── lazygit/
│       └── hetfs.yml
│
├── scripts/
│   └── lazygit/
│       ├── lazygit-config.ps1
│       └── lazygit.ps1
│
└── docs/
    └── tools/
        └── lazygit.md
```

### Configuration flow

```text
Repository
  |
  | .config/lazygit/hetfs.yml
  |
  v
lazygit-config.ps1
  |
  | Deploy and validate
  v
~/.config/lazygit/hetfs.yml

lazygit-config.ps1
  |
  | Manage marked profile block
  v
$PROFILE.CurrentUserAllHosts
  |
  | Defines lg
  v
lg
  |
  | Resolves HETFS_POWERSHELL_PROFILE_ROOT
  v
scripts/lazygit/lazygit.ps1
  |
  | Compose configuration and forward arguments
  v
LazyGit
```

## Configuration ownership

HETFS uses explicit ownership boundaries to prevent accidental modification of user configuration.

| Resource | Owner | Responsibility |
|---|---|---|
| `.config/lazygit/hetfs.yml` | HETFS | Managed LazyGit configuration |
| `~/.config/lazygit/hetfs.yml` | HETFS | Deployed configuration |
| `~/.config/lazygit/config.yml` | User | Personal LazyGit configuration |
| Repository-specific configuration | Repository | Project-level settings |
| Marked `lg` profile block | HETFS | PowerShell launcher function |
| Profile content outside the marked block | User | Personal PowerShell configuration |

HETFS must not overwrite user-owned configuration.

### Profile ownership markers

The installer manages only the following section of the PowerShell profile:

```powershell
# ===== BEGIN LAZYGIT CONFIGURATION =====

# HETFS-managed LazyGit integration.

# ===== END LAZYGIT CONFIGURATION =====
```

The installer validates marker structure before modifying the profile.

It rejects incomplete or duplicate markers and preserves content outside the managed section.

## LazyGit configuration

The source configuration is:

```text
.config/lazygit/hetfs.yml
```

The deployed configuration is:

```text
~/.config/lazygit/hetfs.yml
```

The HETFS configuration provides the shared environment, including:

- Catppuccin Mocha theme.
- Neovim editor integration.
- Delta diff rendering.
- HETFS-defined LazyGit behavior.

The user retains ownership of `config.yml` and repository-specific configuration.

## Configuration management

Run the configuration manager from the repository root.

### Install

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Install
```

Installs or updates:

1. The HETFS LazyGit configuration.
2. The managed `lg` PowerShell profile block.

Installation is idempotent. Unchanged resources are not rewritten.

### Test

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Test
```

Validates:

- HETFS source configuration.
- Deployed configuration.
- Configuration ownership.
- Configuration consistency.
- PowerShell profile markers.
- Managed profile content.

### Remove

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Remove
```

Removes HETFS-managed configuration and the managed profile block.

User-owned configuration and profile content outside the managed block remain untouched.

### Preview changes

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Install -WhatIf
```

The `-WhatIf` option previews supported changes without performing filesystem modifications.

The configuration manager supports PowerShell's `ShouldProcess` behavior.

## PowerShell launcher

The launcher is located at:

```text
scripts/lazygit/lazygit.ps1
```

It starts an existing LazyGit executable using the HETFS configuration.

The launcher is responsible for:

- Resolving and validating the HETFS configuration.
- Checking configuration readability and ownership.
- Preparing the LazyGit configuration environment.
- Preserving existing user configuration settings.
- Forwarding command-line arguments.
- Preserving the LazyGit process exit code.
- Restoring temporary environment changes after execution.

The launcher does not install LazyGit or modify persistent configuration files.

### Configuration compatibility

The integration uses the supported legacy configuration-file argument:

```text
--use-config-file
```

The installed LazyGit version does not support:

```text
--base-config-file
```

The launcher uses the supported configuration mechanism rather than relying on the unsupported option.

`LG_BASE_CONFIG_FILE` is used to compose the HETFS base configuration while preserving existing base configuration entries. The user's `LG_CONFIG_FILE` setting is left unchanged.

## PowerShell command

The configuration manager installs an `lg` function into:

```powershell
$PROFILE.CurrentUserAllHosts
```

The function resolves the launcher through:

```powershell
$env:HETFS_POWERSHELL_PROFILE_ROOT
```

This avoids hardcoding the repository's local installation path inside the managed profile.

The function forwards arguments to the launcher.

### Usage

Launch LazyGit:

```powershell
lg
```

Display the LazyGit version:

```powershell
lg --version
```

Pass additional arguments:

```powershell
lg --help
```

### Profile reload

After installation, reload the current profile:

```powershell
. $PROFILE.CurrentUserAllHosts
```

Verify the function:

```powershell
Get-Command lg
```

## Safety and reliability

The integration follows these operational rules:

1. HETFS only modifies resources it owns.
2. User-owned configuration remains untouched.
3. Profile modifications are restricted to the marked HETFS block.
4. Invalid or duplicate ownership markers cause safe failure.
5. Unsafe paths and reparse-point conditions are rejected.
6. Writes use staging and atomic replacement where supported.
7. Failed writes use rollback where supported.
8. Unchanged resources are not rewritten.
9. The launcher does not perform installation or persistent configuration changes.
10. Temporary environment changes are restored after execution.

The configuration manager also supports profiles with different encodings and line endings.

## Validation and test history

The following tests have been performed during development.

### Configuration manager

| Test | Expected behavior | Result |
|---|---|---|
| Initial installation | Deploy HETFS configuration | Passed |
| Configuration validation | Confirm deployed configuration | Passed |
| Repeated installation | Avoid unnecessary writes | Passed |
| `Install -WhatIf` | Preview without modifying files | Passed |
| `Remove -WhatIf` | Preview removal without modifying files | Passed |
| Missing source configuration | Fail safely | Passed |
| Empty source configuration | Reject invalid input | Passed |
| Missing ownership identifier | Refuse unauthorized overwrite | Passed |
| User configuration preservation | Preserve user-owned `config.yml` | Passed |
| Configuration removal | Remove only HETFS-owned resources | Passed |
| Final configuration validation | Confirm expected state | Passed |

The user-owned empty `config.yml` was also checked using SHA-256 to verify that its contents remained unchanged.

### Launcher

| Test | Expected behavior | Result |
|---|---|---|
| Launcher execution | Start LazyGit | Passed |
| Version argument | Forward `--version` | Passed |
| Explicit legacy configuration option | Handle supported configuration path | Passed |
| Missing configuration argument | Reject invalid invocation | Passed |
| Duplicate configuration option | Reject ambiguous invocation | Passed |
| Environment preservation | Restore temporary environment changes | Passed |
| Exit-code handling | Preserve LazyGit exit status | Validated |

### PowerShell profile integration

| Test | Expected behavior | Result |
|---|---|---|
| Profile installation | Install managed `lg` function | Passed |
| Profile validation | Validate managed block | Passed |
| Profile reload | Load function into current session | Passed |
| Command discovery | Resolve `lg` as a function | Passed |
| Version invocation | Execute LazyGit through `lg` | Passed |
| Interactive invocation | Launch LazyGit through `lg` | Passed |

### Verified environment

| Component | Version or value |
|---|---|
| Operating system | Windows |
| PowerShell | 7.6.9 |
| LazyGit | 0.67.0 |
| Architecture | Windows AMD64 |
| Git | 2.56.0.windows.2 |
| Profile | `$PROFILE.CurrentUserAllHosts` |

### Final verification commands

```powershell
./scripts/lazygit/lazygit-config.ps1 -Action Test

Get-Command lg

lg --version

lg
```

The configuration manager, launcher, and PowerShell command integration have passed the reported validation tests.

## Operational principles

The HETFS LazyGit integration follows three principles:

- **Separation of responsibilities:** configuration management and application execution are independent.
- **Explicit ownership:** HETFS-managed resources are separated from user-owned resources.
- **Portable resolution:** the launcher is resolved through the repository-root environment variable rather than a hardcoded machine-specific path.

This design keeps LazyGit configuration reproducible while preserving user customization.
