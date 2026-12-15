
# GitLazy Configuration Management Specification

**Project:** HETFS PowerShell Profile
**Component:** LazyGit configuration integration
**Version:** 1.0.0
**Status:** Proposed
**Minimum PowerShell version:** 7.0
**Supported platforms:** Windows, Linux, macOS

## 1. Purpose

This specification defines how HETFS manages LazyGit configuration while preserving user preferences and respecting LazyGit's native configuration mechanisms.

The implementation must provide:

- A predictable configuration layout.
- Explicit configuration ownership.
- Cross-platform configuration path detection.
- Safe, repeatable installation and removal.
- Catppuccin Mocha theme integration.
- Neovim editor integration.
- Delta diff renderer integration.
- Configuration validation and verification.

HETFS must extend LazyGit rather than replace its configuration system.

## 2. Design principles

1. **Ownership:** HETFS modifies only files it owns.
2. **User preservation:** Existing user configuration must remain untouched.
3. **Native integration:** Use LazyGit's supported configuration and override mechanisms.
4. **Idempotency:** Repeated installation must produce the same result.
5. **Cross-platform consistency:** Maintain equivalent behavior across Windows, Linux, and macOS.
6. **Determinism:** Configuration paths and launcher behavior must be predictable.
7. **Verification:** Report success only after checking the resulting configuration.
8. **No startup side effects:** Shell startup must not install, download, or modify configuration.

## 3. Configuration ownership

HETFS uses the following ownership model.

| File                 | Owner        | Management policy                |
| -------------------- | ------------ | -------------------------------- |
| `config.yml`         | User         | Never overwrite or delete        |
| `hetfs.yml`          | HETFS        | Create, update, validate, remove |
| `.git/lazygit.yml`   | Repository   | Never modify                     |
| `.lazygit.yml`       | User or team | Never modify                     |
| Upstream JSON Schema | LazyGit      | Reference only                   |

### 3.1 User-owned configuration

The standard `config.yml` belongs to the user.

 HETFS must not:

- Replace its contents.
- Append configuration sections.
- Remove existing settings.
- Reformat the file.
- Change its encoding or line endings.
- Delete it during uninstall.

If the file does not exist, HETFS may leave it absent. LazyGit can operate with its defaults.

### 3.2 HETFS-owned configuration

The `hetfs.yml` file belongs exclusively to HETFS.

HETFS may create or replace this file directly.

The installer must not modify any other configuration file to establish ownership.

### 3.3 Repository configuration

Repository-specific configuration remains under the control of the repository owner or user.

HETFS must allow LazyGit to load repository-specific settings through its native mechanisms.

## 4. Configuration directory

HETFS must detect the appropriate configuration directory.

| Platform | Default directory                                             |
| -------- | ------------------------------------------------------------- |
| Windows  | `$env:LOCALAPPDATA\lazygit`                                   |
| Linux    | `$env:XDG_CONFIG_HOME/lazygit`, otherwise `~/.config/lazygit` |
| macOS    | `~/Library/Application Support/lazygit`                       |

### 4.1 Environment overrides

The implementation must account for:

- `CONFIG_DIR`: LazyGit configuration directory override.
- `LG_CONFIG_FILE`: Explicit configuration file override.

When `CONFIG_DIR` is defined, HETFS must resolve its configuration directory consistently with LazyGit.

When `LG_CONFIG_FILE` is defined, the launcher must not silently discard the user's configuration selection.

If the existing override cannot be composed safely with the HETFS configuration, the launcher must report the conflict and provide an actionable error.

### 4.2 Directory creation

The configuration directory may be created during explicit installation.

It must not be created during:

- PowerShell profile startup.
- Importing the configuration module.
- Checking whether LazyGit is available.
- Running read-only status commands.

## 5. Configuration layering

The intended configuration layout is:

```text
lazygit/
├── config.yml
└── hetfs.yml
```

