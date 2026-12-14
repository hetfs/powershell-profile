# Configuration Ownership, Safety, and Idempotency Policy

## 1. Purpose

This document defines the configuration ownership, modification, safety, and idempotent execution policies for `powershell-profile`.

Its objective is to establish consistent, predictable, safe, and repeatable configuration management across all supported tools and integrations.

The policy applies to fzf, bat, eza, Starship, Yazi, zoxide, and all other tools managed by the repository.

It establishes explicit boundaries between installer-owned configuration files, installer-managed profile sections, and user-owned content.

All installation, configuration, update, verification, repair, and removal scripts must comply with this policy.

## 2. Core Principles

The configuration management system follows these principles:

1. **Explicit ownership:** Every managed file, directory, and profile section must have a clearly defined owner.
2. **Centralized ownership declarations:** Managed resources must be declared in an authoritative resource registry.
3. **Direct replacement:** Installer-owned configuration files are replaced directly when necessary, without creating automatic backups.
4. **Controlled modification:** User profile files are modified only within explicitly marked installer-managed sections.
5. **Content preservation:** All content outside managed sections must remain unchanged.
6. **Marker validation:** Managed sections must pass structural validation before modification or removal.
7. **Atomic writes:** File updates must use temporary files and atomic replacement where supported.
8. **Idempotent execution:** Repeated execution must converge on the same desired configuration state without accumulating duplicates, unnecessary files, or unintended modifications.
9. **Change-aware updates:** Existing files must only be rewritten when their content differs from the desired configuration.
10. **Predictable execution:** Installation, update, repair, and removal operations must produce consistent results regardless of how many times they run.
11. **Restricted cleanup:** Scripts must never delete files or directories outside their explicitly managed boundaries.
12. **Ownership preservation:** User-owned files and content must remain untouched unless the user explicitly authorizes a change.
13. **Concurrency protection:** Conflicting operations must not modify the same managed resources simultaneously.
14. **State verification:** Scripts must verify that the resulting configuration matches the intended state.
15. **Failure safety:** Interrupted or unsuccessful operations must leave resources in a recoverable state wherever practical.

## 3. Configuration Ownership Model

Every configuration resource must belong to one of three ownership categories.

### 3.1 Installer-Owned Configuration

Installer-owned files are created and maintained entirely by `powershell-profile`.

Examples include:

- fzf options and theme configuration.
- bat configuration.
- eza configuration.
- Starship configuration explicitly managed by the repository.
- Yazi configuration explicitly managed by the repository.
- zoxide configuration explicitly managed by the repository.
- Other explicitly managed tool configuration files.

**Policy:**

- Create the file when it does not exist.
- Replace existing content directly when the installer manages the entire file.
- Do not create automatic backup files.
- Do not preserve obsolete content inside fully installer-owned files.
- Validate generated content before writing where practical.
- Use atomic replacement where supported.
- Compare existing content with the desired content before writing.
- Skip the write operation when the content is already current.
- Verify the resulting file when appropriate.
- Maintain consistent ownership declarations across installation, update, verification, and removal scripts.

An installer may overwrite an existing file only when that file is explicitly designated as installer-owned.

An existing file must not automatically be considered installer-owned merely because it occupies a conventional tool configuration path.

### 3.2 Installer-Managed Profile Sections

Installer-managed profile sections are clearly identified sections inside user profile files.

Examples include:

- fzf environment configuration.
- bat integration.
- eza aliases and functions.
- Starship initialization.
- Yazi integration.
- zoxide initialization.
- Other managed PowerShell tool integrations.

Each managed section must have unique beginning and ending markers.

Example:

```powershell
# ===== BEGIN FZF CONFIGURATION =====

if (Get-Command fzf -CommandType Application -ErrorAction SilentlyContinue) {
    $fzfOptionsPath = Join-Path $HOME '.config/fzf/fzf-options.conf'

    if (Test-Path -LiteralPath $fzfOptionsPath -PathType Leaf) {
        $env:FZF_DEFAULT_OPTS = (
            [System.IO.File]::ReadAllText($fzfOptionsPath).Trim()
        )
    }
}

# ===== END FZF CONFIGURATION =====
```

