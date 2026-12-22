# Installation Instructions

Run `./install.sh` from this repository root to install Fresh, link `~/.config/fresh/config.json`, and verify that Fresh loads the configuration on Linux.

## Quick Install

Goal: `fresh --cmd config show` exits `0` with `~/.config/fresh/config.json` linked to this repository and all chosen LSP and formatter binaries resolvable on `$PATH`.

1. **Preview planned actions (optional):** Run `./install.sh --dry-run` to print the commands before modifying the host.
2. **Execute the installer:** Run `./install.sh` for the base editor and config link, `./install.sh --with-lsps` to also install LSPs and formatters for runtimes already on the host, or `./install.sh --with-toolchains` for the full setup including Go, Rust, SDKMAN with Temurin JDK 25, standalone Eclipse `jdtls`, and all LSPs and formatters.
   - Installs missing base dependencies (`git`, `curl`, `tar`, `zip`, `unzip`, `python3`, and `wl-clipboard` on Wayland or `xclip` on X11) via `apt` (`--no-upgrade`), `pacman`, or `dnf`.
   - Installs Fresh via the official `sinelaw/fresh` Linux install script when `fresh` is absent, keeping an existing `fresh` binary untouched.
   - When `--with-toolchains` is set, installs Go, Rust (`rustup` with `rust-analyzer`, `clippy`, and `rustfmt`), SDKMAN, and the latest Temurin JDK 25 release (`25.*-tem`).
   - When `--with-lsps` or `--with-toolchains` is set, installs `clangd` and `clang-format`, Node-based LSPs and `prettier` via `npm`, `basedpyright` and `ruff` via `uv` or `pipx`, `gopls`, `goimports`, and `shfmt` via `go`, `taplo-cli` and `stylua` via `cargo`, `marksman`, and standalone Eclipse `jdtls` under `~/.local/opt/jdtls` with a portable `~/.local/bin/jdtls` launcher. Existing Neovim Mason binaries under `~/.local/share/nvim/mason/bin` are reused via symlinks when present.
   - Backs up any existing non-symlink `~/.config/fresh/config.json` to `~/.config/fresh/config.json.bak.<timestamp>` and symlinks `~/.config/fresh/config.json` to this repository's [config.json](config.json).
   - Runs `fresh --cmd config show` and reports any configured LSP or formatter binary still absent from `$PATH`.
3. **Reload running sessions:** Restart any running Fresh session (or run `fresh --cmd daemon kill orchestrator` and reopen Fresh) so the daemon loads the updated configuration.

## Java And SDKMAN Launcher

Current Eclipse `jdtls` milestones require Java 21+ (and Java 25 for latest milestones) to run the language server, even when projects target older Java versions. `./install.sh` writes a wrapper at `~/.local/bin/jdtls` that sets `JAVA_HOME` to `$HOME/.sdkman/candidates/java/current` when `JAVA_HOME` is unset and executes `$HOME/.local/opt/jdtls/bin/jdtls`, keeping [config.json](config.json) free of user-specific paths.

After installing SDKMAN on a fresh shell, run `source "$HOME/.sdkman/bin/sdkman-init.sh"` or open a new terminal to use `sdk` interactively.

## ChromeOS Terminal Nerd Font Setup

ChromeOS Terminal (`hterm`) runs on the ChromeOS host and reads fonts from its own preferences rather than Linux `~/.local/share/fonts/`. Configure **JetBrainsMono Nerd Font** once so Fresh renders file explorer, tab, and diagnostic icons cleanly (`editor.nerd_font_icons: true`):

1. Open a Linux tab in ChromeOS Terminal and press `Ctrl+Shift+J` to open DevTools Console.
2. Paste and run both commands:

```javascript
term_.prefs_.set('user-css', 'https://cdn.jsdelivr.net/gh/mshaugh/nerdfont-webfonts@master/build/jetbrainsmono-nf.css');
term_.prefs_.set('font-family', '"JetBrainsMono NF", monospace');
```

3. Open a new terminal tab and verify glyphs with `printf 'Folder: \uf07b  Git: \ue0a0  Rust: \ue7a8\n'`.

Alternatively, open `chrome-untrusted://terminal/html/nassh_preferences_editor.html` in Chrome and set **Custom CSS (URI)** and **Text font family** to those same values.

## Host Runtime Requirements

Running `./install.sh` without `--with-lsps` links [config.json](config.json) immediately; Fresh starts cleanly when optional LSP binaries are absent and activates each server once its binary appears on `$PATH`.

- **Node.js and npm:** Required for `typescript-language-server`, `vscode-langservers-extracted` (HTML, CSS, JSON, JSONC), `bash-language-server`, `yaml-language-server`, `dockerfile-language-server-nodejs`, and `prettier`.
- **Python (`uv` or `pipx`):** Required for `basedpyright-langserver` and `ruff`.
- **Go:** Required for `gopls`, `goimports`, and `shfmt`.
- **Rust (`rustup` and `cargo`):** Required for `rust-analyzer`, `rustfmt`, `clippy`, `taplo`, and `stylua`.
- **Java (SDKMAN Temurin JDK 25):** Required for standalone Eclipse `jdtls`.
- **Lua (`lua-language-server`):** Reused automatically from `~/.local/share/nvim/mason/bin` when present; install from your package manager or upstream releases on hosts without Mason.
