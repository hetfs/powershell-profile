# Configuration Ownership, Safety, and Idempotency Policy

## 1. Purpose

This document defines the configuration ownership, modification, safety, and idempotency policies for `powershell-profile`.

Its purpose is to establish predictable configuration management while protecting user-owned files, PowerShell profile content, and personal customizations.

The policy applies to repository-maintained installation, configuration, update, repair, verification, and removal scripts.

It establishes three ownership categories:

1. Installer-owned configuration files.
2. Installer-managed profile sections.
3. User-owned configuration and content.

The policy applies to existing integrations and future tools. A tool is actively managed only when its integration and resources are present in the repository.

This document distinguishes policy requirements from implemented capabilities. A requirement does not establish that an existing script already satisfies it. Implementation status must be determined from the actual script and verified behavior.

## 2. Policy Status and Applicability

This policy defines three levels of requirements.

### 2.1 Required Baseline

The following requirements apply to every existing script and must be addressed as integrations are reviewed and maintained:

- Require PowerShell 7.0 or later.
- Declare the resources the script creates, modifies, or removes.
- Respect the ownership boundaries defined in this document.
- Never overwrite user-owned files without explicit authorization.
- Preserve content outside installer-managed profile sections.
- Validate managed markers before modifying or removing a section.
- Avoid duplicate profile sections, functions, aliases, and environment initialization.
- Avoid unnecessary writes.
- Keep normal profile startup free from installation and network operations.
- Report failures without falsely reporting successful configuration.
- Restrict cleanup to explicitly managed resources.
- Declare platform applicability accurately.

These requirements are mandatory. However, the current presence of a script does not mean that it has already been audited or brought into compliance.

Existing integrations must be reviewed incrementally. Changes to an integration must not introduce new violations or describe unimplemented safeguards as available.

### 2.2 Implementation Standards

Scripts must implement the following capabilities when introduced or revised and when the operation requires them:

- Change detection before writing.
- Temporary-file-based writes and safe replacement.
- Explicit encoding and line-ending handling.
- Destination and filesystem-boundary validation.
- Post-operation verification.
- `SupportsShouldProcess` for applicable modifying or destructive operations.
- Dependency detection and version verification.
- Recovery from incomplete operations.
- Detection of conflicting changes before replacing shared resources.

An implementation must not claim support for a capability unless the script actually provides it.

### 2.3 Future Architecture

The following capabilities remain architectural objectives:

- A centralized managed-resource registry.
- Shared configuration-management functions.
- Consistent resource locking across lifecycle operations.
- Centralized lifecycle state and verification.
- Common installation, repair, and removal workflows.

These capabilities become repository-wide implementation requirements when delivered and verified.

Until then, individual scripts must declare and enforce their own resource boundaries. They must not claim to use a centralized registry, shared management layer, or repository-wide locking mechanism that does not exist.

### 2.4 Implementation Status

The current repository contains scripts with different levels of safety and lifecycle support.

The policy is the required target state, not a certification that all existing scripts comply.

Known implementation differences include:

- Some scripts expose `SupportsShouldProcess`; others do not.
- Some scripts use temporary files and replacement strategies; these approaches are not uniform.
- Profile paths and marker-handling implementations differ between integrations.
- Dependency installation and verification differ by tool.
- The repository does not currently provide a centralized resource registry or shared lifecycle engine.
- `setprofile.ps1` currently uses `Copy-Item -Force` to replace the current-host profile. This behavior requires an explicit ownership and migration review before it can be considered compliant with the whole-file profile ownership policy.

Implementation status must be updated when scripts are reviewed or changed. Documentation must not imply that an unverified capability is implemented.

## 3. Core Principles

Configuration management follows these principles:

