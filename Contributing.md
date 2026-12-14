# Contributing to PowerShell Profile

Thank you for your interest in contributing to **HETFS PowerShell Profile**.

The project provides a modular, maintainable, and reproducible PowerShell environment with configuration integrations for developer tools.

We welcome contributions that improve reliability, usability, documentation, portability, and maintainability.

Contributions may include:

- Bug fixes.
- PowerShell profile improvements.
- Tool configuration integrations.
- Installation and setup improvements.
- Documentation corrections.
- Testing and validation improvements.
- Feature proposals and architectural discussions.

## 1. Project Scope

The repository focuses on three areas.

### PowerShell Profile

A modular PowerShell profile that provides shared shell functionality, platform-aware behavior, and user customization integration.

### Tool Configuration

PowerShell scripts that configure or install supported developer tools and integrate them with the profile.

Current integrations are maintained under `scripts/windows/`.

### Documentation and Governance

Documentation defines project behavior, configuration ownership, installation responsibilities, development practices, and user customization boundaries.

The repository follows a Windows-first approach while maintaining cross-platform awareness where individual features support Linux and macOS.

The former DevTools framework and its data-driven installer architecture are not part of the current project scope.

## 2. Development Requirements

### Required

- PowerShell 7.0 or later.
- Git.
- A supported operating system for the feature being changed.

### Recommended

- Windows 11 for testing Windows-specific integrations.
- PowerShell 7.0 or later on Linux or macOS when changing cross-platform profile functionality.
- GitHub CLI for repository workflows.
- Visual Studio Code or Neovim.
- PSScriptAnalyzer for PowerShell static analysis.

Additional dependencies may be required by individual tool integrations.

Do not assume that a Windows-specific package manager or executable is available on Linux or macOS.

## 3. Development Principles

Contributions must follow these principles.

### Single Responsibility

Each script, function, and module should have a clearly defined responsibility.

Avoid combining unrelated installation, configuration, profile initialization, and verification operations.

### Explicit Dependencies

Document required tools, modules, commands, and platform dependencies.

Do not assume that a dependency is installed simply because it is available on the development machine.

### Safe Configuration Management

Follow the repository's [Configuration Ownership, Safety, and Idempotency Policy](docs/architecture/configuration-ownership.md).

In particular:

- Declare the resources a script manages.
- Never overwrite user-owned configuration without authorization.
- Modify profile content only within designated managed sections.
- Validate marker pairs before modifying managed sections.
- Preserve content outside managed boundaries.
- Avoid unnecessary writes.
- Restrict cleanup to explicitly managed resources.

### Idempotent Execution

Installation and configuration scripts must be safe to execute repeatedly.

Repeated execution must not introduce duplicate profile sections, aliases, functions, or environment initialization.

Scripts must detect existing resources and apply only the changes required to reach the desired state.

### Error Handling

Provide useful error messages and handle expected failures explicitly.

Use `try/catch` where it improves error handling. Do not use broad exception handling to hide failures or report false success.

### User Customization

Keep repository-managed configuration separate from personal customization.

Do not modify `HETFSCustom.ps1` or user-owned profile content.

Provide explicit integration points for user customization instead of taking ownership of personal configuration.

### Backward Compatibility

Avoid breaking existing behavior without a documented reason.

When a change affects commands, aliases, functions, profile paths, configuration formats, or installation behavior, document the impact.

## 4. Repository Structure

The canonical repository layout is maintained in [`STRUCTURE.md`](STRUCTURE.md).

Use that document to identify:

- Root-level files and their responsibilities.
- Architecture documentation locations.
- User and tool guide locations.
- Platform-specific script directories.
- File naming conventions.
- Repository directory ownership boundaries.

Do not maintain a separate copy of the complete repository tree in this guide. Update `STRUCTURE.md` whenever the repository layout changes.

### Directory Responsibilities

| Path | Responsibility |
|---|---|
| Repository root | Main profile, setup entry points, project metadata, and repository-wide configuration. |
| `docs/architecture/` | Architectural decisions, ownership policies, and implementation contracts. |
| `docs/guides/` | User-facing instructions and operational guides. |
| `docs/guides/tools/` | Tool-specific usage and configuration documentation. |
| `scripts/windows/` | Windows-specific tool installation and configuration integrations. |

The main profile and individual integrations may have different platform support. Do not assume that every script under `scripts/windows/` supports Linux or macOS.

Do not introduce a new directory or architectural layer without a clear responsibility and documented need.

### Documentation References

Use these paths consistently throughout the contributing guide.

