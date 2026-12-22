#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/fresh"
CONFIG_FILE="$CONFIG_DIR/config.json"
MASON_BIN="$HOME/.local/share/nvim/mason/bin"
DRY_RUN=0
WITH_LSPS=0
WITH_TOOLCHAINS=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      echo "Usage: ./install.sh [--dry-run] [--with-lsps] [--with-toolchains]"
      echo "Installs Fresh, links ~/.config/fresh/config.json, and validates configuration."
      echo "  -n, --dry-run          Print planned commands without modifying the host."
      echo "      --with-lsps        Install configured LSP servers and formatters for available runtimes."
      echo "      --with-toolchains  Install missing Go, Rust (rustup + rust-analyzer), SDKMAN + Temurin JDK 25, standalone jdtls, and all LSPs/formatters."
      exit 0
      ;;
    -n|--dry-run) DRY_RUN=1 ;;
    --with-lsps) WITH_LSPS=1 ;;
    --with-toolchains)
      WITH_TOOLCHAINS=1
      WITH_LSPS=1
      ;;
    *)
      echo "Unknown option: $1 (use --dry-run, --with-lsps, --with-toolchains, or --help)" >&2
      exit 2
      ;;
  esac
  shift
done

export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/go/bin:/usr/local/bin:$PATH"

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

as_root() {
  if [[ "$(id -u)" -eq 0 ]]; then run "$@"; else run sudo "$@"; fi
}

can_sudo() {
  command -v sudo >/dev/null 2>&1 || [[ "$(id -u)" -eq 0 ]]
}

link_local_bin() {
  local src="$1"
  local name="$2"
  run mkdir -p "$HOME/.local/bin"
  run ln -sfn "$src" "$HOME/.local/bin/$name"
}

reuse_mason_bin() {
  local name="$1"
  if ! command -v "$name" >/dev/null 2>&1 && [[ -x "$MASON_BIN/$name" ]]; then
    link_local_bin "$MASON_BIN/$name" "$name"
    return 0
  fi
  command -v "$name" >/dev/null 2>&1
}

install_deps() {
  local clip=""
  [[ -n "${WAYLAND_DISPLAY:-}" ]] && clip="wl-clipboard"
  [[ -z "$clip" && -n "${DISPLAY:-}" ]] && clip="xclip"

  if command -v apt-get >/dev/null 2>&1; then
    local desired=(git curl tar zip unzip python3)
    [[ -n "$clip" ]] && desired+=("$clip")

    local missing=()
    for pkg in "${desired[@]}"; do
      if ! dpkg -s "$pkg" >/dev/null 2>&1; then
        missing+=("$pkg")
      fi
    done

    if [[ "${#missing[@]}" -gt 0 ]]; then
      as_root apt-get update || true
      as_root apt-get install -y --no-upgrade "${missing[@]}"
    fi
  elif command -v pacman >/dev/null 2>&1; then
    # shellcheck disable=SC2086
    as_root pacman -Sy --needed --noconfirm git curl tar zip unzip python $clip
  elif command -v dnf >/dev/null 2>&1; then
    # shellcheck disable=SC2086
    as_root dnf install -y git curl tar zip unzip python3 $clip
  else
    echo "No supported package manager (apt/pacman/dnf); ensure git, curl, tar, zip, unzip, and python3 are installed." >&2
  fi
}

install_fresh() {
  if command -v fresh >/dev/null 2>&1; then
    echo "Fresh already installed: $(fresh --version | head -n1)"
    return
  fi

  local tmp
  tmp="$(mktemp -d)"
  run curl -fsSL -o "$tmp/install-fresh.sh" "https://raw.githubusercontent.com/sinelaw/fresh/refs/heads/master/scripts/install.sh"
  run sh "$tmp/install-fresh.sh"
  rm -rf "$tmp"
}