1. **Explicit ownership:** Every managed resource must have a clearly defined owner.
2. **Ownership before modification:** A script must establish its authority before creating, replacing, or removing a resource.
3. **Controlled modification:** Profile modifications must remain within explicitly defined managed sections unless the entire file has been explicitly designated as repository-owned.
4. **Content preservation:** User-owned files and content outside managed boundaries must remain unchanged.
5. **Marker validation:** Managed sections must pass structural validation before modification or removal.
6. **Direct replacement:** Fully installer-owned configuration files may be replaced when their desired content changes.
7. **Change awareness:** Unchanged resources must not be rewritten unnecessarily.
8. **Idempotency:** Repeated execution must converge on the intended configuration without accumulating duplicates or unnecessary changes.
9. **Restricted cleanup:** Scripts must not remove resources outside their declared ownership boundaries.
10. **Failure safety:** Failed operations must not knowingly leave partially written configuration.
11. **Verification:** Scripts must verify important resulting state rather than relying exclusively on command exit codes.
12. **Predictability:** Installation, update, repair, and removal must follow consistent ownership rules.

## 4. Configuration Ownership Model

Every configuration resource managed by the repository must belong to one of three categories.

### 4.1 Installer-Owned Configuration

Installer-owned configuration files are files that the repository is explicitly authorized to create, replace, maintain, and remove.

Examples of possible resources include:

- Repository-managed fzf options.
- Repository-managed bat configuration and theme files.
- Repository-managed eza theme files.
- Explicitly designated Starship configuration.
- Other tool configuration files explicitly assigned to the repository.

A conventional configuration path does not establish ownership.

For example, the existence of `~/.config/starship/starship.toml` does not automatically authorize an installer to replace it.

**Requirements:**

- Declare the exact managed path.
- Establish ownership before modifying an existing file.
- Create the file when it does not exist.
- Replace the complete file when it is explicitly installer-owned and differs from the desired configuration.
- Do not preserve obsolete content inside a fully installer-owned file.
- Compare current and desired content before writing.
- Skip writing when the file is already current.
- Use a safe replacement strategy.
- Verify the resulting file when appropriate.
- Remove the file only when its ownership is explicitly established.

Automatic backups are not part of the standard replacement workflow for installer-owned configuration files.

An existing file must never become installer-owned solely because it occupies a conventional tool configuration path.

### 4.2 Installer-Managed Profile Sections

Installer-managed profile sections are bounded sections of a PowerShell profile that the repository is authorized to maintain.

Current integrations use managed sections for tool initialization, environment configuration, aliases, and functions.

Examples of marker identifiers in the repository include:

- `BAT_THEME`
- `EZA`
- `FZF`
- `GHOSTSCRIPT`
- `STARSHIP`
- `WINUTIL`
- `ZOXIDE`

Each managed section must have a unique beginning and ending marker within its target profile.

**Requirements:**

- Add the section when it does not exist.
- Replace only the existing section when updating it.
- Preserve all content outside the marker boundaries.
- Validate markers before modifying or removing the section.
- Avoid duplicate functions, aliases, and environment initialization.
- Compare the resulting profile with the existing profile before writing.
- Skip writing when the resulting content is unchanged.
- Preserve encoding and line endings where practical.
- Never modify unrelated user-defined functions, aliases, variables, or commands.

Ownership is restricted to the content inside the declared marker boundaries.

A script must not assume ownership of an entire profile merely because it manages one section inside it.

### 4.3 User-Owned Configuration

User-owned configuration consists of files and content that the repository has not explicitly designated as installer-owned or installer-managed.

Examples include:

- `HETFSCustom.ps1`.
- User-defined PowerShell functions and aliases.
- Personal tool configuration files.
- Custom Yazi plugins and keybindings.
- Personal Starship configuration not explicitly assigned to the installer.
- Manually maintained configuration files.
- Profile content outside repository-managed markers.

**Requirements:**

- Never overwrite user-owned files without explicit authorization.
- Never remove user-owned content.
- Never modify personal configuration merely because a tool supports a conventional configuration path.
- Preserve user customizations during installation and updates.
- Provide integration points instead of taking ownership of personal configuration.
- Do not infer ownership from filenames, extensions, directories, or file contents.

`HETFSCustom.ps1` is user-owned and must remain outside repository-managed modification and removal operations.

### 4.4 Whole-File Profile Ownership

A PowerShell profile can be repository-owned only when the installation workflow explicitly establishes that ownership.

This is an exception to the normal managed-section approach.

Before replacing an entire profile file, an installer must:

1. Identify the exact profile path.
2. Determine whether the destination already exists.
3. Establish whether the existing file is repository-owned.
4. Refuse to overwrite an existing file of unknown or user-owned status.
5. Require an explicit installation or migration decision when ownership is ambiguous.
6. Preserve separate user customization files.
7. Document any backup or migration behavior.
8. Verify the resulting profile after installation.

A profile filename or location does not establish repository ownership.

Scripts must not silently replace an existing user profile with a repository template.

**Current implementation concern:** `setprofile.ps1` currently copies `Microsoft.PowerShell_profile.ps1` to `$PROFILE.CurrentUserCurrentHost` using `Copy-Item -Force`. The script does not establish ownership of an existing destination before replacement. This must be reviewed and corrected before the whole-file installation workflow can be considered compliant.

### 4.5 Ownership Enforcement

Ownership declarations must remain consistent across installation, update, repair, verification, and removal.

A script must not independently infer ownership from:

- File names.
- Directory names.
- File extensions.
- Conventional configuration paths.
- The presence of existing configuration content.

Ownership changes require an explicit implementation decision and corresponding updates to the relevant documentation and resource declarations.

## 5. Managed Resource Declarations

Every script must document the resources it creates, modifies, or removes.

At minimum, each declaration must identify:

- Resource identifier.
- Ownership category.
- Destination path or profile.
- Platform applicability.
- Management strategy.
- Managed markers, where applicable.
- Expected configuration format, where applicable.
- Verification behavior.
- Removal behavior, where applicable.

A script-local declaration may be used to document these boundaries.

The presence of a script-local declaration does not imply that the repository has a centralized registry.

### 5.1 Resource Declaration Requirements

- Resource identifiers must be unique within their declared scope.
- Profile sections must have unique marker identifiers.
- Paths must resolve to the intended destinations.
- User-owned resources must not be declared installer-owned.
- Shared parent directories must not be treated as exclusively managed.
- Removal operations must use the same ownership boundaries as installation.
- Platform-specific paths and behavior must be declared explicitly.
- Resource declarations must reflect actual script behavior.

### 5.2 Future Centralized Registry

A centralized registry is the intended long-term source of truth for managed resources.

When implemented, it must provide consistent ownership information to installation, update, verification, repair, and removal operations.

It should also define resource dependencies, platform applicability, path boundaries, marker identifiers, and cleanup behavior.

Until that implementation exists, script-local declarations and documentation must remain accurate and consistent.

## 6. Managed Marker Validation

All installer-managed profile sections must use valid and unique marker pairs.

### 6.1 Marker Structure

Every managed section must follow this structure:

```text
# ===== BEGIN TOOL CONFIGURATION =====

Managed configuration content.

# ===== END TOOL CONFIGURATION =====
```

The marker identifier must uniquely identify the integration within the target profile.

### 6.2 Validation Requirements

Before modifying or removing a managed section, scripts must verify:

1. Both markers exist or both are absent.
2. Each marker occurs exactly once.
3. The beginning marker appears before the ending marker.
4. Both markers occupy their own lines.
5. The managed section is structurally complete.
6. The section does not overlap another managed section.
7. The markers identify the expected integration.
8. No duplicate or conflicting section exists.
9. Marker identifiers match the script's resource declaration.

Where multiple registered sections exist in the same profile, validation must cover all relevant sections before the profile is modified.

### 6.3 Invalid Marker Handling

A script must stop the affected profile operation when it detects:

- A missing beginning marker when an ending marker exists.
- A missing ending marker when a beginning marker exists.
- Duplicate beginning markers.
- Duplicate ending markers.
- Reversed marker order.
- Malformed or overlapping sections.
- Conflicting ownership markers.
- Markers that do not match the expected integration.

The script must not automatically reconstruct or delete ambiguous profile content.

It must report the affected profile, integration, and marker problem so the user can repair the file before retrying.

### 6.4 Validation Failure

When marker validation fails:

- Do not modify the affected profile.
- Do not remove any section from that profile.
- Do not reconstruct missing sections.
- Do not modify unrelated profile content.
- Report the affected file and marker identifier.
- Provide enough information for manual diagnosis.

