# HETFS PowerShell Profile — Engineering Roadmap

**Repository:** [hetfs/powershell-profile](https://github.com/hetfs/powershell-profile)
**Project:** HETFS PowerShell Profile
**Roadmap version:** 1.0.0
**Status:** Proposed
**Platform target:** Windows, Linux, and macOS
**Minimum runtime:** PowerShell 7.0+

---

## 1. Vision

Build a reliable, modular, secure, and cross-platform PowerShell profile that provides a consistent developer experience across Windows, Linux, macOS, servers, and development environments.

The project should offer:

- A predictable PowerShell startup experience.
- Useful productivity commands and shell enhancements.
- Modular integrations for external developer tools.
- Explicit separation between repository-managed and user-owned configuration.
- Safe, repeatable installation and update operations.
- Cross-platform behavior with clear platform boundaries.
- Automated tests and verifiable installation outcomes.
- Complete documentation for users and contributors.

The project should remain lightweight and composable. It should not become a package manager, operating-system provisioning framework, or unrestricted configuration management tool.

## 2. Engineering principles

All development should follow these principles:

1. **Safety first:** Never overwrite user-owned configuration without explicit authorization.
2. **Explicit ownership:** Every managed file and profile section must have a defined owner.
3. **Idempotency:** Repeated executions must not introduce unintended changes.
4. **Cross-platform compatibility:** Platform-specific behavior must be isolated.
5. **Minimal startup:** Profile initialization must not install packages, download files, or perform network updates.
6. **Fail transparently:** Report failures instead of displaying misleading success messages.
7. **Verifiable changes:** Validate configuration before deployment and verify it afterward.
8. **Recoverability:** Operations that modify existing configuration must have a defined recovery strategy.
9. **Modularity:** Each integration must have a clear responsibility and interface.
10. **Documentation as part of delivery:** Every feature must include appropriate documentation and tests.

---

# 3. Roadmap overview

| Phase | Priority | Focus | Completion objective |
|---|---|---|---|
| 0 | Critical | Ownership and installation safety | Protect user configuration |
| 1 | Critical | Runtime and architecture | Establish reliable PowerShell 7+ behavior |
| 2 | High | Configuration management | Standardize integrations and deployment |
| 3 | High | Testing and CI | Verify functionality across platforms |
| 4 | High | Documentation | Establish complete project documentation |
| 5 | Medium | Developer experience | Improve usability and discoverability |
| 6 | Medium | Release engineering | Establish predictable releases and maintenance |

**Implementation order:** Complete each phase's required acceptance criteria before moving to the next. Avoid introducing unrelated features while critical installation and ownership defects remain.

---

# 4. Detailed implementation roadmap

## Phase 0 — Configuration ownership and installation safety

**Priority:** Critical
**Objective:** Establish a reliable ownership contract for every file and profile section managed by the project.

### 0.1 Configuration ownership model

Formalize three ownership categories.

| Category | Ownership | Installer behavior |
|---|---|---|
| Installer-owned files | Repository or installer | May replace only after ownership verification |
| Installer-managed profile sections | Repository or installer within validated markers | May modify only the marked section |
| User-owned configuration | User | Must remain untouched |

Implement a shared ownership decision process.

It should classify targets as:

- `Absent`
- `VerifiedManaged`
- `UserOwned`
- `Modified`
- `Unknown`
- `Invalid`

The ownership decision must happen before any write operation.

### 0.2 Managed profile sections

Standardize unique markers for installer-managed profile integrations.

Example:

```powershell
# ===== BEGIN EZA CONFIGURATION =====

# Repository-managed eza configuration.

# ===== END EZA CONFIGURATION =====
```

Requirements:

- Both markers must exist.
- Each marker must occur exactly once.
- The beginning marker must precede the ending marker.
- Nested or malformed sections must be rejected.
- Content outside the managed section must remain unchanged.
- Missing or malformed markers must never trigger a whole-profile replacement.

### 0.3 Safe file operations

Create shared operations for:

- Ownership verification.
- Existing-file inspection.
- File staging.
- Content validation.
- Replacement.
- Post-write verification.
- Rollback.
- Locking and concurrent execution protection.

Use unique temporary files in the destination directory where supported.

Do not assume that moving a temporary file guarantees an atomic transaction on every filesystem.

### 0.4 Update and installation safety

Apply the ownership contract consistently to:

- `setup.ps1`
- `setprofile.ps1`
- `Update-Profile`
- Every tool configuration installer.

Additional requirements:

- A backup must not be treated as permission to overwrite.
- `-Force` must not bypass ownership verification.
- Existing user-owned files must be preserved.
- Reparse points and symbolic links must be handled explicitly.
- Downloaded files must be validated before installation.
- Failed operations must not leave partially written configuration.

### Acceptance criteria

- [ ] Existing user-owned profiles are never silently replaced.
- [ ] Unknown configuration targets are rejected by default.
- [ ] Managed sections are validated before modification.
- [ ] Malformed markers cause a safe failure.
- [ ] Failed updates preserve the previous working configuration.
- [ ] Repeated executions do not create duplicate sections.
- [ ] Concurrent operations cannot silently overwrite each other.
- [ ] All profile installation paths use the same ownership contract.

**Deliverable:** Configuration ownership and transaction layer.

---

## Phase 1 — Runtime consistency and profile architecture

**Priority:** Critical
**Objective:** Establish a consistent PowerShell 7+ runtime and separate portable profile functionality from platform-specific integrations.

### 1.1 Runtime contract

Standardize the project on PowerShell 7.0+.

Requirements:

- Every executable installer must validate the runtime.
- Profile scripts must declare their minimum version.
- Windows PowerShell 5.1 compatibility must not be advertised.
- Native command execution must handle exit codes correctly.
- Runtime checks must happen before performing system modifications.

### 1.2 Profile initialization

Define a predictable initialization lifecycle.

Recommended sequence:

1. Validate the runtime.
2. Initialize core profile variables.
3. Resolve platform information.
4. Load user customization.
5. Initialize core functions.
6. Configure the interactive shell.
7. Initialize optional integrations.
8. Register completions.
9. Expose help and diagnostics.

The profile must not install missing dependencies or perform network operations.

### 1.3 Platform separation

Separate platform-specific behavior.

| Platform | Responsibilities |
|---|---|
| Windows | Windows Terminal, WinGet, Windows administration, WinUtil integrations |
| Linux | Linux clipboard utilities, shell integrations, Linux-specific system commands |
| macOS | macOS clipboard utilities, Homebrew-related integrations where explicitly supported |

Use PowerShell's platform variables:

```powershell
$IsWindows
$IsLinux
$IsMacOS
```

Do not assume that a command available on Windows exists on Linux or macOS.

### 1.4 User customization

Preserve `HETFSCustom.ps1` as a user-owned extension point.

Requirements:

- Load it without modifying it.
- Keep documented override variables and functions.
- Define override precedence.
- Handle missing customization files gracefully.
- Report the resolved customization path.
- Prevent customization failures from silently corrupting core initialization.

### 1.5 Core profile responsibilities

Keep the core profile focused on:

- Shell initialization.
- Common productivity functions.
- Editor resolution.
- PSReadLine configuration.
- Completion registration.
- Optional integration initialization.
- Help and diagnostics.

Move installation and configuration deployment responsibilities out of the profile.

### Acceptance criteria

- [ ] All supported entry points require PowerShell 7+.
- [ ] The profile starts without network access.
- [ ] No package installation occurs during startup.
- [ ] Missing optional dependencies do not prevent startup.
- [ ] User customization remains outside repository ownership.
- [ ] Windows-only functionality is isolated.
- [ ] Startup behavior is documented and predictable.

**Deliverable:** Consistent, modular, cross-platform profile runtime.

---

## Phase 2 — Configuration management and tool integrations

**Priority:** High
**Objective:** Standardize how external developer tools are installed, configured, verified, and maintained.

### 2.1 Standard installer contract

Every tool installer should follow a common interface.

Recommended capabilities:

- `-WhatIf`
- `-Confirm`
- Explicit installation options.
- Dependency detection.
- Configuration ownership verification.
- Idempotent configuration deployment.
- Post-installation verification.
- Structured result reporting.

Use consistent exit codes:

| Exit code | Meaning |
|---|---|
| `0` | Operation completed successfully |
| `1` | Operation failed |
| `2` | Operation completed with unverified results or required verification was unavailable |

Define the exact semantics before applying the convention across scripts.

### 2.2 Tool integration inventory

Review every existing integration.

| Integration | Required work |
|---|---|
| Git | Verify executable availability, configuration, and command behavior |
| eza | Enforce managed profile section ownership and theme deployment |
| fzf | Verify installation, initialization, and key bindings |
| zoxide | Standardize initialization and navigation helpers |
| Starship | Validate configuration ownership and prompt initialization |
| bat | Verify configuration and theme deployment |
| Ghostscript | Define installation and executable verification |
| WinUtil | Validate managed profile section and Windows-only requirements |
| Nerd Fonts | Verify installed font families and installation outcomes |
| Terminal-Icons | Verify module availability and import behavior |

### 2.3 Dependency verification

Distinguish between:

- Executable availability.
- Package-manager installation status.
- Package provenance.
- Installed version.
- Configuration availability.
- Runtime initialization status.

A successful `Get-Command` check does not prove package provenance or version compliance.

### 2.4 Installation reporting

Each installer should report:

- Detected dependencies.
- Installed dependencies.
- Existing dependencies.
- Configuration changes.
- Skipped operations.
- Failed operations.
- Verification results.

The final status must reflect failures from individual operations.

### Acceptance criteria

- [ ] All installers follow the documented contract.
- [ ] All managed profile modifications use shared ownership logic.
- [ ] Installers are idempotent.
- [ ] Existing user configuration is preserved.
- [ ] Native exit codes are checked.
- [ ] Dependency and configuration verification are separate.
- [ ] Installation results are accurate and actionable.

**Deliverable:** Standardized tool integration framework.

---

## Phase 3 — Automated testing and continuous integration

**Priority:** High
**Objective:** Establish automated verification for profile behavior and configuration management.

### 3.1 Testing framework

Use Pester for PowerShell tests.

Organize tests into:

```text
tests/
├── unit/
├── integration/
├── fixtures/
└── helpers/
```

### 3.2 Unit tests

Test:

- Runtime validation.
- Platform detection.
- Profile path resolution.
- Command availability.
- Customization loading.
- Override resolution.
- Ownership classification.
- Marker validation.
- File content validation.
- Result reporting.

### 3.3 Integration tests

Test:

- Initial profile installation.
- Profile updates.
- Managed section creation.
- Managed section updates.
- Idempotent execution.
- Existing user content preservation.
- Invalid marker rejection.
- Modified configuration rejection.
- Reparse-point handling.
- Failed-write recovery.
- Concurrent execution protection.

Use temporary test directories and fixtures. Tests must not modify the developer's actual PowerShell profile.

### 3.4 Cross-platform CI

Build a CI matrix covering:

- Windows.
- Linux.
- macOS.

Run:

- PowerShell parser validation.
- Pester tests.
- PSScriptAnalyzer.
- Markdown linting.
- Vale documentation checks.
- Repository formatting checks.

### 3.5 Quality gates

A pull request should not merge when:

- PowerShell syntax validation fails.
- Required tests fail.
- Static analysis reports blocking issues.
- Documentation checks fail.
- Ownership policy tests fail.

### Acceptance criteria

- [ ] Unit tests cover core functions.
- [ ] Integration tests cover installation and recovery.
- [ ] Tests run on all supported operating systems.
- [ ] CI does not modify the host's actual profile.
- [ ] Quality checks run automatically on pull requests.
- [ ] Critical ownership and recovery paths have regression tests.

**Deliverable:** Automated cross-platform quality pipeline.

---

## Phase 4 — Documentation and contributor experience

**Priority:** High
**Objective:** Make the project understandable, installable, maintainable, and easy to contribute to.

### 4.1 Core documentation

Maintain:

- `README.md`
- `structure.md`
- `Contributing.md`
- `LICENSE`
- `docs/architecture/configuration-ownership.md`
- `docs/architecture/HETFScustom.md`
- `docs/architecture/setup-profil-tools.md`

### 4.2 User guides

Document:

- Installation prerequisites.
- Initial setup.
- Manual installation.
- Profile customization.
- Available commands.
- Tool integrations.
- Configuration ownership.
- Updating the profile.
- Recovery procedures.
- Troubleshooting.

### 4.3 Tool documentation

Each integration should have a guide containing:

1. Purpose.
2. Supported platforms.
3. Prerequisites.
4. Installation behavior.
5. Configuration files.
6. Ownership rules.
7. Idempotency behavior.
8. Verification.
9. Recovery.
10. Known limitations.

### 4.4 Architecture documentation

Document:

- Profile initialization lifecycle.
- Runtime compatibility contract.
- Platform boundaries.
- Configuration ownership model.
- Installation transaction lifecycle.
- Customization and override precedence.
- Tool integration responsibilities.

### 4.5 Documentation quality

Enforce:

- Vale.
- markdownlint-cli2.
- EditorConfig.
- Consistent Markdown structure.
- Correct relative links.
- Docusaurus-compatible documentation conventions.

### Acceptance criteria

- [ ] Every supported feature has documentation.
- [ ] Every installer has a corresponding guide.
- [ ] Repository structure documentation reflects the actual tree.
- [ ] All internal links resolve.
- [ ] Documentation checks pass in CI.
- [ ] Installation and recovery instructions are reproducible.

**Deliverable:** Complete user and contributor documentation.

---

## Phase 5 — Developer experience and usability

**Priority:** Medium
**Objective:** Improve everyday usability without compromising reliability.

### 5.1 Command discoverability

Improve:

- `Show-Help`
- `Get-ProfileHelp`
- `Get-ProfileStatus`
- `Show-ProfileStatus`
- `Find-ProfileCommand`

Ensure help output reflects actual commands and installed capabilities.

### 5.2 Consistent command behavior

Review command names that may conflict with native PowerShell commands or familiar Unix utilities.

Examples:

- `grep`
- `sed`
- `which`
- `df`
- `gc`
- `touch`

Document aliases and avoid surprising users by changing established command semantics.

### 5.3 Interactive shell experience

Review:

- PSReadLine history.
- Prediction behavior.
- Key bindings.
- Completion.
- Prompt initialization.
- Clipboard helpers.
- Editor integration.
- Navigation commands.

Optional tools should enhance the experience without becoming mandatory dependencies.

### 5.4 Diagnostics

Provide a clear status report covering:

- PowerShell version.
- Operating system.
- Active profile.
- Customization file.
- Optional dependencies.
- Loaded integrations.
- Configuration status.
- Detected issues.

### Acceptance criteria

- [ ] Users can discover available commands.
- [ ] Diagnostics explain missing dependencies.
- [ ] Aliases are documented.
- [ ] Optional integrations can be disabled.
- [ ] The profile remains usable without external productivity tools.

**Deliverable:** Improved developer experience.

---

## Phase 6 — Release engineering and long-term maintenance

**Priority:** Medium
**Objective:** Establish predictable releases, versioning, and project maintenance.

### 6.1 Version management

Adopt Semantic Versioning.

- Major: breaking changes.
- Minor: backward-compatible functionality.
- Patch: backward-compatible fixes.

### 6.2 Release workflow

Automate:

- Version validation.
- Changelog generation.
- Test execution.
- Documentation validation.
- Release notes.
- GitHub release creation.

### 6.3 Distribution integrity

Improve installation source verification.

Consider:

- Versioned release assets.
- SHA-256 checksums.
- Release metadata.
- Immutable version references.
- Signed release artifacts where practical.

Avoid relying exclusively on mutable `main` branch URLs for reproducible installations.

### 6.4 Maintenance policy

Establish:

- Supported PowerShell versions.
- Supported operating systems.
- Dependency update policy.
- Security issue reporting.
- Deprecation policy.
- Release support expectations.

### Acceptance criteria

- [ ] Releases use Semantic Versioning.
- [ ] Changelogs are generated consistently.
- [ ] Release artifacts can be verified.
- [ ] Installation supports explicit versions.
- [ ] Supported platforms and dependencies are documented.
- [ ] Maintenance responsibilities are clear.

**Deliverable:** Reproducible release and maintenance process.

---

# 5. Recommended repository organization

The following is a proposed direction, not an instruction to move every existing file immediately.

```text
powershell-profile/
├── .github/
│   └── workflows/
│
├── docs/
│   ├── architecture/
│   ├── guides/
│   └── reference/
│
├── profile/
│   ├── core/
│   ├── platform/
│   └── integrations/
│
├── scripts/
│   ├── common/
│   └── windows/
│
├── tests/
│   ├── unit/
│   ├── integration/
│   ├── fixtures/
│   └── helpers/
│
├── assets/
│
├── Microsoft.PowerShell_profile.ps1
├── setup.ps1
├── setprofile.ps1
├── structure.md
├── README.md
├── Contributing.md
└── LICENSE
```

Keep the existing structure until the ownership, runtime, and testing contracts are established. Move files only when the new structure provides a clear maintenance benefit.

---

# 6. Priority matrix

| Work item | Priority | Dependency |
|---|---|---|
| Shared ownership contract | P0 | None |
| Safe file transaction operations | P0 | Ownership contract |
| Fix PowerShell 7+ enforcement | P0 | None |
| Protect `setup.ps1` and `setprofile.ps1` | P0 | Ownership contract |
| Protect `Update-Profile` | P0 | Ownership contract |
| Profile startup boundaries | P1 | Runtime contract |
| Platform separation | P1 | Startup boundaries |
| Standard installer contract | P1 | Transaction layer |
| Structured installation reports | P1 | Installer contract |
| Pester test framework | P1 | Core contracts |
| Cross-platform CI | P1 | Test framework |
| Documentation completion | P1 | Stable contracts |
| Command and UX improvements | P2 | Core runtime |
| Release automation | P2 | CI and versioning |

---

# 7. Project completion criteria

The project should be considered to have reached its reliability baseline when:

- [ ] All supported entry points consistently enforce PowerShell 7+.
- [ ] User-owned configuration is protected.
- [ ] Every managed file has an explicit ownership rule.
- [ ] Every managed profile section has validated markers.
- [ ] Installation and update operations are idempotent.
- [ ] Failed operations have a verified recovery strategy.
- [ ] Profile startup performs no installation or network operations.
- [ ] Windows, Linux, and macOS behavior is tested.
- [ ] Optional dependencies do not prevent normal startup.
- [ ] Installation reports accurately describe outcomes.
- [ ] Pester tests and static analysis run in CI.
- [ ] Documentation is complete and passes quality checks.
- [ ] Releases are versioned and verifiable.

---

# 8. Immediate implementation plan

Do not implement all phases at once. Start with the following milestones.

| Milestone | Implementation | Exit condition |
|---|---|---|
| M0.1 | Finalize configuration ownership policy | Ownership states and permissions are documented |
| M0.2 | Implement ownership decision functions | Unit tests pass for every ownership state |
| M0.3 | Implement safe file operations | Staging, validation, replacement, and recovery are tested |
| M0.4 | Integrate ownership into `setprofile.ps1` | Unknown and user-owned profiles are protected |
| M0.5 | Integrate ownership into `setup.ps1` | Initial installation and update behavior are safe |
| M0.6 | Integrate ownership into `Update-Profile` | Profile updates follow the same ownership contract |
| M0.7 | Validate all installer entry points | PowerShell 7+ contract is enforced consistently |

After M0.7, begin Phase 1.

## Final direction

HETFS should remain a modular, cross-platform PowerShell environment with a strong configuration ownership model.

The immediate engineering focus should not be adding more aliases, themes, or integrations. It should be making existing installation and update workflows safe, predictable, testable, and recoverable.

**The first release objective is a trustworthy configuration lifecycle.** Once that foundation is established, improvements to usability, integrations, and distribution can build on it without increasing the risk of damaging user configuration.
