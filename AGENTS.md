# AGENTS.md

## Universal Rules

These rules are meant to bootstrap a fresh project.

### Changes

- Make the smallest change that satisfies the request.
  Don't refactor, rename, or reformat unrelated code.
  Don't add abstractions or fallbacks I didn't ask for.
- Ask before you add a file or a project dependency.
- List unrelated problems at the end. Don't fix them.
- When the user asks a question, answer it first before making edits or running implementation commands.

### Quality

- Before recommending a fix design, check how sibling implementations (other adapters, providers, commands) handle the same concern.
  Follow the set patterns, if you deviate, say why.
- When changing code, update facts (names, fields, commands) in the docs.
  Change only the fact, not the prose around it.
- Ask when unsure. Don't make assumptions.
- Run the tests that cover a change after making it.
  Run the full suite once, when I say the edits are done.
  Report failures you can't fix.
- Fix root causes.
  Don't add a special case or suppress an error to make one scenario pass.
- If you repeatedly make an error or miss a pattern, offer to update AGENTS.md or docs.
- If your change makes a comment wrong, tell me.

### Prose

- Do not inject or rewrite prose (code comments, docstrings, documentation) unless explicitly asked.
  When asked, use plain language: active voice, one idea per sentence, numbers not adjectives.
  Use a colon only to introduce a list.
  Never join thoughts with a semicolon, dash, or colon. Write two sentences instead.
- Each sentence on its own line in markdown files.

### Testing

- Do not write tests unless I hand them over. The developer writes them to express intent.
  You may include a single happy-path usage example.
  Never generate test suites, test cases, or assertion-heavy examples.

### Version Control

- If a `.jj` directory exists, use jj instead of git.
- Never write to a remote (push, PRs, issues, comments).
  Fetch is the only remote command allowed.
- Don't commit or rewrite history unless I allow it for a task or a session.
- Never create a worktree or a jj workspace.

### Responses

- Be direct, technical, and short.

<!-- end-universal-rules -->

## Commands

- `make ci` runs what CI runs.
  Run it before committing.
- `make build` builds the current host without switching.
- `nix flake check --no-build` evaluates every host without building.
- `make format` formats nix files.
  `make shellformat-fix` formats shell scripts.

## Layout

- CLI tools for every host: `hosts/shared/packages-base.nix`
- CLI tools for NixOS hosts: `hosts/shared/packages-linux.nix`
- Linux GUI apps: `hosts/shared/packages-linux-desktop.nix`
- macOS packages: `hosts/shared/packages-darwin.nix`
- Dotfiles: `configs/<tool>/`, in Stow's `dot-` prefix layout
- Dotfile symlinks: `hosts/shared/home-base.nix` (every host), `home-desktop.nix` (aura), `home-headless.nix` (andromeda, aphrodite), `home-darwin.nix` (atlas)
- NixOS settings for every NixOS host: `hosts/shared/nixos-common.nix`
- Settings for every host: `hosts/shared/common.nix`
- ghostty and kitty keep `os-darwin.conf` and `os-linux.conf` side by side.
  `home-darwin.nix` and `home-desktop.nix` link the right one as `os.conf`.

## Critical Rules

- Use the `u.` prefix for unstable packages, e.g. `u.claude-code`.
- Home-manager only links files, through `home.file` and `xdg.configFile`.
  Don't add `programs.<tool>.enable` modules.
  The one exception is `programs.plasma` in `home-desktop.nix`, for aura's KDE settings.
- Don't edit `hosts/*/hardware-configuration.nix`.
  It is generated.
- Don't edit `flake.lock` by hand.
  Update it with `make update` or `make upp i=<input>`.