A validation failure must prevent partial modification of other managed sections in the same profile transaction.

## 7. File Modification and Write Strategy

### 7.1 Direct Replacement

Installer-owned configuration files use complete-file replacement when their content differs from the desired state.

The installer must:

1. Generate the complete desired configuration.
2. Validate generated content where practical.
3. Resolve and validate the destination.
4. Read the existing configuration when present.
5. Compare current and desired content.
6. Skip writing when the contents are identical.
7. Replace the destination when the contents differ.
8. Verify the resulting file when appropriate.

Replacement must not create automatic backup files as part of the standard configuration workflow.

### 7.2 Safe and Atomic Writes

Where supported, configuration updates should use temporary files and safe replacement.

Recommended workflow:

1. Resolve and validate the destination path.
2. Create a temporary file in the destination directory.
3. Write the complete desired content.
4. Flush and complete the write operation.
5. Validate the temporary file where practical.
6. Replace the destination using a supported safe replacement operation.
7. Verify the resulting destination.
8. Remove any remaining temporary file after success or failure.

Temporary files must not become permanent configuration resources.

If replacement fails, the implementation must avoid knowingly leaving a partially written destination.

Atomic replacement is not guaranteed across every filesystem, operating system, storage device, or failure condition. Where it is unavailable, scripts must use the safest supported alternative and report relevant limitations.

### 7.3 Encoding and Formatting

Configuration writers must:

- Use UTF-8 without BOM by default for newly generated files.
- Detect and preserve existing profile encoding where practical.
- Preserve CRLF or LF line endings when modifying existing profiles.
- Avoid unnecessary encoding conversions.
- Use consistent formatting and indentation.
- Avoid introducing trailing whitespace.
- Preserve relevant file permissions where supported.
- Avoid unnecessary rewrites.

Encoding and newline handling must be explicit rather than dependent on inconsistent runtime defaults.

### 7.4 Change Detection

Before writing an existing resource, scripts must compare its current content with the desired content.

When the content is identical:

- Do not rewrite the file.
- Do not change its modification timestamp unnecessarily.
- Do not create temporary files unnecessarily.
- Report that the configuration is already current when useful.

When the content differs, apply the replacement strategy appropriate to its ownership category.

### 7.5 Path and Filesystem Boundary Validation

Before creating, replacing, or removing a resource, scripts must:

- Resolve the destination dynamically.
- Validate the intended destination.
- Confirm that the resource is within its declared management boundary.
- Reject unexpected path traversal.
- Handle symbolic links and Windows reparse points safely.
- Avoid following unexpected links outside managed boundaries.
- Avoid deleting shared parent directories containing unmanaged content.

A conventional configuration directory is not automatically an exclusively managed directory.

## 8. PowerShell Profile Modification

PowerShell profiles can contain both repository-managed and user-maintained content. Scripts must use controlled modifications.

### 8.1 Profile Resolution

Resolve the intended profile dynamically using the appropriate `$PROFILE` property.

PowerShell provides different profile paths for different hosts and scopes. The selected property must match the intended installation target.

Scripts must not hardcode user-specific profile paths unless the integration intentionally targets a documented, fixed profile location.

They must not assume ownership of the entire profile directory.

**Current repository distinction:**

- The main repository profile is `Microsoft.PowerShell_profile.ps1`.
- `setprofile.ps1` installs that repository profile into the current-host profile path.
- Several integrations target `$PROFILE.CurrentUserAllHosts`.
- Some Windows-specific integrations target `Documents\PowerShell\profile.ps1` directly.

These destinations are not interchangeable. Each integration must document its actual target.

### 8.2 Modification Workflow

The required profile modification workflow is:

1. Resolve the intended profile path.
2. Read the existing profile when present.
3. Identify the managed sections relevant to the operation.
4. Validate all relevant marker pairs.
5. Abort the profile transaction if validation fails.
6. Generate the desired managed sections.
7. Construct the complete resulting profile in memory.
8. Replace existing managed sections or append missing sections.
9. Preserve all unrelated content.
10. Compare the resulting profile with the existing content.
11. Skip writing when the contents are identical.
12. Write using the approved file-write strategy.
13. Verify that every expected managed section exists exactly once.