install_toolchains() {
  local go_arch
  case "$(uname -m)" in
    x86_64|amd64) go_arch="amd64" ;;
    aarch64|arm64) go_arch="arm64" ;;
    *) echo "Unsupported architecture for toolchains: $(uname -m)" >&2; exit 1 ;;
  esac

  # 1. Go
  if ! command -v go >/dev/null 2>&1; then
    local go_ver="go<latest>"
    if [[ "$DRY_RUN" -eq 0 ]]; then
      go_ver="$(curl -fsSL "https://go.dev/VERSION?m=text" | head -n1)"
    fi
    local tmp
    tmp="$(mktemp -d)"
    local tgz="$tmp/${go_ver}.linux-${go_arch}.tar.gz"
    run curl -fsSL -o "$tgz" "https://go.dev/dl/${go_ver}.linux-${go_arch}.tar.gz"
    if can_sudo; then
      as_root rm -rf /usr/local/go
      as_root tar --no-same-owner -C /usr/local -xzf "$tgz"
      as_root ln -sfn /usr/local/go/bin/go /usr/local/bin/go
      as_root ln -sfn /usr/local/go/bin/gofmt /usr/local/bin/gofmt
    else
      run mkdir -p "$HOME/.local" "$HOME/.local/bin"
      run rm -rf "$HOME/.local/go"
      run tar --no-same-owner -C "$HOME/.local" -xzf "$tgz"
      link_local_bin "$HOME/.local/go/bin/go" "go"
      link_local_bin "$HOME/.local/go/bin/gofmt" "gofmt"
    fi
    rm -rf "$tmp"
  fi

  # 2. Rust + rust-analyzer + clippy + rustfmt
  if ! command -v cargo >/dev/null 2>&1; then
    local tmp
    tmp="$(mktemp -d)"
    run curl --proto '=https' --tlsv1.2 -fsSL -o "$tmp/rustup-init.sh" https://sh.rustup.rs
    run sh "$tmp/rustup-init.sh" -y --component rust-analyzer --component clippy --component rustfmt
    rm -rf "$tmp"
  elif command -v rustup >/dev/null 2>&1; then
    run rustup component add rust-analyzer clippy rustfmt
  fi

  # 3. SDKMAN + Temurin JDK 25 LTS
  if [[ ! -s "$HOME/.sdkman/bin/sdkman-init.sh" ]]; then
    local tmp
    tmp="$(mktemp -d)"
    run curl -fsSL -o "$tmp/sdkman-install.sh" "https://get.sdkman.io"
    run bash "$tmp/sdkman-install.sh"
    rm -rf "$tmp"
  fi

  if [[ ! -x "$HOME/.sdkman/candidates/java/current/bin/java" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '[dry-run] sdk install java <latest-25-tem>\n'
    else
      bash -c '
        set -euo pipefail
        export PAGER=cat
        source "$HOME/.sdkman/bin/sdkman-init.sh"
        ver="$(sdk list java | grep -oE "25\.[0-9.+]+-tem" | head -n1)"
        if [[ -z "$ver" ]]; then
          echo "Unable to resolve a Temurin JDK 25 release from SDKMAN." >&2
          exit 1
        fi
        sdk install java "$ver"
      '
    fi
  fi
}

install_jdtls_wrapper() {
  run mkdir -p "$HOME/.local/bin"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] write wrapper %s\n' "$HOME/.local/bin/jdtls"
    return
  fi
  rm -f "$HOME/.local/bin/jdtls"
  cat >"$HOME/.local/bin/jdtls" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${JAVA_HOME:-}" && -x "$HOME/.sdkman/candidates/java/current/bin/java" ]]; then
  export JAVA_HOME="$HOME/.sdkman/candidates/java/current"
fi

exec "$HOME/.local/opt/jdtls/bin/jdtls" "$@"
EOF
  chmod +x "$HOME/.local/bin/jdtls"
}