**Policy:**

- Add the managed section when it does not exist.
- Replace the existing managed section when updating configuration.
- Preserve all content outside the managed section.
- Never rewrite unrelated profile content.
- Never remove user-defined functions, aliases, variables, or commands.
- Validate markers before modifying the profile.
- Do not create automatic backups.
- Compare the existing managed section with the desired section before writing.
- Avoid rewriting the profile when its resulting content is already current.
- Preserve the existing profile's encoding and line-ending convention where practical.

Ownership is restricted to the content inside the registered marker boundaries.

### 3.3 User-Owned Configuration

User-owned configuration includes personal files and content that the installer does not explicitly manage.

Examples include:

- `HETFSCustom.ps1`.
- User-defined PowerShell functions and aliases.
- Personal tool configurations.
- Custom Yazi plugins and keybindings.
- Personal Starship configuration.
- Other manually maintained configuration files.

**Policy:**

- Never overwrite user-owned files.
- Never remove user-owned content.
- Never modify user-owned configuration without explicit authorization.
- Provide integration points rather than taking ownership of personal configuration.
- Do not assume that a file is installer-owned simply because it exists in a conventional configuration directory.
- Preserve user-owned configuration across repeated installation and update operations.

### 3.4 Ownership Enforcement

Ownership declarations must be authoritative across all lifecycle operations.

Installation, update, verification, repair, and removal scripts must use the same ownership definitions.

A script must not independently infer ownership from file names, directory locations, extensions, or the presence of existing configuration content.

Ownership changes require an explicit implementation decision and corresponding updates to the resource registry.

## 4. Managed Resource Registry

The repository must maintain a centralized declaration of installer-managed resources.

The registry identifies the resources that installation, update, verification, repair, and removal operations are authorized to manage.

Each resource declaration should specify:

- Unique resource identifier.
- Ownership category.
- Configuration or profile path.
- Platform applicability.
- Management strategy.
- Expected configuration format or encoding, where applicable.
- Managed marker identifiers, where applicable.
- Creation and replacement behavior.
- Verification requirements.
- Removal behavior.
- Parent-directory cleanup policy.

Example:

```powershell
$ManagedResources = @(
    @{
        Id        = 'fzf.options'
        Owner     = 'Installer'
        Path      = Join-Path $HOME '.config/fzf/fzf-options.conf'
        Strategy  = 'Replace'
        Encoding  = 'UTF8'
    }
    @{
        Id        = 'powershell.fzf'
        Owner     = 'InstallerManaged'
        Profile   = $PROFILE
        Strategy  = 'ManagedBlock'
        MarkerId  = 'FZF'
    }
)
```

This example illustrates the registry structure. Actual resource declarations must account for platform-specific paths and configuration ownership.

**Registry requirements:**

- Resource identifiers must be unique.
- Resource paths must resolve within their declared management boundaries.
- User-owned resources must not be registered as installer-owned.
- Profile sections must reference unique marker identifiers.
- Removal operations must use registered ownership declarations.
- Shared parent directories must not be considered installer-owned merely because they contain managed files.
- Resource declarations must remain consistent across all lifecycle operations.

The registry is the authoritative source for determining which resources the repository may create, modify, verify, or remove.

## 5. Managed Marker Validation

All installer-managed profile sections must have valid, unique marker pairs.

### 5.1 Marker Structure

Every managed section must follow this structure:

```text
# ===== BEGIN TOOL CONFIGURATION =====

Managed configuration content.

# ===== END TOOL CONFIGURATION =====
```

Each tool must have unique markers.

Examples:

```text
# ===== BEGIN FZF CONFIGURATION =====
# ===== END FZF CONFIGURATION =====

# ===== BEGIN EZA CONFIGURATION =====
# ===== END EZA CONFIGURATION =====

# ===== BEGIN YAZI CONFIGURATION =====
# ===== END YAZI CONFIGURATION =====
```