### 8.3 Preservation Requirements

The installer must not:

- Replace an entire user-owned profile with generated content.
- Remove unrelated profile sections.
- Delete personal profile files.
- Modify `HETFSCustom.ps1`.
- Assume ownership of the entire PowerShell profile directory.
- Append another section when a valid managed section already exists.
- Rewrite the profile unnecessarily.
- Change unrelated profile encoding or line endings unnecessarily.

Content outside managed marker boundaries must remain unchanged.

Where practical, preservation should be verified at the byte level for unaffected content.

### 8.4 Profile Transaction Boundaries

All relevant managed sections within one profile must be validated before that profile is modified.

The complete resulting profile must be generated and validated before committing the update.

If the resulting profile cannot be written successfully, the implementation must avoid knowingly leaving a partially updated profile.

A profile update is one logical transaction, even when it modifies multiple managed sections.

## 9. Idempotent Installation and Update Behavior

Installation and configuration scripts must implement idempotent execution.

Idempotency means that repeated execution produces the same intended configuration state without accumulating duplicates or unnecessary modifications.

### 9.1 Desired-State Management

Each installer must define the desired state of the resources it owns.

The installer must:

1. Discover the current system state.
2. Identify the resources it is authorized to manage.
3. Validate existing managed profile sections.
4. Generate the desired configuration.
5. Compare current and desired states.
6. Apply only the necessary changes.
7. Verify the resulting state.

Scripts must not assume that every installation starts from a clean system.

They must account for existing installations, previous executions, and partially completed operations.

### 9.2 Repeated Execution

Running an installer multiple times must not:

- Create duplicate profile sections.
- Append duplicate aliases or functions.
- Duplicate environment initialization.
- Reinstall dependencies unnecessarily.
- Rewrite unchanged configuration files.
- Rewrite unchanged profiles.
- Accumulate temporary files.
- Create unapproved backup files.
- Remove user-owned content.
- Introduce conflicting configuration entries.

Repeated execution must converge on the same desired state.

### 9.3 File Creation and Replacement

| Current state | Expected behavior |
|---|---|
| Configuration file does not exist | Create the desired file when the resource is installer-owned. |
| Installer-owned configuration exists and is current | Skip writing. |
| Installer-owned configuration exists and differs | Replace it with the desired content. |
| Installer-owned configuration contains obsolete settings | Replace the complete file. |
| User-owned configuration exists | Preserve it unless explicit authorization is provided. |
| Configuration directory does not exist | Create only the required directory. |
| Configuration directory already exists | Reuse it. |
| Destination is an unexpected symbolic link or reparse point | Reject the operation unless an explicit policy authorizes it. |

### 9.4 Profile Integration

| Current state | Expected behavior |
|---|---|
| Managed section does not exist | Add the section once. |
| Managed section exists and is current | Skip writing. |
| Managed section exists and differs | Replace only the managed section. |
| Managed section is duplicated | Stop and report an error. |
| Beginning marker is missing | Stop when the ending marker exists. |
| Ending marker is missing | Stop when the beginning marker exists. |
| User-owned content exists outside markers | Preserve it. |
| Installer runs repeatedly | Maintain exactly one valid managed section. |

### 9.5 Dependency Installation

Dependency installation must also be idempotent.

Scripts must:

- Detect existing executables before installation.
- Verify that detected executables are usable.
- Verify required versions where applicable.
- Avoid reinstalling dependencies that already meet requirements.
- Install only missing or explicitly outdated dependencies.
- Verify installation results.
- Report failed or unavailable dependencies without falsely reporting success.
- Respect platform-specific package-manager support.
- Avoid assuming that package installation succeeded merely because the package manager returned control.

Executable discovery and dependency version validation are separate checks.

An executable's availability does not prove its package provenance or that it meets the required version.

### 9.6 Configuration Drift

Configuration drift occurs when a managed resource differs from its declared desired state.

Handle drift according to ownership:

**Installer-owned files**

Replace modified content with the desired configuration when the installer is executed.

**Installer-managed profile sections**

Replace only the content inside valid managed markers.

**User-owned files and content**