| Document | Path |
|---|---|
| Repository structure | [`STRUCTURE.md`](STRUCTURE.md) |
| Contribution guide | `Contributing.md` |
| Configuration ownership policy | [`configuration-ownership.md`](docs/architecture/configuration-ownership.md) |
| HETFS custom profile guide | [`HETFScustom.md`](docs/architecture/HETFScustom.md) |
| Setup and installed tools | [`setup-profil-tools.md`](docs/architecture/setup-profil-tools.md) |
| PowerShell tools inventory | [`00-pwsh-profile-tools.md`](docs/guides/tools/00-pwsh-profile-tools.md) |
| bat guide | [`bat-config.md`](docs/guides/tools/bat-config.md) |
| fzf guide | [`fzf-config.md`](docs/guides/tools/fzf-config.md) |

## 5. PowerShell Development Standards

### Runtime Compatibility

- Target PowerShell 7.0 or later.
- Use `#Requires -Version 7.0` in scripts that require this runtime.
- Avoid Windows PowerShell 5.1-only compatibility requirements.
- Use platform-aware variables such as `$IsWindows`, `$IsLinux`, and `$IsMacOS` where appropriate.
- Use `Join-Path` and other PowerShell path APIs instead of hardcoded user directories.

### Script Structure

Configuration and installation scripts should use a consistent structure:

1. Runtime requirements.
2. Script parameters.
3. Strict mode and error preferences.
4. Script metadata and responsibility.
5. Platform and dependency checks.
6. Resource and ownership declarations.
7. Configuration or installation operations.
8. Verification.
9. Completion summary.

Use `[CmdletBinding()]` and `SupportsShouldProcess` for operations that modify or remove resources where applicable.

### Naming

Use descriptive names that communicate responsibility.

Examples:

- `Get-ProfileStatus`
- `Test-ProfileConfiguration`
- `Install-ToolDependency`
- `Set-ToolConfiguration`

Use approved PowerShell naming conventions and avoid unnecessary abbreviations.

### Error Handling

Scripts must:

- Validate required dependencies before using them.
- Detect unsupported operating systems.
- Handle missing files and directories.
- Report failed installation and configuration operations.
- Verify important results.
- Return meaningful exit codes where command-line automation requires them.

Do not suppress errors merely to allow a script to continue.

### Profile Startup

The normal PowerShell profile startup path must remain lightweight.

Profile startup must not:

- Install packages.
- Download configuration files.
- Clone or update repositories.
- Perform automatic network operations.
- Execute destructive maintenance operations.

Installation and configuration must remain explicit operations.

## 6. Configuration Ownership and Safety

All contributions that create, modify, or remove configuration resources must comply with the configuration ownership policy.

Read the [Configuration Ownership, Safety, and Idempotency Policy](docs/architecture/configuration-ownership.md).

New and revised integrations must comply with the policy. Existing integrations should be reviewed and brought into compliance as they are maintained.

The presence of an existing integration does not imply that it has already passed a complete ownership and safety review.

### Ownership Categories

Every managed resource must belong to one of these categories:

| Category | Responsibility |
|---|---|
| Installer-owned | The repository owns the complete configuration file. |
| Installer-managed | The repository owns only a marked section inside a profile. |
| User-owned | The repository must preserve the resource without modification. |

### Profile Modification

When modifying a PowerShell profile:

- Use unique beginning and ending markers.
- Validate existing markers before modification.
- Update only the relevant managed section.
- Preserve content outside the markers.
- Do not create duplicate sections.
- Do not modify `HETFSCustom.ps1`.

### File Replacement

Installer-owned configuration files may be replaced when necessary.

Before replacement:

- Establish ownership.
- Validate the destination.
- Compare current and desired content.
- Skip unchanged files.
- Use safe replacement where practical.

Do not assume ownership based on a conventional configuration path.

### Removal

Removal scripts must follow the same ownership rules as installation scripts.

Never delete user-owned configuration, unrelated profile content, or shared directories merely because they contain repository-managed resources.

## 7. Adding a New Tool Integration

New tool integrations must have a clearly defined responsibility and ownership contract.

Before implementation, establish:

1. What problem the integration solves.
2. Which operating systems it supports.
3. Which dependencies it requires.
4. Which configuration files it manages.
5. Whether it modifies a PowerShell profile.
6. Which profile markers it uses.
7. How it detects an existing installation.
8. How it verifies successful configuration.
9. Whether removal is supported.
10. How it preserves user-owned resources.

### Implementation Requirements

A new integration must:

- Use PowerShell 7.0 or later.
- Validate platform compatibility.
- Detect existing dependencies.
- Avoid unnecessary installations.
- Declare managed resources.
- Follow the ownership policy.
- Avoid duplicate profile configuration.
- Support safe repeated execution.
- Provide meaningful error messages.
- Verify important results.

Do not introduce a centralized installer registry or shared configuration framework solely to support one tool. New architecture must solve a demonstrated repository-wide problem.

### Documentation Requirements

Each significant tool integration should have documentation under:

```text
docs/guides/tools/
```

The guide should describe:

- Purpose.
- Supported platforms.
- Requirements.
- Installation and execution.
- Configuration paths.
- Profile integration.
- Ownership behavior.
- Verification.
- Troubleshooting.
- Removal, if supported.