### 5.2 Validation Requirements

Before modifying or removing managed profile sections, scripts must verify:

1. Both markers are present or both are absent.
2. Each marker occurs exactly once.
3. The beginning marker appears before the ending marker.
4. Both markers occupy their own lines.
5. The managed section is structurally complete.
6. The managed section does not overlap another managed section.
7. The marker pair belongs to the expected tool integration.
8. No conflicting or duplicated managed sections exist.
9. Marker identifiers match the authoritative resource registry.

Validation must consider every registered managed section in the affected profile.

### 5.3 Invalid Marker Handling

The installer must stop the affected profile modification if it encounters:

- A missing beginning marker when an ending marker exists.
- A missing ending marker when a beginning marker exists.
- Duplicate beginning markers.
- Duplicate ending markers.
- Reversed marker order.
- Malformed or overlapping managed sections.
- Conflicting ownership markers.
- Marker identifiers that do not match their registered integration.

The installer must not attempt automatic repair by deleting or reconstructing ambiguous profile content.

It must report the problem and allow the user to repair the profile before retrying.

Marker validation must complete before any modification to the affected profile file.

### 5.4 Validation Failure

When marker validation fails:

- Do not modify the affected profile.
- Do not remove any managed section from that profile.
- Do not attempt to reconstruct missing sections.
- Do not modify unrelated profile content.
- Report the affected file and marker identifier.
- Provide sufficient information for manual diagnosis and repair.

A validation failure affecting one profile must not silently permit partial modifications to other managed sections in that same profile.

## 6. File Modification and Write Strategy

### 6.1 Direct Replacement

Installer-owned configuration files use direct replacement.

The installer must:

1. Generate the complete desired configuration.
2. Validate the generated content where practical.
3. Read the existing configuration when present.
4. Compare the existing content with the desired content.
5. Skip writing when both contents are identical.
6. Replace the existing file when the contents differ.
7. Verify the resulting file when appropriate.

Existing installer-owned files are replaced without creating automatic backup copies.

### 6.2 Atomic Writes

Where supported, configuration updates must use atomic replacement.

Recommended workflow:

1. Resolve and validate the destination path.
2. Create a temporary file in the destination directory.
3. Write the complete new content.
4. Flush and complete the write operation.
5. Validate the temporary file where practical.
6. Replace the destination file atomically where supported.
7. Verify the resulting destination.
8. Remove any remaining temporary file after success or failure.

Temporary files must not be treated as permanent configuration resources.

If replacement fails, the implementation must avoid leaving a partially written destination file.

Atomic replacement does not guarantee protection against every filesystem, operating system, or hardware failure.

Where atomic replacement is unavailable, scripts must use the safest supported alternative and report the applicable limitation.

### 6.3 Encoding and Formatting

Configuration writers must follow these requirements:

- Use UTF-8 without BOM by default for newly generated configuration files.
- Detect and preserve existing profile encoding where practical.
- Preserve CRLF or LF line endings when modifying existing profiles.
- Avoid unnecessary encoding conversions.
- Use consistent indentation and formatting.
- Avoid introducing trailing whitespace or inconsistent newline characters.
- Preserve relevant file permissions where supported and appropriate.
- Avoid unnecessary rewrites when generated content is unchanged.

Encoding and newline handling must be explicit rather than dependent on inconsistent runtime defaults.

### 6.4 Change Detection

Before writing an existing configuration file, scripts must compare its current content with the desired content.

The comparison must account for the intended encoding and formatting.

When both contents are identical:

- Do not rewrite the file.
- Do not change its modification timestamp unnecessarily.
- Do not create temporary files unnecessarily.
- Report that the configuration is already current when useful.

When contents differ, apply the appropriate replacement strategy according to ownership.

### 6.5 Path and Boundary Validation

Before creating, replacing, or removing a resource, scripts must:

- Resolve paths dynamically.
- Validate the intended destination.
- Confirm that the destination belongs to the registered resource.
- Reject unexpected path traversal.
- Handle symbolic links and reparse points safely.
- Avoid following unexpected links outside managed boundaries.
- Avoid deleting shared parent directories containing unmanaged content.