Preserve without modification.

A manually modified user-owned file must never be treated as installer-owned merely because it occupies a familiar configuration path.

### 9.7 Partial Installation Recovery

An installation may stop because of a missing dependency, permission error, interrupted process, or filesystem failure.

Subsequent executions must:

1. Rediscover the current system state.
2. Inspect which operations completed successfully.
3. Reuse existing valid resources.
4. Retry incomplete operations where appropriate.
5. Avoid duplicating completed configuration.
6. Preserve unrelated files and user content.
7. Verify the final state.

Recovery must be based on actual resource inspection and desired-state comparison, not solely on an earlier execution's exit status.

### 9.8 Concurrency Protection

Scripts that modify shared resources should prevent conflicting concurrent operations.

The long-term implementation should provide:

- A consistent locking strategy.
- Appropriate lock scope.
- A reasonable lock timeout.
- Clear lock acquisition failure messages.
- Reliable lock release after success or failure.
- Recovery from abandoned lock state.

Concurrency protection must account for supported operating systems and filesystem behavior.

Until a shared locking mechanism exists, scripts must not claim repository-wide concurrency protection.

### 9.9 Dry-Run Support

Lifecycle scripts that modify or remove resources should support PowerShell's `SupportsShouldProcess` functionality where applicable.

Applicable scripts should provide `-WhatIf` and `-Confirm` behavior.

Dry-run execution must accurately report:

- Configuration files that would be created.
- Installer-owned files that would be replaced.
- Managed profile sections that would be added, updated, or removed.
- Dependencies that would be installed or updated.
- Resources that would be removed.
- Conflicts that would prevent execution.

A dry run must not perform the modifications it reports.

Scripts that do not currently support `SupportsShouldProcess` must not advertise `-WhatIf` or `-Confirm` support.

### 9.10 Idempotency Verification

Installation and configuration scripts must be tested for repeated execution.

Relevant tests should cover:

- First execution on a clean configuration.
- Second execution without changes.
- Subsequent executions without changes.
- Drift in an installer-owned configuration file.
- Changes to content outside a managed profile section.
- An existing valid managed section.
- Duplicated or malformed markers.
- An interrupted installation.
- Missing or unavailable dependencies.
- Conflicting concurrent operations where locking is implemented.
- Dry-run execution where supported.

Expected results:

- No duplicate managed sections.
- No unnecessary file modifications.
- No unapproved backups.
- No unexpected changes to user-owned content.
- Correct replacement of installer-owned configuration.
- Safe handling of incomplete operations.
- Consistent final configuration across repeated executions.

Tests must distinguish implemented capabilities from future requirements.

## 10. Removal and Cleanup Policy

Removal operations must follow the same ownership boundaries as installation.

Removal must also be idempotent.

### 10.1 Installer-Owned Configuration

A removal script may remove files explicitly declared as installer-owned.

It must:

- Verify ownership and resolved paths before deletion.
- Skip files that are already absent.
- Avoid deleting unrelated files in shared directories.
- Remove directories only when explicitly managed and empty, unless broader cleanup is authorized.
- Report resources that cannot be safely removed.
- Avoid following unexpected symbolic links or reparse points outside managed boundaries.

### 10.2 Installer-Managed Profile Sections

A removal script may remove valid managed sections using their declared marker pairs.

It must:

- Validate markers before removal.
- Remove the section only when it exists and passes validation.
- Skip removal when the section is already absent.
- Preserve content outside the section.
- Remove exactly one valid section.
- Stop if markers are malformed or duplicated.
- Validate all relevant sections before modifying the profile.
- Skip writing when the resulting profile is unchanged.

### 10.3 User-Owned Configuration

Removal must preserve all user-owned files and content.

This includes personal profiles, custom functions, aliases, plugins, themes, and configuration files that are not explicitly owned by the repository.

### 10.4 Restricted Cleanup

Removal scripts must never:

- Delete an entire user configuration directory without explicit authorization.
- Remove unrelated files from shared configuration directories.
- Delete a complete user-owned PowerShell profile.
- Remove `HETFSCustom.ps1`.
- Delete untracked or user-owned resources.
- Remove user-owned plugins, themes, or customizations.
- Follow unexpected filesystem links to delete resources outside managed boundaries.

