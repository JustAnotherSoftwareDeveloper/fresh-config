# fresh-config

Linux configuration and installer for the [Fresh](https://getfresh.dev) terminal editor, tuned for reviewing and editing code alongside external LLM agents (OpenCode, Antigravity, Codex) in generic terminals including ChromeOS Terminal.

## Setup

Run `./install.sh` from this repository root to install Fresh, symlink `~/.config/fresh/config.json` to [config.json](config.json), and verify that Fresh loads the configuration cleanly. Pass `./install.sh --with-lsps` to install configured LSP servers and formatters for existing runtimes, or `./install.sh --with-toolchains` to also install Go, Rust, SDKMAN with Temurin JDK 25, standalone Eclipse `jdtls`, and all LSPs and formatters. See [INSTALLATION_INSTRUCTIONS.md](INSTALLATION_INSTRUCTIONS.md) for flags, ChromeOS Terminal Nerd Font setup, and host tool requirements.

Repository invariants and maintenance rules for coding agents live in [AGENTS.md](AGENTS.md).

## Controls And Behavior

Fresh runs with the `vscode` keybinding map, `builtin://solarized-dark` theme, Nerd Font icons, and animations disabled for crisp rendering in ChromeOS Terminal.

- **Command Palette (`Ctrl+P`):** Opens the searchable command menu for navigation, LSP actions, settings, and git commands.
- **Save And Format (`Ctrl+S`):** Saves the active buffer, trims trailing whitespace, ensures a final newline, and runs the configured formatter for that language.
- **LSP Diagnostics And Hints:** Starts matching language servers automatically on file open, renders inline diagnostic text, enables full LSP semantic highlighting, shows inlay hints, and opens hover popups after `250ms`.
- **Autocomplete:** Pops up automatically after `100ms` (`Ctrl+Space` triggers completion on demand).
- **Code Review Layout:** Uses absolute line numbers, disables line wrap globally while keeping wrap enabled for Markdown, shows a horizontal scrollbar, sets `6` lines of scroll context, draws active indentation guides, and displays column rulers at `88` and `120`.
- **File Explorer And Browser:** Shows dotfiles while respecting `.gitignore`, auto-reveals the active buffer in the sidebar, and highlights git status on filenames.
- **External Agent Sync:** Polls open buffers every `2s` for external edits on disk, keeps `hot_exit` and recovery active, disables periodic auto-save so mid-line edits stay intact, closes exited terminal panes automatically, and enables OSC 52 plus system clipboard support.
- **Startup Plugins:** Opens the Dashboard (`Imperial` weather units) on startup, disables the separate Welcome Screen, and keeps the Orchestrator dock closed until opened manually (`auto_open_dock: "never"`).

## Languages And Tooling

All configured servers in [config.json](config.json) set `auto_start: true`.

- **Python:** `basedpyright-langserver` for type checking plus `ruff server` for linting and code actions, formatted on save with `ruff format`.
- **Rust:** `rust-analyzer` configured with `check.command = "clippy"` and process limits disabled, formatted on save with `rustfmt --edition 2024`.
- **Go:** `gopls` with `staticcheck` and all inlay hints enabled, `4`-column visual tabs (`use_tabs: true`), formatted on save with `goimports`.
- **TypeScript And JavaScript:** `typescript-language-server` with parameter, return-type, and property inlay hints, `2`-space tabs, formatted on save with `prettier`.
- **Java:** Standalone Eclipse `jdtls` launched via `~/.local/bin/jdtls` using SDKMAN Temurin JDK 25 (`JAVA_HOME`), with process limits disabled.
- **C And C++:** `clangd`, formatted on save with `clang-format`.
- **HTML, CSS, JSON, JSONC, And YAML:** `vscode-html-language-server`, `vscode-css-language-server`, `vscode-json-language-server`, and `yaml-language-server`, `2`-space tabs, formatted on save with `prettier`.
- **Bash:** `bash-language-server`, `2`-space tabs, formatted on save with `shfmt -i 2`.
- **TOML:** `taplo` for LSP and `taplo format -` on save.
- **Lua:** `lua-language-server`, `2`-space tabs, formatted on save with `stylua`.
- **Markdown:** `marksman` LSP, `2`-space tabs, and buffer-local line wrap enabled.
- **Dockerfile:** `docker-langserver` (`--stdio`).

## Extending

Edit [config.json](config.json) directly or use Fresh's Settings UI (`Ctrl+P` -> `Settings`, saving to the **User** layer). Run `fresh --cmd config show >/dev/null` after editing to confirm Fresh accepts the JSON schema without errors.

## License

Licensed under the [MIT License](LICENSE).