The `lg` launcher must combine the user configuration and HETFS configuration using LazyGit's supported `--use-config-file` mechanism.

Conceptually:

```powershell
lazygit --use-config-file="$userConfig,$hetfsConfig"
```

The exact merge order and precedence must be verified against the supported LazyGit release before implementation.

HETFS must not implement its own YAML merger.

LazyGit remains responsible for:

- Configuration parsing.
- Configuration merging.
- Default values.
- Repository-specific configuration.
- Configuration validation performed by the application.

## 6. HETFS configuration requirements

The initial `hetfs.yml` must remain minimal and contain only intentional overrides.

### 6.1 Theme

- Use Catppuccin Mocha.
- Define supported LazyGit theme attributes.
- Avoid unsupported or undocumented configuration keys.
- Preserve terminal compatibility.

### 6.2 Editor

- Use Neovim as the preferred editor.
- Respect the user's editor environment where appropriate.
- Use LazyGit's native editor integration.
- Avoid introducing a separate editor-launching framework.

### 6.3 Diff renderer

- Integrate Delta through LazyGit's `git.diffRenderers` configuration.
- Use the standalone HETFS Delta configuration as the reference for renderer behavior.
- Avoid duplicating Delta installation or configuration logic.
- Ensure diff output remains compatible with LazyGit's terminal rendering.

### 6.4 Git behavior

Review potentially disruptive automatic behavior before changing defaults.

The configuration must not silently introduce:

- Automatic force pushes.
- Automatic destructive operations.
- Automatic branch deletion.
- Unapproved commit signing changes.
- Unexpected Git hook bypasses.

### 6.5 Keybindings

Preserve LazyGit's upstream defaults unless a documented HETFS workflow requires a specific override.

### 6.6 Custom commands

Custom commands must:

- Have a documented purpose.
- Avoid duplicating native LazyGit functionality.
- Use explicit command arguments.
- Avoid destructive behavior without confirmation.
- Work across supported operating systems where practical.

## 7. Launcher contract

HETFS must expose an `lg` command.

The launcher must:

1. Resolve the LazyGit executable.
2. Resolve the user configuration.
3. Resolve the HETFS configuration.
4. Check that the HETFS configuration exists.
5. Compose the configuration arguments.
6. Invoke LazyGit.
7. Preserve the application's exit code.
8. Avoid modifying user-owned configuration.

The launcher must not:

- Install LazyGit.
- Download configuration files.
- Update LazyGit.
- Modify Git settings.
- Modify repository configuration.
- Create configuration directories during normal startup.

Direct invocation of `lazygit` must continue to work independently of the HETFS launcher.

## 8. Validation and verification

The implementation must verify:

- LazyGit is available.
- The expected configuration directory is resolved.
- `hetfs.yml` exists after installation.
- The generated YAML is syntactically valid.
- The configuration is compatible with the targeted LazyGit release.
- The launcher can resolve both configuration files.
- User-owned files remain unchanged.

The upstream JSON Schema should be used where practical.

A successful file write alone must not be reported as a successful installation.

## 9. Installation behavior

The installation process must:

1. Confirm PowerShell 7.0 or later.
2. Identify the operating system.
3. Resolve the LazyGit configuration directory.
4. Check the LazyGit executable.
5. Create the configuration directory if necessary.
6. Generate the HETFS configuration.
7. Validate the generated configuration.
8. Write the HETFS-owned file safely.
9. Verify the final configuration.
10. Report the installation result.

Installation must not automatically install LazyGit, Neovim, or Delta. Their availability is a separate concern handled by their respective setup components.

## 10. Update behavior

Updates must:

- Replace only `hetfs.yml`.
- Preserve `config.yml`.
- Validate the replacement before reporting success.
- Avoid unnecessary writes when the generated content is unchanged.
- Use atomic replacement where supported.
- Report failures clearly.

The installer must not silently repair malformed user-owned configuration.