A conventional configuration directory is not automatically an exclusively managed directory.

## 7. Profile Modification Policy

PowerShell profile files may contain both repository-managed and user-maintained content.

Scripts must therefore use controlled block-level modifications.

### 7.1 Profile Resolution

The correct profile path must be resolved dynamically using PowerShell's `$PROFILE` variable.

Scripts must not hardcode user-specific profile paths.

Profile modifications must target the intended PowerShell profile without assuming ownership of the entire profile directory.

### 7.2 Modification Workflow

The modification workflow is:

1. Resolve the correct profile path using `$PROFILE`.
2. Read the existing profile content when present.
3. Discover registered managed sections.
4. Validate all relevant managed markers.
5. Abort the affected profile transaction if validation fails.
6. Generate the desired managed sections.
7. Construct the complete resulting profile in memory.
8. Replace existing managed sections or append missing sections.
9. Preserve all unrelated content.
10. Compare the resulting profile with the existing content.
11. Skip writing when both are identical.
12. Write using the approved file-write strategy.
13. Verify that every expected managed section exists exactly once.

### 7.3 Preservation Requirements

The installer must not:

- Replace the entire profile with generated content.
- Remove unrelated profile sections.
- Delete personal profile files.
- Modify `HETFSCustom.ps1`.
- Assume ownership of the entire PowerShell profile directory.
- Append another managed section when a valid section already exists.
- Rewrite the profile unnecessarily when the desired state is already present.
- Change unrelated profile encoding or line endings unnecessarily.

Content outside managed marker boundaries must remain unchanged.

Where practical, preservation should be verified at the byte level for unaffected content.

### 7.4 Profile Transaction Boundaries

All registered managed sections within one profile must be validated before that profile is modified.

The complete resulting profile must be generated and validated in memory before committing the update.

If the resulting profile cannot be written successfully, the implementation must avoid leaving a partially updated profile.

A profile update is one logical transaction, even when it modifies multiple managed sections.

## 8. Idempotent Installation and Update Behavior

All setup and update scripts must implement idempotent execution.

Idempotency means that running an installation or configuration script repeatedly produces the same intended configuration state without introducing additional changes when the system is already correctly configured.

### 8.1 Desired-State Management

Each installer must define the desired configuration state for the resources it owns.

The installer must:

1. Discover the current system state.
2. Identify installer-owned and user-owned resources.
3. Load the authoritative resource registry.
4. Validate existing managed profile sections.
5. Generate the desired configuration.
6. Compare current and desired states.
7. Apply only the changes required to reach the desired state.
8. Verify the resulting state.

The installer must not assume that every installation starts from a clean system.

It must account for existing installations, existing configuration files, previous setup executions, and partially completed installations.

### 8.2 Repeated Execution

Running an installer multiple times must not:

- Create duplicate profile sections.
- Append duplicate aliases or functions.
- Duplicate environment-variable initialization.
- Reinstall already available dependencies unnecessarily.
- Rewrite unchanged configuration files.
- Rewrite unchanged PowerShell profiles.
- Accumulate temporary files.
- Create automatic backup files.
- Remove user-owned content.
- Introduce conflicting configuration entries.

Repeated execution must converge on the same desired state.

### 8.3 File Creation and Replacement

| Current state | Expected behavior |
|---|---|
| Configuration file does not exist | Create the desired file. |
| Installer-owned configuration exists and is current | Skip writing. |
| Installer-owned configuration exists and differs | Replace with the desired content. |
| Installer-owned configuration contains obsolete settings | Replace the complete file with the desired content. |
| User-owned configuration exists | Preserve it. |
| Configuration directory does not exist | Create the required directory. |
| Configuration directory already exists | Reuse it without unnecessary changes. |
| Destination is an unexpected symbolic link | Reject the operation or handle it through an explicitly approved policy. |

### 8.4 Profile Integration