Update [`00-pwsh-profile-tools.md`](docs/guides/tools/00-pwsh-profile-tools.md) whenever the supported tool list changes.

## 8. Testing and Validation

Test changes before submitting a pull request.

### PowerShell Script Validation

For PowerShell changes:

- Check syntax.
- Review error handling.
- Test platform checks.
- Test missing dependency behavior.
- Test existing configuration behavior.
- Test repeated execution.
- Verify user-owned content remains unchanged.
- Verify managed profile markers.
- Test `-WhatIf` where supported.

### Configuration Safety Tests

Where applicable, test these scenarios:

| Scenario | Expected result |
|---|---|
| Configuration does not exist | Create the managed resource. |
| Configuration is already current | Skip unnecessary writes. |
| Installer-owned configuration differs | Replace the managed configuration. |
| User-owned configuration exists | Preserve it. |
| Managed profile section is missing | Add it once. |
| Managed profile section already exists | Update only its contents when necessary. |
| Markers are malformed or duplicated | Stop without modifying the affected profile. |
| User content exists outside markers | Preserve it. |
| Dependency is missing | Report or install it according to the script's responsibility. |
| Configuration operation fails | Report failure accurately. |

Do not claim a test passed unless it was actually executed.

### Documentation Validation

Documentation changes should be checked for:

- Correct Markdown structure.
- Valid relative links.
- Accurate file paths and commands.
- Consistent terminology.
- Clear headings and descriptions.
- Compliance with repository linting rules.

Run the repository's configured Markdown and Vale checks when available.

## 9. Documentation Standards

Documentation is part of the implementation.

When changing functionality, update the relevant documentation.

Use these guidelines:

- Write clear, direct explanations.
- Use semantic Markdown headings.
- Keep examples consistent with the current implementation.
- Include complete commands where practical.
- Document platform-specific behavior.
- Avoid references to removed scripts or architectures.
- Keep file paths and tool inventories accurate.
- Explain limitations rather than implying unsupported behavior.

Do not document future functionality as if it is already implemented.

## 10. Commit Guidelines

Use clear, descriptive commit messages.

Conventional Commit prefixes are recommended:

| Prefix | Purpose |
|---|---|
| `feat` | Introduces functionality. |
| `fix` | Corrects a defect. |
| `docs` | Changes documentation. |
| `refactor` | Improves internal structure without changing intended behavior. |
| `test` | Adds or updates tests. |
| `build` | Changes build or dependency configuration. |
| `ci` | Changes automation or CI workflows. |
| `chore` | Performs maintenance tasks. |

Examples:

```text
feat: add Ghostscript profile integration
fix: preserve user-owned eza configuration
docs: clarify configuration ownership rules
refactor: simplify profile initialization
test: validate malformed profile markers
```

Keep commits focused. Avoid combining unrelated changes in one commit.

## 11. Pull Request Process

1. Fork the repository.
2. Create a feature branch from `main`.
3. Make the changes.
4. Run relevant validation and tests.
5. Update documentation.
6. Commit your changes.
7. Open a pull request against `main`.

Include the following information in your pull request:

- **Summary:** What changed?
- **Motivation:** Why is the change needed?
- **Implementation:** How does it work?
- **Ownership impact:** Which files or profile sections does it manage?
- **Platform impact:** Which operating systems are affected?
- **Testing:** What did you run, and what were the results?
- **Documentation:** Which documents were updated?

For changes that modify existing configuration behavior, explain how user-owned content is protected.

## 12. Reporting Issues

When reporting a problem, include as much relevant information as possible:

- PowerShell version.
- Operating system and version.
- Script or command executed.
- Expected behavior.
- Actual behavior.
- Complete error message.
- Relevant logs or output.
- Steps to reproduce the problem.

Avoid including passwords, access tokens, private keys, or other sensitive information in issue reports.

Report issues and request features through [GitHub Issues](https://github.com/hetfs/powershell-profile/issues).

## 13. Design Principles

The project follows these engineering principles:

- **Explicit ownership:** Know which resources the repository manages.
- **Safe by default:** Protect user configuration and personal content.
- **Idempotent execution:** Repeated operations should converge on the desired state.
- **Separation of concerns:** Keep installation, configuration, and profile initialization distinct.
- **Cross-platform awareness:** Use platform-appropriate behavior.
- **Minimal dependencies:** Introduce dependencies only when justified.
- **Readable over clever:** Prefer maintainable code over unnecessary abstraction.
- **Documentation as part of implementation:** Keep technical documentation accurate.
- **Verification over assumptions:** Check actual results before reporting success.

## 14. License

By contributing, you agree that your contributions are distributed under the project's existing license.

Review the repository's `LICENSE` file for the applicable terms.

## 15. Thank You

Every contribution helps improve the reliability, usability, and maintainability of this project.

Thank you for sharing your time, knowledge, and experience.

**Happy hacking!**
