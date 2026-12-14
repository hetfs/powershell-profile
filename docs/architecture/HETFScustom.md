# PowerShell Profile Customization Guide

## 1. Introduction

`HETFSCustom.ps1` is the user-owned customization file associated with the HETFS PowerShell profile.

It provides a place to maintain personal PowerShell settings separately from the repository-managed profile.

The current profile supports specific variable and function override hooks. It also allows users to maintain their own PowerShell functions, aliases, environment settings, and other personal configuration.

This guide documents the customization points supported by the current implementation. It does not describe hypothetical features or assume that optional integrations are installed.

## 2. File Location and Loading

### File Location

The profile looks for `HETFSCustom.ps1` in the same directory as the current-host profile.

The location is resolved relative to the active `$PROFILE.CurrentUserCurrentHost` path.

The file is user-owned. The repository-managed profile must not overwrite or modify it.

### Loading Behavior

The current profile follows this sequence:

1. Establish the profile root directory.
2. Initialize the supported override variables.
3. Resolve the `HETFSCustom.ps1` path.
4. Check whether the customization file exists.
5. Dot-source the customization file when present.
6. Continue with the main profile initialization and configuration.

The customization file is therefore loaded early, before the main profile defines its core functions.

If the file does not exist, the profile continues without loading personal customizations.

### Relationship with the All-Hosts Profile

PowerShell provides a separate all-hosts profile through `$PROFILE.CurrentUserAllHosts`.

The HETFS profile provides the `Edit-Profile` function and its `ep` alias for opening the current user's all-hosts profile.

These are separate customization locations:

| Location | Responsibility |
|---|---|
| `HETFSCustom.ps1` | Personal customization associated with the HETFS current-host profile. |
| Current user's all-hosts profile | Personal configuration shared across PowerShell hosts. |
| `Microsoft.PowerShell_profile.ps1` | Repository-managed profile configuration. |

Use the appropriate location based on the intended scope of the customization.

### Persistence and Ownership

`HETFSCustom.ps1` is separate from the repository-managed profile file.

Updating the repository-managed profile does not make the customization file repository-owned.

Users remain responsible for maintaining and backing up their personal configuration.

## 3. Supported Variable Overrides

The current profile declares the following variable override points.

| Variable | Purpose | Current behavior |
|---|---|---|
| `$debug_Override` | Controls profile debug output. | Converted to a Boolean value during profile configuration. |
| `$repo_root_Override` | Changes the base URL used by profile update operations. | Validated as an HTTPS URL. |
| `$timeFilePath_Override` | Supplies the update tracking file path. | Used as the configured tracking path. |
| `$updateInterval_Override` | Supplies the update interval in days. | Converted to an integer; negative values are rejected. |
| `$show_help_Override` | Controls help output during startup. | Converted to a Boolean value. |
| `$EDITOR_Override` | Provides the preferred editor candidate. | Checked during editor resolution. |

These names are the customization interface declared by the current profile.

Do not assume that every declared setting is consumed by an active update workflow. Review the corresponding implementation before depending on a particular setting's operational effect.

### Editor Resolution

The profile resolves an editor using this precedence:

1. `$EDITOR_Override`.
2. `$env:VISUAL`.
3. `$env:EDITOR`.
4. The profile's built-in editor candidates.

The first available candidate is selected.

The resolved editor is assigned to the PowerShell `$EDITOR` variable.

If no supported editor is available, editor-dependent profile operations report that an editor must be configured.

## 4. Supported Function Override Hooks

The current profile checks for these custom function names before using the corresponding built-in behavior.

| Override function | Associated profile function | Purpose |
|---|---|---|
| `Debug-Message_Override` | `Debug-Message` | Supplies custom debug output. |
| `Update-Profile_Override` | `Update-Profile` | Replaces the profile update operation. |
| `Update-PowerShell_Override` | `Update-PowerShell` | Replaces the PowerShell update operation. |
| `Clear-Cache_Override` | `Clear-Cache` | Supplies custom cache-clearing behavior. |
| `Set-PredictionSource_Override` | `Set-PredictionSource` | Replaces the prediction source configuration. |

These are the function override hooks implemented in the current profile.

The built-in functions check whether the corresponding override command exists. When an override is available, the profile delegates to it.

### Override Responsibilities

A custom implementation should preserve the intent and expected behavior of the function it replaces.

Pay particular attention to:

- Parameter compatibility.
- Error handling.
- Return values.
- `-WhatIf` and confirmation behavior where applicable.
- Resource ownership.
- Platform compatibility.
- Accurate success and failure reporting.

The `Update-Profile` override receives the built-in function's bound parameters. Other hooks are invoked without forwarding the built-in function's parameters.

Do not assume that an override receives the same parameters as its associated built-in function.

### Unsupported Override Names

The following names are not part of the current profile's declared override interface:

- `Get-Theme_Override`
- `WinUtilDev_Override`

Do not depend on undocumented override names. A function with a matching name has no effect unless the repository-managed profile explicitly checks for it.

## 5. Personal Functions and Aliases

Users may maintain their own PowerShell functions and aliases in `HETFSCustom.ps1`.

These additions are user-owned and are not managed by the repository.

Follow normal PowerShell development practices:

- Use approved verb-noun function naming.
- Use `[CmdletBinding()]` where appropriate.
- Declare parameters explicitly.
- Validate input when necessary.
- Avoid unnecessary global state.
- Handle errors deliberately.
- Avoid replacing existing commands unintentionally.
- Keep unrelated functionality in separate functions.