| Current state | Expected behavior |
|---|---|
| Managed block does not exist | Add the managed block once. |
| Managed block exists and is current | Skip writing. |
| Managed block exists and differs | Replace only the managed block. |
| Managed block is duplicated | Stop and report an error. |
| Beginning marker is missing | Stop and report an error when the ending marker exists. |
| Ending marker is missing | Stop and report an error when the beginning marker exists. |
| User-owned content exists outside markers | Preserve it. |
| Multiple installation executions occur | Maintain exactly one valid managed block. |

### 8.5 Dependency Installation

Dependency installation must also be idempotent.

Scripts must:

- Detect existing executables before installation.
- Verify that detected executables are usable.
- Verify required versions where applicable.
- Avoid reinstalling dependencies that already meet the required version.
- Install only missing or explicitly outdated dependencies.
- Avoid repeatedly installing a package after a successful installation.
- Verify installation results.
- Report failed or unavailable dependencies without falsely reporting success.
- Respect platform-specific package-management support.
- Avoid assuming that package installation succeeded merely because the package manager returned control.

Executable discovery and dependency version validation must be separate checks.

### 8.6 Configuration Drift

Configuration drift occurs when the current configuration differs from the desired configuration.

The installer must handle drift according to ownership.

**Installer-owned files:**

Replace modified content with the desired configuration when an update is executed.

**Installer-managed profile sections:**

Replace only the content inside valid managed markers.

**User-owned files and content:**

Preserve without modification.

The installer must never treat a manually modified user-owned file as installer-owned simply because it occupies a familiar configuration path.

### 8.7 Partial Installation Recovery

An installation may stop because of a missing dependency, permission error, interrupted process, or filesystem failure.

Subsequent executions must:

1. Rediscover the current system state.
2. Identify which installation steps completed successfully.
3. Reuse existing valid resources.
4. Retry incomplete operations where appropriate.
5. Avoid duplicating previously completed configuration.
6. Preserve unrelated files and user content.
7. Verify the final state.

Installation scripts must not rely exclusively on an earlier execution's success or failure status to determine the current system state.

Recovery must be based on actual resource inspection and desired-state comparison.

### 8.8 Concurrency Protection

Installation, update, repair, and removal operations must protect shared managed resources against conflicting concurrent modifications.

Scripts should:

- Acquire an appropriate lock before modifying shared resources.
- Use a consistent locking strategy across lifecycle operations.
- Apply a reasonable lock timeout.
- Report lock acquisition failures clearly.
- Release locks after successful or unsuccessful operations.
- Avoid leaving stale locks that permanently prevent subsequent execution.

Concurrency protection must account for the supported operating systems and filesystem behavior.

### 8.9 Dry-Run Support

Lifecycle scripts that modify or remove resources should support PowerShell's `SupportsShouldProcess` functionality where applicable.

Implementations should provide `-WhatIf` and `-Confirm` behavior for applicable operations.

Dry-run execution must report:

- Configuration files that would be created.
- Installer-owned files that would be replaced.
- Managed profile sections that would be added, updated, or removed.
- Dependencies that would be installed or updated.
- Resources that would be removed.
- Conflicts that would prevent execution.

A dry run must not perform the modifications it reports.

### 8.10 Idempotency Verification

Every installation and update script must be tested for repeated execution.

At minimum, verification must cover:

- First execution on a clean configuration.
- Second execution without changes.
- Subsequent executions without changes.
- Execution after modifying an installer-owned configuration file.
- Execution after modifying content outside a managed profile section.
- Execution with an existing valid managed block.
- Execution with duplicated or malformed markers.
- Execution after an interrupted installation.
- Execution when required dependencies are unavailable.
- Execution during a conflicting concurrent operation.
- Dry-run execution.

Expected results:

- No duplicate managed sections.
- No unnecessary file modifications.
- No automatic backups.
- No unexpected changes to user-owned content.
- Correct replacement of installer-owned configuration.
- Correct recovery from incomplete installation states.
- Safe handling of concurrent operations.
- Consistent final configuration across repeated executions.

## 9. Removal and Cleanup Policy