If managed markers are invalid, the script must stop the affected profile cleanup.

### 10.5 Repeated Removal

Running a removal operation multiple times must produce a consistent result.

After successful removal:

- Installer-owned files should be absent.
- Managed profile sections should be absent.
- User-owned files should remain untouched.
- Missing managed resources should be treated as already removed.
- Empty managed directories may be removed according to their declared cleanup policy.
- Subsequent executions must not produce destructive side effects.

### 10.6 Removal Verification

After removal, scripts should verify:

- Registered installer-owned files are absent.
- Registered managed profile sections are absent.
- User-owned resources remain intact.
- Unrelated profile content remains unchanged.
- Shared configuration directories remain intact.
- No unexpected temporary files remain.

The current repository does not provide a centralized removal workflow for all integrations. Each script must document whether removal is supported.

## 11. Current Tool Integration Inventory

The following inventory reflects the repository structure reviewed for this policy.

It identifies existing scripts and their declared scope. It does not certify that every script already satisfies every policy requirement.

| Integration | Repository script | Declared platform scope | Current responsibility and ownership boundary |
|---|---|---|---|
| bat | `scripts/windows/bat-config.ps1` | Windows, Linux, macOS | Maintains bat configuration and Catppuccin theme files; manages a `BAT_THEME` profile section. |
| eza | `scripts/windows/eza-config.ps1` | Windows | Installs or upgrades eza through WinGet, manages the theme file, and maintains a profile section. Its `-Force` option permits replacement of a differing theme file. |
| fzf | `scripts/windows/fzf-config.ps1` | Windows, Linux, macOS | Maintains fzf options and a profile section. WinGet dependency installation is Windows-specific. |
| Ghostscript | `scripts/windows/ghostscript-config.ps1` | Windows | Adds a Ghostscript profile integration. It does not install or update Ghostscript. |
| Git | `scripts/windows/git-config.ps1` | Windows | Configures declared Git settings, identity, optional Delta integration, and aliases. It does not directly replace `.gitconfig` or modify PowerShell profiles. |
| Nerd Fonts | `scripts/windows/nerdfonts-install.ps1` | Windows | Downloads, verifies, extracts, and installs selected Nerd Font families for the current user. |
| Starship | `scripts/windows/starship-config.ps1` | Windows, Linux, macOS | Maintains a Starship configuration file and a managed all-hosts profile section. |
| WinUtil | `scripts/windows/winutil.ps1` | Windows | Maintains the WinUtil profile section and its declared commands. |
| zoxide | `scripts/windows/zoxide-config.ps1` | Windows profile path | Maintains a zoxide profile section and its helper commands. |

The `scripts/windows/` directory name does not establish that every script is Windows-only. Platform support is determined by each script's actual validation, paths, dependencies, and implementation.

### 11.1 Inventory Boundaries

The following distinctions are important:

- Yazi is not an active repository integration because a Yazi configuration script is not present in the current repository structure.
- fzf documents compatibility with Yazi, but this does not make Yazi an installer-managed resource.
- Git configuration is performed through Git configuration operations rather than direct replacement of `.gitconfig`.
- Ghostscript configuration assumes Ghostscript is already installed.
- WinUtil integration provides PowerShell commands; it does not manage the WinUtil application installation.
- Nerd Fonts installation manages selected font files and related Windows font registration.
- Starship and bat declare cross-platform support, but their behavior must still be verified on each supported platform.

### 11.2 Integration Documentation

For every integration, documentation must define:

- Ownership category.
- Managed configuration paths.
- Managed profile markers, where applicable.
- Desired configuration state.
- Installation and update behavior.
- Dependency requirements.
- Platform applicability.
- Verification requirements.
- Removal behavior, where supported.
- Known limitations.

A tool must not overwrite a user-owned configuration file merely because the tool supports a conventional configuration path.

Personal customization must use a separate file, an explicit override, or another documented integration point.

## 12. Implementation Requirements

### 12.1 Platform and Runtime