Before defining a function or alias, check whether the name conflicts with an existing command.

The repository does not provide a general-purpose function or alias override framework. Only the function hooks documented in Section 4 are explicitly supported.

## 6. Environment Variables

Personal environment variables may be configured through the customization file.

Distinguish between two types of changes:

| Type | Scope | Persistence |
|---|---|---|
| Process environment variable | Current PowerShell process and its child processes. | Ends with the process unless inherited or set again. |
| Persistent environment variable | Operating-system user or machine environment. | Persists according to the selected environment target. |

Use the appropriate scope for each setting.

Persistent environment changes can affect applications outside PowerShell. Review the target and impact before changing them.

Avoid repeatedly appending duplicate entries to `PATH` during profile startup.

## 7. Prompt and Theme Ownership

The current HETFS profile does not own the user's prompt implementation.

The profile explicitly assigns prompt ownership to the user's prompt manager. Starship is responsible for its own prompt integration when used.

Personal prompt configuration should remain separate from the repository-managed profile.

The current implementation does not provide a `Get-Theme_Override` hook.

Do not assume that a prompt manager, theme, or external prompt executable is installed simply because the profile supports personal prompt configuration.

## 8. Module Management

Users may manage additional PowerShell modules through their customization file.

Before importing a module:

- Confirm that the module is available.
- Check whether it is already loaded.
- Consider whether it is required in non-interactive sessions.
- Handle optional module failures without hiding unrelated errors.
- Document external dependencies when sharing configuration.

The repository-managed profile currently handles its own optional module initialization. Personal module configuration should not duplicate that responsibility unnecessarily.

## 9. Platform and Session Awareness

The main profile supports Windows, Linux, and macOS.

Personal customizations must account for the platforms on which they are expected to run.

Use PowerShell's platform-aware variables when platform-specific behavior is necessary.

Also distinguish between interactive and non-interactive sessions.

A customization that depends on terminal interaction, prompt rendering, or keyboard input should not run unconditionally in automation or other non-interactive sessions.

Do not assume that Windows-specific commands, environment variables, paths, or modules exist on Linux or macOS.

## 10. Startup and Performance

`HETFSCustom.ps1` is dot-sourced during profile initialization. Its contents therefore execute when the profile loads.

Keep startup configuration lightweight.

Avoid:

- Installing packages during startup.
- Downloading files automatically.
- Cloning or updating repositories.
- Performing unnecessary network requests.
- Running destructive maintenance operations.
- Repeatedly modifying persistent environment settings.
- Loading unnecessary modules in non-interactive sessions.
- Performing expensive operations that delay shell initialization.

Installation, maintenance, and configuration changes should remain explicit operations.

## 11. Security and Configuration Ownership

`HETFSCustom.ps1` is user-owned configuration.

Follow these ownership rules:

- Keep personal configuration outside repository-managed profile files.
- Do not commit personal credentials or secrets.
- Do not store access tokens, passwords, or private keys in plaintext.
- Use appropriate secure credential-management facilities.
- Review external scripts before executing them.
- Avoid granting unnecessary administrative privileges.
- Preserve personal configuration during profile installation and updates.

The authoritative rules for managed files, profile sections, replacement, and removal are documented in the [Configuration Ownership, Safety, and Idempotency Policy](configuration-ownership.md).

## 12. Troubleshooting

### Customization File Is Not Loaded

Check the following:

- The file is named exactly `HETFSCustom.ps1`.
- It is in the same directory as the current-host profile.
- The file exists and is readable.
- The active profile is the expected HETFS profile.
- The customization file does not contain syntax errors.

The profile's `Get-ProfileStatus` command reports the resolved customization path and whether the file exists.

### An Override Is Not Applied

Check the following:

- The override uses the exact supported name.
- The override is defined in the customization file.
- The file is loaded before the associated profile function is invoked.
- The override does not contain syntax or runtime errors.
- The relevant built-in function actually checks for that override.

Only the five function hooks documented in Section 4 are currently supported.

### Editor Is Not Resolved

Check the following:

- The preferred editor is installed.
- Its command is available in the current session.
- The configured editor name matches an available command.
- The editor override is set before editor resolution occurs.

### Startup Errors

Inspect the PowerShell error output and identify whether the failure originates from the main profile or the customization file.

Validate the customization file's syntax before investigating unrelated profile components.

Avoid suppressing errors that indicate a real configuration failure.

## 13. Related Documentation

| Document | Purpose |
|---|---|
| [Configuration Ownership, Safety, and Idempotency Policy](configuration-ownership.md) | Defines ownership and safe configuration management. |
| [PowerShell Tools Inventory](../guides/tools/00-pwsh-profile-tools.md) | Documents the supported developer tool inventory. |
| [Contribution Guidelines](../../Contributing.md) | Defines development and contribution standards. |

## 14. Maintenance

This guide must remain consistent with the actual implementation of `Microsoft.PowerShell_profile.ps1`.

When the profile changes:

- Update the documented variable override names.
- Update the function override list.
- Verify the customization loading location and order.
- Review editor resolution behavior.
- Remove references to unsupported functionality.
- Keep ownership and platform guidance accurate.

Do not document proposed functionality as implemented functionality.

---

**HETFS PowerShell Profile**

Personal configuration belongs in user-owned customization files. Repository-managed behavior belongs in the repository-managed profile.