Uninstallation must follow the same ownership boundaries as installation.

Removal operations must also be idempotent.

### 9.1 Installer-Owned Configuration

The uninstaller may remove files explicitly registered as installer-owned.

Expected behavior:

- Remove existing installer-owned files.
- Skip files that have already been removed.
- Verify ownership and resolved paths before deletion.
- Avoid deleting unrelated files in shared configuration directories.
- Remove directories only when explicitly managed and empty, unless broader cleanup is explicitly authorized.
- Report resources that cannot be safely removed.
- Avoid following unexpected symbolic links or reparse points outside managed boundaries.

### 9.2 Installer-Managed Profile Sections

The uninstaller may remove valid managed sections using their registered marker pairs.

Expected behavior:

- Remove the managed section when it exists and passes validation.
- Skip removal when the section is already absent.
- Preserve all content outside the managed section.
- Remove exactly one valid section.
- Stop if markers are malformed or duplicated.
- Validate all relevant sections before modifying the affected profile.
- Skip writing when the resulting profile is unchanged.

### 9.3 User-Owned Configuration

The uninstaller must preserve all user-owned files and content.

This includes personal profiles, custom functions, aliases, plugins, themes, and configuration files that are not explicitly owned by the repository.

### 9.4 Restricted Cleanup

The uninstaller must never:

- Delete an entire user configuration directory without explicit authorization.
- Remove unrelated files in shared configuration directories.
- Delete the complete PowerShell profile.
- Remove `HETFSCustom.ps1`.
- Delete modified or untracked resources outside its ownership registry.
- Remove user-owned plugins, themes, or customizations.
- Follow unexpected filesystem links to delete resources outside managed boundaries.

If managed markers are invalid, the uninstaller must stop the affected profile cleanup rather than risk removing unrelated content.

### 9.5 Repeated Removal

Running the uninstaller multiple times must produce a consistent result.

After the first successful removal:

- Installer-owned files should already be absent.
- Managed profile sections should already be absent.
- User-owned files should remain untouched.
- Subsequent executions should not produce destructive side effects.
- Missing managed resources should be treated as already removed.
- Empty managed directories may be removed according to the declared cleanup policy.

### 9.6 Removal Verification

After removal, scripts should verify:

- Registered installer-owned files are absent.
- Registered managed profile sections are absent.
- User-owned resources remain intact.
- Unrelated profile content remains unchanged.
- Shared configuration directories remain intact.
- No unexpected temporary files remain.

## 10. Tool Configuration Compliance

The policy applies consistently to all managed tools.

| Tool | Configuration ownership | Profile integration |
|---|---|---|
| fzf | Installer-owned options and theme files | Managed environment block |
| bat | Installer-owned configuration where applicable | Managed integration block |
| eza | Installer-owned configuration where applicable | Managed aliases and functions |
| Starship | Explicitly designated installer-owned configuration | Managed initialization block |
| Yazi | Explicitly designated installer-owned configuration | Managed integration block |
| zoxide | Installer-owned configuration where applicable | Managed initialization block |
| Other tools | Defined individually in the resource registry | Managed block where required |

A tool must not overwrite a user-owned configuration file merely because the tool supports a conventional configuration path.

Where personal customization is required, provide an explicit override or separate customization file.

Every tool integration must define:

- Its ownership category.
- Its configuration paths.
- Its managed profile markers, where applicable.
- Its desired configuration state.
- Its installation and update behavior.
- Its dependency requirements.
- Its verification requirements.
- Its removal behavior.

All tool integrations must implement the same ownership and idempotency principles through shared configuration-management functions.

## 11. Implementation Requirements

Every installation, configuration, update, repair, verification, and removal script must follow these requirements:

### 11.1 Platform and Runtime

- Use PowerShell 7.0+ exclusively.
- Support Windows, Linux, and macOS where the relevant tool supports those platforms.
- Resolve paths dynamically rather than hardcoding user directories.
- Use platform-appropriate filesystem and package-management operations.
- Keep normal PowerShell profile startup lightweight.

### 11.2 Ownership and Resource Management