install_jdtls() {
  if [[ ! -x "$HOME/.local/opt/jdtls/bin/jdtls" ]]; then
    local ver="1.64.0"
    local tarball="jdt-language-server-<latest>.tar.gz"
    if [[ "$DRY_RUN" -eq 0 ]]; then
      ver="$(curl -fsSL "https://download.eclipse.org/jdtls/milestones/" | grep -oE '1\.[0-9]+\.[0-9]+' | sort -V | tail -n1)"
      tarball="$(curl -fsSL "https://download.eclipse.org/jdtls/milestones/${ver}/latest.txt" | tr -d '\r\n')"
    fi
    local tmp
    tmp="$(mktemp -d)"
    run mkdir -p "$HOME/.local/opt/jdtls"
    run curl -fsSL -o "$tmp/jdtls.tar.gz" "https://download.eclipse.org/jdtls/milestones/${ver}/${tarball}"
    run tar --no-same-owner -xzf "$tmp/jdtls.tar.gz" -C "$HOME/.local/opt/jdtls"
    run chmod +x "$HOME/.local/opt/jdtls/bin/jdtls"
    rm -rf "$tmp"
  fi
  install_jdtls_wrapper
}

install_lsps() {
  # C/C++ LSP + formatter
  if command -v apt-get >/dev/null 2>&1; then
    local c_pkgs=()
    command -v clangd >/dev/null 2>&1 || c_pkgs+=(clangd)
    command -v clang-format >/dev/null 2>&1 || c_pkgs+=(clang-format)
    if [[ "${#c_pkgs[@]}" -gt 0 ]]; then
      as_root apt-get update || true
      as_root apt-get install -y --no-upgrade "${c_pkgs[@]}"
    fi
  elif command -v pacman >/dev/null 2>&1; then
    as_root pacman -Sy --needed --noconfirm clang
  elif command -v dnf >/dev/null 2>&1; then
    as_root dnf install -y clang-tools-extra
  fi

  # Node-based LSPs + Prettier
  if command -v npm >/dev/null 2>&1; then
    local npm_pkgs=()
    command -v typescript-language-server >/dev/null 2>&1 || npm_pkgs+=(typescript-language-server typescript)
    command -v vscode-json-language-server >/dev/null 2>&1 || npm_pkgs+=(vscode-langservers-extracted)
    command -v bash-language-server >/dev/null 2>&1 || npm_pkgs+=(bash-language-server)
    command -v yaml-language-server >/dev/null 2>&1 || npm_pkgs+=(yaml-language-server)
    reuse_mason_bin docker-langserver || npm_pkgs+=(dockerfile-language-server-nodejs)
    command -v prettier >/dev/null 2>&1 || npm_pkgs+=(prettier)
    if [[ "${#npm_pkgs[@]}" -gt 0 ]]; then
      run npm install -g "${npm_pkgs[@]}"
    fi
  else
    echo "npm not found; skipping Node-based LSPs and prettier." >&2
  fi

  # Python LSPs (basedpyright + ruff)
  if command -v uv >/dev/null 2>&1; then
    command -v basedpyright-langserver >/dev/null 2>&1 || run uv tool install basedpyright
    command -v ruff >/dev/null 2>&1 || run uv tool install ruff
  elif command -v pipx >/dev/null 2>&1; then
    command -v basedpyright-langserver >/dev/null 2>&1 || run pipx install basedpyright
    command -v ruff >/dev/null 2>&1 || run pipx install ruff
  else
    echo "Neither uv nor pipx found; skipping basedpyright and ruff." >&2
  fi

  # Go LSP + formatter + shfmt
  if command -v go >/dev/null 2>&1; then
    if ! command -v gopls >/dev/null 2>&1; then
      run go install golang.org/x/tools/gopls@latest
      [[ -x "$HOME/go/bin/gopls" ]] && link_local_bin "$HOME/go/bin/gopls" "gopls"
    fi
    if ! reuse_mason_bin goimports; then
      run go install golang.org/x/tools/cmd/goimports@latest
      [[ -x "$HOME/go/bin/goimports" ]] && link_local_bin "$HOME/go/bin/goimports" "goimports"
    fi
    if ! reuse_mason_bin shfmt; then
      run go install mvdan.cc/sh/v3/cmd/shfmt@latest
      [[ -x "$HOME/go/bin/shfmt" ]] && link_local_bin "$HOME/go/bin/shfmt" "shfmt"
    fi
  fi

  # Rust tools (rust-analyzer, taplo, stylua)
  if command -v rustup >/dev/null 2>&1; then
    command -v rust-analyzer >/dev/null 2>&1 || run rustup component add rust-analyzer
  fi
  if command -v cargo >/dev/null 2>&1; then
    command -v taplo >/dev/null 2>&1 || run cargo install taplo-cli --locked
    if ! reuse_mason_bin stylua; then
      run cargo install stylua --locked
    fi
  fi

  # Markdown + Lua LSPs (reuse Mason binaries when present, else download release)
  if ! reuse_mason_bin marksman; then
    local mm_arch
    case "$(uname -m)" in
      x86_64|amd64) mm_arch="x64" ;;
      aarch64|arm64) mm_arch="arm64" ;;
      *) mm_arch="" ;;
    esac
    if [[ -n "$mm_arch" ]]; then
      run mkdir -p "$HOME/.local/bin"
      run curl -fsSL -o "$HOME/.local/bin/marksman" "https://github.com/artempyanykh/marksman/releases/latest/download/marksman-linux-${mm_arch}"
      run chmod +x "$HOME/.local/bin/marksman"
    fi
  fi

  if ! reuse_mason_bin lua-language-server; then
    echo "lua-language-server not found on PATH or in Mason; install it via your package manager or GitHub releases for Lua LSP." >&2
  fi

  # Java LSP (jdtls) when Java 21+ or SDKMAN Java is present
  if [[ -x "$HOME/.sdkman/candidates/java/current/bin/java" || -x "$HOME/.local/opt/jdtls/bin/jdtls" ]] || command -v javac >/dev/null 2>&1; then
    install_jdtls
  else
    echo "No JDK 21+ or SDKMAN Java detected; pass --with-toolchains to install SDKMAN, Temurin JDK 25, and jdtls." >&2
  fi
}