## 11. Removal behavior

Removal must delete only the HETFS-owned `hetfs.yml` file.

It must preserve:

- `config.yml`.
- Repository-specific configuration.
- Parent-directory configuration.
- Other LazyGit data.
- User-defined launcher commands.

If `hetfs.yml` is missing, removal must complete safely without treating the condition as a failure.

The `lg` launcher integration must be removed only through its explicitly defined ownership mechanism.

## 12. Error handling

The implementation must distinguish:

- LazyGit not installed.
- Unsupported PowerShell version.
- Unsupported platform.
- Configuration directory unavailable.
- Invalid YAML.
- Missing HETFS configuration.
- Existing user override conflict.
- File write failure.
- Configuration verification failure.

Errors must include enough information to identify the failed operation and recommended corrective action.

The implementation must never report success when the final state is unknown.

## 13. Acceptance tests

The implementation is acceptable when all the following tests pass.

### Configuration ownership

- [ ] Existing `config.yml` remains byte-for-byte unchanged.
- [ ] Missing `config.yml` does not prevent installation.
- [ ] Existing repository configuration remains unchanged.
- [ ] Only `hetfs.yml` is managed by the configuration installer.
- [ ] Removal does not delete user-owned files.

### Idempotency

- [ ] First installation creates `hetfs.yml`.
- [ ] Second installation produces no unnecessary changes.
- [ ] Repeated updates produce deterministic content.
- [ ] Repeated removal is safe.

### Validation

- [ ] Generated YAML parses successfully.
- [ ] Unsupported configuration values are rejected.
- [ ] Invalid generated configuration is not reported as successful.
- [ ] LazyGit configuration loading is verified.

### Launcher

- [ ] `lg` resolves the correct executable.
- [ ] Both configuration files are passed correctly.
- [ ] Existing user overrides are handled explicitly.
- [ ] LazyGit's exit code is preserved.
- [ ] Direct `lazygit` invocation remains unaffected.

### Platform coverage

- [ ] Windows.
- [ ] Linux.
- [ ] macOS.

## 14. Implementation boundaries

The following responsibilities remain outside `lazygit-config.ps1`:

| Responsibility                         | Component          |
| -------------------------------------- | ------------------ |
| LazyGit package installation           | Package setup      |
| Neovim installation                    | Neovim setup       |
| Delta installation                     | Delta setup        |
| Delta configuration                    | `delta-config.ps1` |
| Git configuration                      | `git-config.ps1`   |
| PowerShell startup integration         | Profile loader     |
| User-specific PowerShell customization | User profile       |

This separation prevents duplicate configuration ownership and keeps each installer independently maintainable.

## 15. Implementation milestones

1. Finalize the configuration contract.
2. Define the initial `hetfs.yml`.
3. Verify LazyGit configuration merge behavior.
4. Implement `lazygit-config.ps1`.
5. Implement or integrate the `lg` launcher.
6. Add validation and automated tests.
7. Verify Windows, Linux, and macOS behavior.
8. Document installation, update, verification, and removal.

## 16. Upstream references

- LazyGit repository: [https://github.com/jesseduffield/lazygit](https://github.com/jesseduffield/lazygit)
- Configuration documentation: [https://github.com/jesseduffield/lazygit/blob/master/docs/Config.md](https://github.com/jesseduffield/lazygit/blob/master/docs/Config.md)
- Configuration schema: [https://github.com/jesseduffield/lazygit/blob/master/schema/config.json](https://github.com/jesseduffield/lazygit/blob/master/schema/config.json)
- Custom commands: [https://github.com/jesseduffield/lazygit/blob/master/docs/Custom_Command_Keybindings.md](https://github.com/jesseduffield/lazygit/blob/master/docs/Custom_Command_Keybindings.md)

---

**Final design decision:** HETFS owns `hetfs.yml`, users own `config.yml`, and LazyGit owns configuration interpretation and merging.