- Declare the ownership of every file and directory the repository creates, updates, or removes.
- Maintain an authoritative resource registry.
- Use shared configuration-management functions.
- Separate installation responsibilities from profile initialization.
- Never infer ownership solely from conventional configuration paths.

### 11.3 File and Profile Safety

- Validate managed markers before profile modifications.
- Use direct replacement for installer-owned files.
- Preserve unmanaged profile content.
- Avoid automatic backup creation.
- Use atomic writes where practical.
- Preserve appropriate encoding and line endings.
- Compare current and desired configuration before writing.
- Skip unnecessary file modifications.
- Protect managed resources against concurrent modifications.
- Reject operations that cross declared ownership boundaries.

### 11.4 Lifecycle Management

- Avoid duplicate profile sections, aliases, functions, and environment initialization.
- Detect existing dependencies before installation.
- Verify dependency availability and required versions.
- Recover safely from partially completed installations.
- Make installation, update, repair, and removal operations idempotent.
- Support dry-run execution for applicable lifecycle operations.
- Verify resource state after successful operations.

### 11.5 Error Handling and Verification

- Provide meaningful error messages.
- Report resource conflicts and ownership violations.
- Stop operations when marker validation fails.
- Avoid destructive operations outside managed boundaries.
- Clean up temporary files after successful or unsuccessful writes.
- Verify actual filesystem state rather than relying solely on command exit codes.
- Ensure repeated execution produces the same intended state.

## 12. Policy Summary

The configuration management model is based on three ownership rules and one execution guarantee.

**Installer-owned files:** Replace directly when necessary. Skip writing when already current. Do not create automatic backups.

**Installer-managed profile sections:** Validate registered markers and update only the managed sections. Preserve all unrelated content.

**User-owned files and content:** Preserve without modification unless explicitly authorized.

**Idempotent execution:** Installation, configuration, updates, repair, verification, and removal must be safe to execute repeatedly without accumulating duplicates, unnecessary changes, backups, or unintended side effects.

The resource registry defines ownership. Shared management functions enforce it. Marker validation protects profile boundaries. Change detection minimizes unnecessary writes. Atomic replacement protects file integrity where supported. Verification confirms the resulting state.

Automatic backups are not part of the standard installation, update, or removal workflow.

These rules apply consistently across all tools managed by `powershell-profile` and establish the foundation for predictable installation, configuration, updates, verification, recovery, and removal.Every installation, configuration, update, and removal script must follow these requirements:

- Use PowerShell 7.0+.
- Resolve paths dynamically rather than hardcoding user directories.
- Declare the ownership of every file it creates, updates, or removes.
- Separate installation responsibilities from profile initialization.
- Keep normal profile startup lightweight.
- Validate managed markers before profile modifications.
- Use direct replacement for installer-owned files.
- Preserve unmanaged profile content.
- Avoid automatic backup creation.
- Use atomic writes where practical.
- Compare current and desired configuration before writing.
- Skip unnecessary file modifications.
- Avoid duplicate profile sections, aliases, functions, and environment initialization.
- Detect existing dependencies before installation.
- Recover safely from partially completed installations.
- Make installation, update, and removal operations idempotent.
- Provide meaningful error messages.
- Verify configuration after installation.
- Avoid destructive operations outside managed boundaries.
- Ensure repeated execution produces the same intended state.

## 11. Policy Summary

The configuration management model is based on three ownership rules and one execution guarantee.

**Installer-owned files:** Replace directly when necessary. Skip writing when already current.

**Installer-managed profile sections:** Validate markers and update only the managed section. Preserve all unrelated content.

**User-owned files and content:** Preserve without modification unless explicitly authorized.

**Idempotent execution:** Installation, configuration, updates, and removal must be safe to execute repeatedly without accumulating duplicates, unnecessary changes, backups, or unintended side effects.

Automatic backups are not part of the standard installation or update workflow.

These rules apply consistently across all tools managed by `powershell-profile` and establish the foundation for predictable installation, configuration, updates, verification, recovery, and removal.