link_config() {
  run mkdir -p "$CONFIG_DIR"
  if [[ -L "$CONFIG_FILE" && "$(readlink "$CONFIG_FILE")" == "$REPO_DIR/config.json" ]]; then
    echo "Config already linked: $CONFIG_FILE -> $REPO_DIR/config.json"
    return
  fi
  if [[ -e "$CONFIG_FILE" && ! -L "$CONFIG_FILE" ]]; then
    run mv "$CONFIG_FILE" "${CONFIG_FILE}.bak.$(date +%Y%m%d%H%M%S)"
  fi
  run ln -sfn "$REPO_DIR/config.json" "$CONFIG_FILE"
}

verify_config() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] fresh --cmd config show >/dev/null\n'
    return
  fi
  fresh --cmd config show | python3 -c '
import json, shutil, sys
d = json.load(sys.stdin)
missing_lsps = sorted({
    e["command"]
    for entries in d.get("lsp", {}).values()
    for e in entries
    if e.get("auto_start") and not shutil.which(e["command"])
})
missing_fmts = sorted({
    l["formatter"]["command"]
    for l in d.get("languages", {}).values()
    if l.get("format_on_save") and l.get("formatter") and not shutil.which(l["formatter"]["command"])
})
print("Fresh config verified.")
if missing_lsps:
    print("Optional missing LSP binaries (run ./install.sh --with-lsps):", ", ".join(missing_lsps))
if missing_fmts:
    print("Optional missing formatter binaries (run ./install.sh --with-lsps):", ", ".join(missing_fmts))
'
}

install_deps
install_fresh
if [[ "$WITH_TOOLCHAINS" -eq 1 ]]; then
  install_toolchains
fi
if [[ "$WITH_LSPS" -eq 1 ]]; then
  install_lsps
fi
link_config
verify_config

echo "Done. Run 'fresh' and press Ctrl+P to open the Command Palette."