- Use PowerShell 7.0 or later.
- Support Windows, Linux, and macOS only where the relevant tool and script support those platforms.
- Resolve paths dynamically where the target is host- or user-dependent.
- Use platform-appropriate filesystem and package-management operations.
- Keep normal profile startup lightweight.
- Do not perform installation, downloads, repository updates, or other network operations automatically during profile startup.

Platform support must be declared per integration. Repository-level cross-platform goals do not mean every script supports every operating system.

### 12.2 Ownership and Resource Management

- Declare the ownership of every resource a script creates, updates, or removes.
- Use consistent resource identifiers and marker names.
- Separate installation responsibilities from profile initialization.
- Never infer ownership solely from conventional paths.
- Keep resource declarations consistent across lifecycle operations.

### 12.3 File and Profile Safety

- Validate managed markers before profile modifications.
- Use direct replacement for explicitly installer-owned files.
- Preserve unmanaged profile content.
- Avoid automatic backups in standard configuration replacement workflows.
- Use safe writes and atomic replacement where practical.
- Preserve appropriate encoding and line endings.
- Compare current and desired configuration before writing.
- Skip unnecessary modifications.
- Reject operations outside declared ownership boundaries.

### 12.4 Lifecycle Management

- Avoid duplicate profile sections, aliases, functions, and environment initialization.
- Detect existing dependencies before installation.
- Verify dependency availability and required versions.
- Recover safely from incomplete operations.
- Make supported installation, update, repair, and removal operations idempotent.
- Support dry-run execution where applicable.
- Verify important resource state after successful operations.

### 12.5 Error Handling and Verification

- Provide meaningful error messages.
- Report resource conflicts and ownership violations.
- Stop when marker validation fails.
- Avoid destructive operations outside managed boundaries.
- Clean up temporary files after successful or unsuccessful writes.
- Verify actual filesystem state rather than relying solely on command exit codes.
- Report unsupported operations and platform limitations accurately.

## 13. Related Repository Documentation

The following documents define related project practices and implementation details.

| Document | Repository path | Purpose |
|---|---|---|
| Contribution guide | [`Contributing.md`](../../Contributing.md) | Defines contribution requirements, development standards, and validation practices. |
| PowerShell customization guide | [`HETFScustom.md`](HETFScustom.md) | Documents supported personal customization points and profile overrides. |
| Setup and profile tools guide | [`setup-profil-tools.md`](setup-profil-tools.md) | Documents setup behavior, installed tools, and related installation responsibilities. |
| PowerShell tools inventory | [`00-pwsh-profile-tools.md`](../guides/tools/00-pwsh-profile-tools.md) | Lists the tools supported by the profile setup. |
| bat configuration guide | [`bat-config.md`](../guides/tools/bat-config.md) | Documents the bat integration. |
| fzf configuration guide | [`fzf-config.md`](../guides/tools/fzf-config.md) | Documents the fzf integration. |

The contribution guide is the entry point for repository development standards. This policy is the authoritative reference for configuration ownership and lifecycle safety.

When an implementation changes ownership, managed resources, profile markers, or lifecycle behavior, update this policy and the relevant integration documentation.

## 14. Policy Summary

The configuration management model follows three ownership rules and one execution guarantee.

**Installer-owned files:** Replace the complete file when authorized and necessary. Skip writing when current. Do not create automatic backups as part of standard configuration replacement.

**Installer-managed profile sections:** Validate marker pairs and update only the managed sections. Preserve all unrelated content.

**User-owned files and content:** Preserve without modification unless the user explicitly authorizes a change.

**Idempotent execution:** Installation, configuration, updates, repair, verification, and removal must produce predictable results when repeated without accumulating duplicates, unnecessary changes, or unintended side effects.

Resource declarations establish management boundaries. Marker validation protects profile content. Change detection minimizes unnecessary writes. Safe replacement protects file integrity where supported. Verification confirms the resulting state.

A centralized registry, shared management functions, and cross-script concurrency controls remain future architectural objectives until implemented and verified.

Existing scripts must be reviewed against this policy. Their presence in the repository is not evidence of full compliance.

These rules establish the ownership and safety foundation for current and future integrations maintained by `powershell-profile`.
