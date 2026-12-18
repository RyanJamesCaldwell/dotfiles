#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/RyanJamesCaldwell/dotfiles.git"
CHEZMOI_SOURCE_DIR="${HOME}/.local/share/chezmoi"
if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
else
  # Piped into `bash -c`, so there is no script path to resolve.
  SCRIPT_DIR="$PWD"
fi
LOCAL_BIN="${HOME}/.local/bin"
BREWFILE=""
OS_FAMILY=""
LINUX_PKG_MANAGER=""
SUDO=""
MINIMAL="${DOTFILES_MINIMAL:-0}"

PARALLEL_PIDS=()
PARALLEL_NAMES=()
PARALLEL_REQUIRED=()

if [[ -f "${SCRIPT_DIR}/Brewfile" ]]; then
  BREWFILE="${SCRIPT_DIR}/Brewfile"
elif [[ -f "${CHEZMOI_SOURCE_DIR}/Brewfile" ]]; then
  BREWFILE="${CHEZMOI_SOURCE_DIR}/Brewfile"
fi

log() {
  printf "\033[1;34m[install]\033[0m %s\n" "$*"
}

warn() {
  printf "\033[1;33m[warn]\033[0m %s\n" "$*"
}

run() {
  log "→ $*"
  "$@"
}

# Optional step: log a warning instead of aborting the whole bootstrap. The
# subshell keeps `errexit` active inside the callee; bash would otherwise
# disable it for the whole call because `if !` is a condition context.
try_run() {
  log "→ $*"
  local rc=0
  set +e
  (
    set -e
    "$@"
  )
  rc=$?
  set -e
  if [[ $rc -ne 0 ]]; then
    warn "Optional step failed: $*"
  fi
  return 0
}

spawn_job() {
  local required="$1" name="$2"
  shift 2
  (
    set -e
    "$@"
  ) &
  PARALLEL_PIDS+=("$!")
  PARALLEL_NAMES+=("$name")
  PARALLEL_REQUIRED+=("$required")
}

wait_for_jobs() {
  (( ${#PARALLEL_PIDS[@]} == 0 )) && return 0
  local i rc failed=0
  for i in "${!PARALLEL_PIDS[@]}"; do
    rc=0
    wait "${PARALLEL_PIDS[$i]}" || rc=$?
    if [[ $rc -ne 0 ]]; then
      if [[ "${PARALLEL_REQUIRED[$i]}" == "1" ]]; then
        warn "Required step failed: ${PARALLEL_NAMES[$i]}"
        failed=1
      else
        warn "Optional step failed: ${PARALLEL_NAMES[$i]}"
      fi
    fi
  done
  PARALLEL_PIDS=()
  PARALLEL_NAMES=()
  PARALLEL_REQUIRED=()
  return "$failed"
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

curl_fast() {
  curl -fsSL --connect-timeout 15 --retry 2 --retry-delay 1 "$@"
}

# Install a single binary via same-filesystem atomic rename so concurrent or
# interrupted runs never leave a partially written executable.
atomic_install_bin() {
  local src="$1" bin_name="$2"
  mkdir -p "$LOCAL_BIN" || return 1
  local stage="${LOCAL_BIN}/.${bin_name}.$$.${RANDOM}.tmp"
  cp "$src" "$stage" || { rm -f "$stage"; return 1; }
  chmod 0755 "$stage" || { rm -f "$stage"; return 1; }
  mv -f "$stage" "${LOCAL_BIN}/${bin_name}" || { rm -f "$stage"; return 1; }
}

version_at_least() {
  local version="$1" required_major="$2" required_minor="$3" required_patch="$4"
  local major minor patch
  IFS=. read -r major minor patch <<< "$version"
  [[ "$major" =~ ^[0-9]+$ && "$minor" =~ ^[0-9]+$ && "$patch" =~ ^[0-9]+$ ]] || return 1
  ((major > required_major ||
    (major == required_major && minor > required_minor) ||
    (major == required_major && minor == required_minor && patch >= required_patch)))
}

is_minimal() {
  [[ "$MINIMAL" == "1" ]]
}

is_wsl() {
  [[ -n "${WSL_DISTRO_NAME:-}" || -n "${WSL_INTEROP:-}" ]]
}

is_local_dotfiles_checkout() {
  [[ -e "${SCRIPT_DIR}/.git" && -f "${SCRIPT_DIR}/dot_zshrc.tmpl" ]]
}

usage() {
  cat <<'USAGE'
Usage: install.sh [--minimal] [--help]

  --minimal   Install only the packages needed for the shell, editor, and
              chezmoi-managed configuration. Skips GUI apps, fonts, language
              runtime managers, and heavy services. Also settable via
              DOTFILES_MINIMAL=1, which is the reliable way to pass it when
              bootstrapping with `bash -c "$(curl ...)"`.
  --help      Show this message.

Supported platforms: macOS (Homebrew) and Debian/Ubuntu Linux (apt).
USAGE
}

detect_os() {
  case "$(uname -s)" in
    Darwin) OS_FAMILY="darwin" ;;
    Linux) OS_FAMILY="linux" ;;
    *)
      warn "Unsupported operating system: $(uname -s)"
      return 1
      ;;
  esac
}

# ---------------------------------------------------------------------------
# macOS
# ---------------------------------------------------------------------------

MACOS_MINIMAL_FORMULAE=(
  bat
  chezmoi
  curl
  eza
  fd
  fzf
  gh
  git
  git-delta
  jq
  lazygit
  neovim
  ripgrep
  starship
  terminal-notifier
  tree-sitter-cli
  zoxide
  zsh-autosuggestions
  zsh-syntax-highlighting
)

MACOS_EXTRA_FORMULAE=(
  starship
  pnpm
  nvm
)

ensure_command_line_tools() {
  if command_exists xcode-select && ! xcode-select -p >/dev/null 2>&1; then
    log "Installing Xcode Command Line Tools (interactive prompt expected)..."
    xcode-select --install || warn "Re-run the script after the tools finish installing."
    while ! xcode-select -p >/dev/null 2>&1; do
      sleep 10
    done
  fi
}

ensure_homebrew() {
  if ! command_exists brew; then
    log "Installing Homebrew..."
    NONINTERACTIVE=1 /bin/bash -c "$(curl_fast https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [[ -x /opt/homebrew/bin/brew ]]; then
      export PATH="/opt/homebrew/bin:${PATH}"
    elif [[ -x /usr/local/bin/brew ]]; then
      export PATH="/usr/local/bin:${PATH}"
    fi
  fi
}

brew_prefix() {
  if [[ -n "${HOMEBREW_PREFIX:-}" && -d "${HOMEBREW_PREFIX}/Cellar" ]]; then
    printf '%s\n' "$HOMEBREW_PREFIX"
  elif [[ -d /opt/homebrew/Cellar ]]; then
    printf '/opt/homebrew\n'
  elif [[ -d /usr/local/Cellar ]]; then
    printf '/usr/local\n'
  elif command_exists brew; then
    brew --prefix 2>/dev/null || true
  fi
}

brew_formula_installed() {
  local prefix="$1" name="${2##*/}"
  [[ -n "$prefix" && ( -d "${prefix}/Cellar/${name}" || -d "${prefix}/opt/${name}" ) ]]
}

ensure_brew_source_repo() {
  if [[ -z "$BREWFILE" && ! -d "$CHEZMOI_SOURCE_DIR" ]] && command_exists git; then
    log "Cloning dotfiles repository for Brewfile..."
    mkdir -p "$(dirname "$CHEZMOI_SOURCE_DIR")"
    local tmp_repo
    tmp_repo="$(mktemp -d "$(dirname "$CHEZMOI_SOURCE_DIR")/.chezmoi.XXXXXX")"
    if git clone --depth=1 --single-branch --quiet "$REPO_URL" "$tmp_repo"; then
      mv "$tmp_repo" "$CHEZMOI_SOURCE_DIR"
      if [[ -f "${CHEZMOI_SOURCE_DIR}/Brewfile" ]]; then
        BREWFILE="${CHEZMOI_SOURCE_DIR}/Brewfile"
      fi
    else
      rm -rf "$tmp_repo"
    fi
  fi
}

ensure_fzf_shell_bindings() {
  [[ -f "${HOME}/.fzf.zsh" ]] && return 0
  local prefix fzf_prefix
  prefix="$(brew_prefix)"
  if [[ -n "$prefix" && -x "${prefix}/opt/fzf/install" ]]; then
    fzf_prefix="${prefix}/opt/fzf"
  else
    fzf_prefix="$(brew --prefix fzf 2>/dev/null || true)"
  fi
  if [[ -n "$fzf_prefix" && -x "${fzf_prefix}/install" ]]; then
    RUNZSH=no "${fzf_prefix}/install" --key-bindings --completion --no-update-rc >/dev/null
  fi
}

install_macos_packages() {
  export HOMEBREW_NO_AUTO_UPDATE=1
  export HOMEBREW_NO_ENV_HINTS=1
  export HOMEBREW_NO_INSTALL_CLEANUP=1
  export HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1

  ensure_command_line_tools
  ensure_homebrew

  if [[ ! -f "${HOME}/.oh-my-zsh/oh-my-zsh.sh" ]] && command_exists git; then
    spawn_job 1 "oh-my-zsh" ensure_oh_my_zsh
  fi

  local prefix
  prefix="$(brew_prefix)"

  if is_minimal; then
    local -a missing_minimal=()
    local formula
    for formula in "${MACOS_MINIMAL_FORMULAE[@]}"; do
      brew_formula_installed "$prefix" "$formula" || missing_minimal+=("$formula")
    done
    if (( ${#missing_minimal[@]} > 0 )); then
      run brew install "${missing_minimal[@]}"
    fi
    ensure_fzf_shell_bindings
    wait_for_jobs
    return 0
  fi

  ensure_brew_source_repo

  if [[ -n "$BREWFILE" ]]; then
    run brew bundle install --no-upgrade --file "$BREWFILE"
  else
    warn "No Brewfile found; skipping brew bundle step."
  fi

  local -a missing_extra=()
  local formula
  for formula in "${MACOS_EXTRA_FORMULAE[@]}"; do
    brew_formula_installed "$prefix" "$formula" || missing_extra+=("$formula")
  done
  if (( ${#missing_extra[@]} > 0 )); then
    run brew install "${missing_extra[@]}"
  fi

  ensure_fzf_shell_bindings
  wait_for_jobs
}

# ---------------------------------------------------------------------------
# Linux (Debian/Ubuntu)
#
# Parity with the Brewfile. Anything listed as "unavailable" simply is not
# installed on Linux; the shell/editor configuration degrades gracefully.
#
#   Brewfile entry          Linux equivalent
#   ----------------------  ---------------------------------------------
#   asdf                    GitHub release binary (extras)
#   azure-cli               unavailable by default (extras, Microsoft apt repo)
#   bat                     apt `bat` (binary is batcat, shimmed to bat)
#   btop                    apt `btop` (extras)
#   chafa                   apt `chafa` (extras)
#   chezmoi                 GitHub release binary (fallback: get.chezmoi.io)
#   coreutils               built in
#   curl                    apt `curl`
#   eza                     GitHub release binary
#   fd                      apt `fd-find` (binary is fdfind, shimmed to fd)
#   fzf                     apt `fzf`, upgraded from GitHub when too old
#   gh                      GitHub release binary
#   git                     apt `git`
#   git-delta               GitHub release binary
#   glow                    GitHub release binary (extras)
#   imagemagick             apt `imagemagick` (extras)
#   jq                      apt `jq`
#   lazygit                 GitHub release binary
#   lua / luarocks          apt `lua5.4` / `luarocks` (extras)
#   neovim                  GitHub release tarball (apt is usually too old)
#   nginx                   apt `nginx` (extras)
#   openapi-generator       unavailable (needs a JVM; install manually)
#   postgresql@14           apt `postgresql` (16 on Ubuntu 24.04, extras)
#   python@3.x              apt `python3` (extras)
#   ripgrep                 apt `ripgrep`
#   terminal-notifier       apt `libnotify-bin` (notify-send)
#   tree-sitter-cli         GitHub release binary
#   zrok                    unavailable by default (extras, openziti repo)
#   zsh-autosuggestions     apt `zsh-autosuggestions`
#   zsh-syntax-highlighting apt `zsh-syntax-highlighting`
#   bun                     GitHub release binary (extras)
#   stripe-cli              unavailable by default (extras)
#   zoxide                  official installer
#   1password               unavailable (macOS only)
#   1password-cli           unavailable by default (extras, 1Password repo)
#   boring-notch            unavailable (macOS only)
#   chatgpt                 unavailable (macOS only)
#   codex                   unavailable (install manually)
#   copilot-cli             unavailable (install manually)
#   font-jetbrains-mono     Nerd Fonts release zip (extras)
#   github-copilot-app      unavailable (macOS only)
#   jordanbaird-ice         unavailable (macOS only)
#   meetingbar              unavailable (macOS only)
#   mitmproxy               apt `mitmproxy` (extras)
#   ngrok                   unavailable by default (extras, ngrok repo)
#   raycast                 unavailable (macOS only)
#   rectangle               unavailable (macOS only)
#   wezterm                 GitHub release .deb (extras)
#
# Installed on both platforms but not listed in the Brewfile:
#   nvm                     nvm-sh install.sh with PROFILE=/dev/null (extras)
#   pnpm                    GitHub release tarball (extras)
#   starship                GitHub release tarball (fallback: starship.rs)
# ---------------------------------------------------------------------------

LINUX_CORE_APT_PACKAGES=(
  bat
  ca-certificates
  curl
  fd-find
  file
  fzf
  git
  gnupg
  jq
  less
  libnotify-bin
  ripgrep
  tar
  unzip
  xz-utils
  zsh
  zsh-autosuggestions
  zsh-syntax-highlighting
)

LINUX_EXTRA_APT_PACKAGES=(
  btop
  build-essential
  chafa
  imagemagick
  lua5.4
  luarocks
  mitmproxy
  nginx
  postgresql
  python3
  python3-venv
)

detect_linux_pkg_manager() {
  if command_exists apt-get; then
    LINUX_PKG_MANAGER="apt"
  else
    LINUX_PKG_MANAGER=""
    warn "No apt-get found; skipping system package installation."
  fi
}

detect_sudo() {
  if [[ "$(id -u)" -eq 0 ]]; then
    SUDO=""
    return
  fi

  if ! command_exists sudo; then
    SUDO=""
    LINUX_PKG_MANAGER=""
    warn "Not root and sudo is unavailable; skipping system package installation."
    return
  fi

  SUDO="sudo"

  # Without a terminal there is no way to answer a sudo password prompt, so
  # skip the system packages instead of hanging or aborting the bootstrap.
  if ! sudo -n true >/dev/null 2>&1 && [[ ! -t 0 ]]; then
    SUDO=""
    LINUX_PKG_MANAGER=""
    warn "sudo needs a password and no terminal is attached; skipping system package installation."
  fi
}

apt_get() {
  if [[ -n "$SUDO" ]]; then
    "$SUDO" env DEBIAN_FRONTEND=noninteractive apt-get "$@"
  else
    DEBIAN_FRONTEND=noninteractive apt-get "$@"
  fi
}

# Print the subset of requested package names that are not yet installed, using
# a single dpkg-query call (~5ms) so re-runs skip apt-get completely.
apt_missing_packages() {
  (( $# == 0 )) && return 0
  local installed
  installed="$(dpkg-query -W -f='${Package}\t${Status}\n' "$@" 2>/dev/null |
    awk -F'\t' '$2 == "install ok installed" { print $1 }' || true)"

  local pkg
  for pkg in "$@"; do
    if ! printf '%s\n' "$installed" | grep -qxF "$pkg"; then
      printf '%s\n' "$pkg"
    fi
  done
}

# Print the subset of requested package names that have an apt candidate in a
# single apt-cache policy invocation instead of looping apt-get install.
apt_available_packages() {
  (( $# == 0 )) && return 0
  LC_ALL=C apt-cache policy "$@" 2>/dev/null | awk '
    /^[^[:space:]].*:$/ { pkg = substr($0, 1, length($0) - 1) }
    /^[[:space:]]*Candidate:[[:space:]]+/ {
      cand = $2
      if (pkg != "" && cand != "(none)" && cand != "") print pkg
    }
  '
}

ensure_apt_packages() {
  [[ "$LINUX_PKG_MANAGER" == "apt" ]] || return 0

  local -a missing_core=()
  local pkg
  while IFS= read -r pkg; do
    [[ -n "$pkg" ]] && missing_core+=("$pkg")
  done < <(apt_missing_packages "${LINUX_CORE_APT_PACKAGES[@]}")

  local -a missing_extra=()
  if ! is_minimal; then
    while IFS= read -r pkg; do
      [[ -n "$pkg" ]] && missing_extra+=("$pkg")
    done < <(apt_missing_packages "${LINUX_EXTRA_APT_PACKAGES[@]}")
  fi

  if (( ${#missing_core[@]} == 0 && ${#missing_extra[@]} == 0 )); then
    return 0
  fi

  # On repeat full-mode runs, skip `apt-get update` if apt lists are already
  # populated and none of the remaining optional packages exist on this release.
  if (( ${#missing_core[@]} == 0 && ${#missing_extra[@]} > 0 )); then
    if [[ -n "$(apt_available_packages "${LINUX_CORE_APT_PACKAGES[0]}" || true)" ]]; then
      local precheck_extra
      precheck_extra="$(apt_available_packages "${missing_extra[@]}" || true)"
      if [[ -z "$precheck_extra" ]]; then
        for pkg in "${missing_extra[@]}"; do
          warn "apt package '$pkg' is unavailable on this release; skipping."
        done
        return 0
      fi
    fi
  fi

  run apt_get update -qq -o Acquire::Languages=none || return $?

  local -a to_install=()
  if (( ${#missing_core[@]} > 0 )); then
    to_install+=("${missing_core[@]}")
  fi

  if (( ${#missing_extra[@]} > 0 )); then
    local available_extra
    available_extra="$(apt_available_packages "${missing_extra[@]}" || true)"
    for pkg in "${missing_extra[@]}"; do
      if printf '%s\n' "$available_extra" | grep -qxF "$pkg"; then
        to_install+=("$pkg")
      else
        warn "apt package '$pkg' is unavailable on this release; skipping."
      fi
    done
  fi

  (( ${#to_install[@]} == 0 )) && return 0

  run apt_get install -y -qq --no-install-recommends \
    -o Dpkg::Options::=--force-unsafe-io \
    -o Acquire::Retries=2 \
    "${to_install[@]}"
}

# Debian renames a couple of binaries to avoid collisions; restore the names the
# rest of the configuration (and muscle memory) expects.
ensure_debian_binary_shims() {
  mkdir -p "$LOCAL_BIN"
  if ! command_exists bat && command_exists batcat; then
    run ln -sf "$(command -v batcat)" "${LOCAL_BIN}/bat"
  fi
  if ! command_exists fd && command_exists fdfind; then
    run ln -sf "$(command -v fdfind)" "${LOCAL_BIN}/fd"
  fi
}

linux_arch() {
  case "$(uname -m)" in
    x86_64 | amd64) printf 'x86_64\n' ;;
    aarch64 | arm64) printf 'aarch64\n' ;;
    *) return 1 ;;
  esac
}

# Resolve the newest release tag without spending GitHub API rate limit.
github_latest_tag() {
  local repo="$1" effective_url
  effective_url="$(curl_fast -I -o /dev/null -w '%{url_effective}' \
    "https://github.com/${repo}/releases/latest" 2>/dev/null)" || return 1
  local tag="${effective_url##*/}"
  [[ -n "$tag" && "$tag" != "latest" ]] || return 1
  printf '%s\n' "$tag"
}

# install_github_archive <repo> <asset-template> <binary-path-template> <bin-name>
# Templates may use {tag} (e.g. v0.44.1), {version} (0.44.1) and {arch}.
# When neither {tag} nor {version} appears, downloads directly from
# /releases/latest/download/ to save an HTTP redirect round-trip.
install_github_archive() {
  local repo="$1" asset_template="$2" binary_template="$3" bin_name="$4"
  local arch tag="" version="" asset binary_path tmp_dir url

  arch="$(linux_arch)" || {
    warn "Unsupported architecture $(uname -m) for ${bin_name}."
    return 1
  }

  if [[ "$asset_template" == *'{tag}'* || "$asset_template" == *'{version}'* || \
        "$binary_template" == *'{tag}'* || "$binary_template" == *'{version}'* ]]; then
    tag="$(github_latest_tag "$repo")" || {
      warn "Could not resolve the latest ${repo} release."
      return 1
    }
    version="${tag#v}"
  fi

  asset="${asset_template//\{tag\}/$tag}"
  asset="${asset//\{version\}/$version}"
  asset="${asset//\{arch\}/$arch}"

  binary_path="${binary_template//\{tag\}/$tag}"
  binary_path="${binary_path//\{version\}/$version}"
  binary_path="${binary_path//\{arch\}/$arch}"

  if [[ -n "$tag" ]]; then
    url="https://github.com/${repo}/releases/download/${tag}/${asset}"
  else
    url="https://github.com/${repo}/releases/latest/download/${asset}"
  fi

  tmp_dir="$(mktemp -d)"
  local rc=0

  log "Downloading ${repo} ${tag:-latest} (${asset})"
  case "$asset" in
    *.tar.gz | *.tgz)
      curl_fast "$url" | tar -xz -C "$tmp_dir" || rc=$?
      ;;
    *.zip)
      if curl_fast "$url" -o "${tmp_dir}/${asset}"; then
        unzip -qo "${tmp_dir}/${asset}" -d "$tmp_dir" || rc=$?
      else
        rc=1
      fi
      ;;
    *)
      warn "Unsupported archive format for ${asset}."
      rc=1
      ;;
  esac

  if [[ $rc -ne 0 ]]; then
    warn "Download or extraction failed: ${url}"
    rm -rf "$tmp_dir"
    return 1
  fi

  if [[ ! -f "${tmp_dir}/${binary_path}" ]]; then
    warn "Expected ${binary_path} inside ${asset} but it was not found."
    rm -rf "$tmp_dir"
    return 1
  fi

  atomic_install_bin "${tmp_dir}/${binary_path}" "$bin_name" || rc=$?
  rm -rf "$tmp_dir"
  [[ $rc -eq 0 ]] || return 1
  log "Installed ${bin_name} ${tag:-latest} to ${LOCAL_BIN}"
}

neovim_version_ok() {
  command_exists nvim || return 1
  local first_line=""
  IFS= read -r first_line < <(nvim --version 2>/dev/null) || true
  [[ "$first_line" =~ ^NVIM[[:space:]]v([0-9]+\.[0-9]+\.[0-9]+) ]] || return 1
  version_at_least "${BASH_REMATCH[1]}" 0 12 0
}

tree_sitter_version_ok() {
  command_exists tree-sitter || return 1
  local first_line=""
  IFS= read -r first_line < <(tree-sitter --version 2>/dev/null) || true
  [[ "$first_line" =~ tree-sitter[[:space:]]([0-9]+\.[0-9]+\.[0-9]+) ]] || return 1
  version_at_least "${BASH_REMATCH[1]}" 0 26 1
}

ensure_linux_chezmoi() {
  command_exists chezmoi && return 0
  log "Installing chezmoi..."
  mkdir -p "$LOCAL_BIN"

  local arch=""
  arch="$(linux_arch 2>/dev/null || true)"
  if [[ "$arch" == "x86_64" ]]; then
    local stage="${LOCAL_BIN}/.chezmoi.$$.${RANDOM}.tmp"
    if curl_fast "https://github.com/twpayne/chezmoi/releases/latest/download/chezmoi-linux-amd64" -o "$stage" &&
       chmod 0755 "$stage" && mv -f "$stage" "${LOCAL_BIN}/chezmoi"; then
      log "Installed chezmoi latest to ${LOCAL_BIN}"
      return 0
    fi
    rm -f "$stage"
  elif [[ "$arch" == "aarch64" ]]; then
    if install_github_archive twpayne/chezmoi \
      'chezmoi_{version}_linux_arm64.tar.gz' 'chezmoi' chezmoi; then
      return 0
    fi
  fi

  # Fallback to the official installer if direct release layout changes.
  curl_fast https://get.chezmoi.io | sh -s -- -b "$LOCAL_BIN"
  hash -r 2>/dev/null || true
  command_exists chezmoi || {
    warn "chezmoi is still not on PATH after installation."
    return 1
  }
}

ensure_linux_starship() {
  command_exists starship && return 0
  if install_github_archive starship/starship \
    'starship-{arch}-unknown-linux-musl.tar.gz' 'starship' starship; then
    return 0
  fi
  log "Installing starship via fallback installer..."
  mkdir -p "$LOCAL_BIN"
  curl_fast https://starship.rs/install.sh | sh -s -- --yes --bin-dir "$LOCAL_BIN"
}

ensure_linux_zoxide() {
  if command_exists zoxide && zoxide init --cmd cd zsh >/dev/null 2>&1; then
    return 0
  fi
  log "Installing zoxide..."
  mkdir -p "$LOCAL_BIN"
  curl_fast https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh |
    sh -s -- --bin-dir "$LOCAL_BIN"
}

ensure_linux_eza() {
  command_exists eza && return 0
  install_github_archive eza-community/eza \
    'eza_{arch}-unknown-linux-gnu.tar.gz' './eza' eza
}

ensure_linux_delta() {
  command_exists delta && return 0
  install_github_archive dandavison/delta \
    'delta-{tag}-{arch}-unknown-linux-gnu.tar.gz' \
    'delta-{tag}-{arch}-unknown-linux-gnu/delta' delta
}

ensure_linux_lazygit() {
  command_exists lazygit && return 0
  local asset_arch
  case "$(linux_arch)" in
    x86_64) asset_arch="x86_64" ;;
    aarch64) asset_arch="arm64" ;;
    *) return 1 ;;
  esac
  install_github_archive jesseduffield/lazygit \
    "lazygit_{version}_linux_${asset_arch}.tar.gz" 'lazygit' lazygit ||
    install_github_archive jesseduffield/lazygit \
      "lazygit_{version}_Linux_${asset_arch}.tar.gz" 'lazygit' lazygit
}

ensure_linux_gh() {
  command_exists gh && return 0
  local asset_arch
  case "$(linux_arch)" in
    x86_64) asset_arch="amd64" ;;
    aarch64) asset_arch="arm64" ;;
    *) return 1 ;;
  esac
  install_github_archive cli/cli \
    "gh_{version}_linux_${asset_arch}.tar.gz" \
    "gh_{version}_linux_${asset_arch}/bin/gh" gh
}

# The zsh configuration uses `fzf --zsh`, added in fzf 0.48.
ensure_linux_fzf() {
  if command_exists fzf && fzf --zsh >/dev/null 2>&1; then
    return 0
  fi
  local asset_arch
  case "$(linux_arch)" in
    x86_64) asset_arch="amd64" ;;
    aarch64) asset_arch="arm64" ;;
    *) return 1 ;;
  esac
  install_github_archive junegunn/fzf \
    "fzf-{version}-linux_${asset_arch}.tar.gz" 'fzf' fzf
}

# Ubuntu/Debian neovim packages lag well behind what this Neovim config needs.
ensure_linux_neovim() {
  neovim_version_ok && return 0

  local arch asset share_dir tmp_dir target old_target
  case "$(uname -m)" in
    x86_64 | amd64) arch="x86_64" ;;
    aarch64 | arm64) arch="arm64" ;;
    *)
      warn "Unsupported architecture $(uname -m) for Neovim."
      return 1
      ;;
  esac

  share_dir="${HOME}/.local/share"
  mkdir -p "$share_dir" "$LOCAL_BIN" || return 1

  local downloaded=""
  local -a candidates=("nvim-linux-${arch}.tar.gz")
  # `nvim-linux64.tar.gz` is the legacy x86_64-only asset name.
  [[ "$arch" == "x86_64" ]] && candidates+=("nvim-linux64.tar.gz")

  for asset in "${candidates[@]}"; do
    tmp_dir="$(mktemp -d "${share_dir}/.nvim-release.XXXXXX")" || return 1
    log "Downloading Neovim latest (${asset})"
    if curl_fast "https://github.com/neovim/neovim/releases/latest/download/${asset}" |
       tar -xz -C "$tmp_dir"; then
      downloaded="$asset"
      break
    fi
    rm -rf "$tmp_dir"
  done

  if [[ -z "$downloaded" ]]; then
    warn "Could not download a Neovim release for ${arch}."
    return 1
  fi

  local extracted
  extracted="$(find "$tmp_dir" -maxdepth 1 -type d -name 'nvim-*' | head -n1)"
  if [[ -z "$extracted" ]]; then
    warn "Unexpected Neovim archive layout."
    rm -rf "$tmp_dir"
    return 1
  fi

  target="${share_dir}/nvim-release"
  old_target="${share_dir}/.nvim-release.old.$$.${RANDOM}"
  [[ -e "$target" ]] && mv "$target" "$old_target"
  if ! mv "$extracted" "$target"; then
    [[ -e "$old_target" ]] && mv "$old_target" "$target"
    rm -rf "$tmp_dir"
    return 1
  fi
  rm -rf "$old_target" "$tmp_dir"
  ln -sf "${target}/bin/nvim" "${LOCAL_BIN}/nvim" || return 1
  log "Installed Neovim to ${target}"
}

ensure_linux_tree_sitter() {
  tree_sitter_version_ok && return 0

  local asset_arch
  case "$(linux_arch)" in
    x86_64) asset_arch="x64" ;;
    aarch64) asset_arch="arm64" ;;
    *) return 1 ;;
  esac

  # Prefer the single .gz binary: streams directly with built-in gzip and needs
  # no unzip package, allowing parallel download before apt-get completes.
  local stage="${LOCAL_BIN}/.tree-sitter.$$.${RANDOM}.tmp"
  mkdir -p "$LOCAL_BIN" || return 1
  log "Downloading tree-sitter/tree-sitter latest (tree-sitter-linux-${asset_arch}.gz)"
  if curl_fast "https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-${asset_arch}.gz" |
     gzip -dc > "$stage" && [[ -s "$stage" ]] && chmod 0755 "$stage" &&
     mv -f "$stage" "${LOCAL_BIN}/tree-sitter"; then
    log "Installed tree-sitter latest to ${LOCAL_BIN}"
    return 0
  fi
  rm -f "$stage"

  if command_exists unzip; then
    install_github_archive tree-sitter/tree-sitter \
      "tree-sitter-cli-linux-${asset_arch}.zip" 'tree-sitter' tree-sitter
  else
    return 1
  fi
}

ensure_linux_glow() {
  command_exists glow && return 0
  local asset_arch
  case "$(linux_arch)" in
    x86_64) asset_arch="x86_64" ;;
    aarch64) asset_arch="arm64" ;;
    *) return 1 ;;
  esac
  install_github_archive charmbracelet/glow \
    "glow_{version}_Linux_${asset_arch}.tar.gz" \
    "glow_{version}_Linux_${asset_arch}/glow" glow
}

ensure_linux_asdf() {
  command_exists asdf && return 0
  local asset_arch
  case "$(linux_arch)" in
    x86_64) asset_arch="amd64" ;;
    aarch64) asset_arch="arm64" ;;
    *) return 1 ;;
  esac
  install_github_archive asdf-vm/asdf \
    "asdf-{tag}-linux-${asset_arch}.tar.gz" 'asdf' asdf
}

ensure_linux_bun() {
  command_exists bun && return 0
  local asset_arch
  case "$(linux_arch)" in
    x86_64) asset_arch="x64" ;;
    aarch64) asset_arch="aarch64" ;;
    *) return 1 ;;
  esac
  install_github_archive oven-sh/bun \
    "bun-linux-${asset_arch}.zip" "bun-linux-${asset_arch}/bun" bun
}

# Installed from the release tarball rather than get.pnpm.io so that the
# installer does not append its own exports to the chezmoi-managed ~/.zshrc.
ensure_linux_pnpm() {
  command_exists pnpm && return 0

  local asset_arch share_dir tmp_dir target old_target pnpm_home
  case "$(linux_arch)" in
    x86_64) asset_arch="x64" ;;
    aarch64) asset_arch="arm64" ;;
    *) return 1 ;;
  esac

  share_dir="${HOME}/.local/share"
  mkdir -p "$share_dir" "$LOCAL_BIN" || return 1
  tmp_dir="$(mktemp -d "${share_dir}/.pnpm-dist.XXXXXX")"

  log "Downloading pnpm latest (pnpm-linux-${asset_arch}.tar.gz)"
  if ! curl_fast "https://github.com/pnpm/pnpm/releases/latest/download/pnpm-linux-${asset_arch}.tar.gz" |
       tar -xz -C "$tmp_dir"; then
    rm -rf "$tmp_dir"
    return 1
  fi
  chmod +x "${tmp_dir}/pnpm" || { rm -rf "$tmp_dir"; return 1; }

  target="${share_dir}/pnpm-dist"
  old_target="${share_dir}/.pnpm-dist.old.$$.${RANDOM}"
  [[ -e "$target" ]] && mv "$target" "$old_target"
  if ! mv "$tmp_dir" "$target"; then
    [[ -e "$old_target" ]] && mv "$old_target" "$target"
    rm -rf "$tmp_dir"
    return 1
  fi
  rm -rf "$old_target"

  pnpm_home="${share_dir}/pnpm"
  mkdir -p "$pnpm_home" || return 1
  ln -sf "${target}/pnpm" "${pnpm_home}/pnpm" || return 1
  ln -sf "${target}/pnpm" "${LOCAL_BIN}/pnpm" || return 1
  log "Installed pnpm to ${target}"
}

# PROFILE=/dev/null keeps the installer from editing the managed ~/.zshrc.
ensure_linux_nvm() {
  [[ -s "${NVM_DIR:-${HOME}/.nvm}/nvm.sh" ]] && return 0
  log "Installing nvm..."
  local tag
  tag="$(github_latest_tag nvm-sh/nvm)" || return 1
  curl_fast "https://raw.githubusercontent.com/nvm-sh/nvm/${tag}/install.sh" |
    PROFILE=/dev/null bash
}

download_linux_wezterm_deb() {
  local out_dir="$1"
  local tag distro_id version_id arch_suffix
  tag="$(github_latest_tag wez/wezterm)" || return 1

  distro_id="$( (. /etc/os-release 2>/dev/null && printf '%s\n' "${ID:-}") || true)"
  version_id="$( (. /etc/os-release 2>/dev/null && printf '%s\n' "${VERSION_ID:-}") || true)"

  arch_suffix=""
  [[ "$(linux_arch)" == "aarch64" ]] && arch_suffix=".arm64"

  # WezTerm names its .deb assets after the distro version rather than the
  # codename (wezterm-<tag>.Ubuntu22.04.arm64.deb) and only publishes a handful
  # of them, so fall back to the closest release that does exist.
  local -a candidates=()
  case "$distro_id" in
    debian)
      [[ -n "$version_id" ]] && candidates+=("Debian${version_id%%.*}${arch_suffix}")
      candidates+=("Debian12${arch_suffix}" "Ubuntu22.04${arch_suffix}")
      ;;
    *)
      [[ -n "$version_id" ]] && candidates+=("Ubuntu${version_id}${arch_suffix}")
      candidates+=("Ubuntu22.04${arch_suffix}" "Debian12${arch_suffix}")
      ;;
  esac

  local candidate downloaded=""
  for candidate in "${candidates[@]}"; do
    if curl_fast "https://github.com/wez/wezterm/releases/download/${tag}/wezterm-${tag}.${candidate}.deb" \
      -o "${out_dir}/wezterm.deb"; then
      downloaded="$candidate"
      break
    fi
  done

  if [[ -z "$downloaded" ]]; then
    warn "No WezTerm .deb is published for ${distro_id:-linux} ${version_id:-?} on $(uname -m)."
    return 1
  fi

  if [[ "$downloaded" != "${candidates[0]}" ]]; then
    warn "WezTerm publishes no build for ${distro_id:-linux} ${version_id:-?} on $(uname -m); installing the ${downloaded} package instead."
  fi

  log "Downloaded WezTerm ${tag} (${downloaded})"
}

ensure_linux_nerd_font() {
  local font_dir="${HOME}/.local/share/fonts"
  [[ -d "${font_dir}/JetBrainsMono" ]] && return 0

  mkdir -p "$font_dir" || return 1
  local tmp_dir stage_dir
  tmp_dir="$(mktemp -d)"
  stage_dir="$(mktemp -d "${font_dir}/.JetBrainsMono.XXXXXX")"

  if ! curl_fast "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" \
       -o "${tmp_dir}/JetBrainsMono.zip" ||
     ! unzip -qo "${tmp_dir}/JetBrainsMono.zip" -d "$stage_dir"; then
    rm -rf "$tmp_dir" "$stage_dir"
    return 1
  fi
  rm -rf "$tmp_dir"

  mv "$stage_dir" "${font_dir}/JetBrainsMono" || { rm -rf "$stage_dir"; return 1; }
  command_exists fc-cache && fc-cache -f "${font_dir}" >/dev/null 2>&1 || true
  log "Installed JetBrainsMono Nerd Font"
}

windows_dir_has_nerd_font() {
  local dir="$1"
  [[ -d "$dir" ]] || return 1
  local matches=()
  shopt -s nullglob nocaseglob
  matches=("${dir}"/JetBrainsMonoNerdFontMono*.ttf)
  shopt -u nullglob nocaseglob
  (( ${#matches[@]} > 0 ))
}

ensure_wsl_windows_nerd_font() {
  is_wsl || return 0
  command_exists wslpath && command_exists cmd.exe && command_exists winget.exe || return 0

  local sys_fonts win_localappdata user_fonts
  sys_fonts="$(wslpath -u 'C:\Windows\Fonts' 2>/dev/null || true)"
  if [[ -n "$sys_fonts" ]] && windows_dir_has_nerd_font "$sys_fonts"; then
    return 0
  fi

  win_localappdata="$( (cd /mnt/c 2>/dev/null || true; cmd.exe /c "echo %LOCALAPPDATA%") 2>/dev/null | tr -d '\r' || true )"
  if [[ -n "$win_localappdata" && "$win_localappdata" != "%LOCALAPPDATA%" ]]; then
    user_fonts="$(wslpath -u "${win_localappdata}\\Microsoft\\Windows\\Fonts" 2>/dev/null || true)"
    if [[ -n "$user_fonts" ]] && windows_dir_has_nerd_font "$user_fonts"; then
      return 0
    fi
  fi

  log "Installing JetBrainsMono Nerd Font on Windows..."
  winget.exe install --id DEVCOM.JetBrainsMonoNerdFont -e \
    --accept-package-agreements --accept-source-agreements
}

launch_linux_core_stream_jobs() {
  command_exists chezmoi || spawn_job 1 "chezmoi" ensure_linux_chezmoi
  command_exists starship || spawn_job 1 "starship" ensure_linux_starship
  neovim_version_ok || spawn_job 1 "neovim" ensure_linux_neovim
  tree_sitter_version_ok || spawn_job 1 "tree-sitter" ensure_linux_tree_sitter
  (command_exists zoxide && zoxide init --cmd cd zsh >/dev/null 2>&1) ||
    spawn_job 0 "zoxide" ensure_linux_zoxide
  command_exists eza || spawn_job 0 "eza" ensure_linux_eza
  command_exists delta || spawn_job 0 "delta" ensure_linux_delta
  command_exists lazygit || spawn_job 0 "lazygit" ensure_linux_lazygit
  command_exists gh || spawn_job 0 "gh" ensure_linux_gh
  (command_exists fzf && fzf --zsh >/dev/null 2>&1) ||
    spawn_job 0 "fzf" ensure_linux_fzf
}

launch_linux_extra_stream_jobs() {
  command_exists glow || spawn_job 0 "glow" ensure_linux_glow
  command_exists asdf || spawn_job 0 "asdf" ensure_linux_asdf
  command_exists pnpm || spawn_job 0 "pnpm" ensure_linux_pnpm
  [[ -s "${NVM_DIR:-${HOME}/.nvm}/nvm.sh" ]] || spawn_job 0 "nvm" ensure_linux_nvm
}

launch_linux_extra_zip_jobs() {
  command_exists bun || spawn_job 0 "bun" ensure_linux_bun
  [[ -d "${HOME}/.local/share/fonts/JetBrainsMono" ]] ||
    spawn_job 0 "nerd-font" ensure_linux_nerd_font
}

install_linux_packages() {
  detect_linux_pkg_manager
  detect_sudo

  export PATH="${LOCAL_BIN}:${PATH}"
  mkdir -p "$LOCAL_BIN"

  local have_stream_tools=0
  if command_exists curl && command_exists tar && command_exists gzip; then
    have_stream_tools=1
  fi
  local have_git=0
  command_exists git && have_git=1
  local have_unzip=0
  command_exists unzip && have_unzip=1

  local wezterm_deb_dir=""

  # Overlap network-bound binary downloads and oh-my-zsh clone with apt-get.
  if [[ "$have_stream_tools" == "1" ]]; then
    launch_linux_core_stream_jobs
    if ! is_minimal; then
      launch_linux_extra_stream_jobs
      if [[ "$have_unzip" == "1" ]]; then
        launch_linux_extra_zip_jobs
      fi
      if ! is_wsl && [[ "$LINUX_PKG_MANAGER" == "apt" ]] && ! command_exists wezterm; then
        wezterm_deb_dir="$(mktemp -d)"
        spawn_job 0 "wezterm-download" download_linux_wezterm_deb "$wezterm_deb_dir"
      fi
    fi
  fi

  if [[ "$have_git" == "1" && ! -f "${HOME}/.oh-my-zsh/oh-my-zsh.sh" ]]; then
    spawn_job 1 "oh-my-zsh" ensure_oh_my_zsh
  fi

  local apt_rc=0
  ensure_apt_packages || apt_rc=$?
  if [[ $apt_rc -ne 0 ]]; then
    wait_for_jobs || true
    [[ -n "$wezterm_deb_dir" ]] && rm -rf "$wezterm_deb_dir"
    return "$apt_rc"
  fi
  ensure_debian_binary_shims

  # For minimal base images that lacked curl/tar/gzip/git/unzip before apt-get.
  if [[ "$have_stream_tools" == "0" ]]; then
    launch_linux_core_stream_jobs
    if ! is_minimal; then
      launch_linux_extra_stream_jobs
      launch_linux_extra_zip_jobs
      if ! is_wsl && [[ "$LINUX_PKG_MANAGER" == "apt" ]] && ! command_exists wezterm; then
        wezterm_deb_dir="$(mktemp -d)"
        spawn_job 0 "wezterm-download" download_linux_wezterm_deb "$wezterm_deb_dir"
      fi
    fi
  elif ! is_minimal && [[ "$have_unzip" == "0" ]]; then
    launch_linux_extra_zip_jobs
  fi

  if [[ "$have_git" == "0" && ! -f "${HOME}/.oh-my-zsh/oh-my-zsh.sh" ]]; then
    spawn_job 1 "oh-my-zsh" ensure_oh_my_zsh
  fi

  wait_for_jobs

  if [[ -n "$wezterm_deb_dir" ]]; then
    if [[ -f "${wezterm_deb_dir}/wezterm.deb" ]]; then
      try_run apt_get install -y -qq -o Dpkg::Options::=--force-unsafe-io "${wezterm_deb_dir}/wezterm.deb"
    fi
    rm -rf "$wezterm_deb_dir"
  fi

  if ! is_minimal && is_wsl; then
    try_run ensure_wsl_windows_nerd_font
  fi

  # Newly installed binaries may shadow earlier lookups.
  hash -r 2>/dev/null || true
}

# ---------------------------------------------------------------------------
# Shared
# ---------------------------------------------------------------------------

ensure_oh_my_zsh() {
  local target="${HOME}/.oh-my-zsh"
  [[ -f "${target}/oh-my-zsh.sh" ]] && return 0
  if [[ -e "$target" || -L "$target" ]]; then
    warn "Existing ${target} is incomplete; leaving it unchanged."
    return 1
  fi
  log "Installing oh-my-zsh..."
  local tmp_dir
  tmp_dir="$(mktemp -d "${HOME}/.oh-my-zsh.XXXXXX")"
  if git clone --depth=1 --single-branch --branch=master --quiet \
    -c core.eol=lf -c core.autocrlf=false \
    -c fsck.zeroPaddedFilemode=ignore \
    -c fetch.fsck.zeroPaddedFilemode=ignore \
    -c receive.fsck.zeroPaddedFilemode=ignore \
    https://github.com/ohmyzsh/ohmyzsh.git "$tmp_dir"; then
    if [[ -e "$target" || -L "$target" ]]; then
      warn "${target} appeared during installation; leaving it unchanged."
      rm -rf "$tmp_dir"
      return 1
    fi
    mv "$tmp_dir" "$target" || { rm -rf "$tmp_dir"; return 1; }
    return 0
  fi
  rm -rf "$tmp_dir"
  return 1
}

ensure_login_shell() {
  local zsh_path user current_shell
  zsh_path="$(command -v zsh || true)"
  [[ -n "$zsh_path" ]] || return 0

  user="${USER:-$(id -un)}"
  current_shell=""
  if command_exists getent; then
    current_shell="$(getent passwd "$user" 2>/dev/null | cut -d: -f7 || true)"
  fi
  current_shell="${current_shell:-${SHELL:-}}"
  [[ "$(basename -- "$current_shell")" == "zsh" ]] && return 0

  if [[ "$OS_FAMILY" == "linux" ]] && command_exists chsh; then
    if [[ "$(id -u)" -eq 0 ]]; then
      if chsh -s "$zsh_path" "$user" >/dev/null 2>&1; then
        log "Switched login shell to ${zsh_path}."
        return 0
      fi
    elif [[ -n "$SUDO" ]]; then
      if "$SUDO" chsh -s "$zsh_path" "$user" >/dev/null 2>&1; then
        log "Switched login shell to ${zsh_path}."
        return 0
      fi
    fi
  fi

  warn "Your login shell is ${current_shell:-unknown}. Run 'sudo chsh -s ${zsh_path} ${user}' to switch to zsh."
}

ensure_pnpm_setup() {
  if command_exists pnpm; then
    if [[ "$OS_FAMILY" == "darwin" ]]; then
      PNPM_HOME="${PNPM_HOME:-${HOME}/Library/pnpm}"
      mkdir -p "${PNPM_HOME}" 2>/dev/null || warn "Could not create PNPM_HOME at ${PNPM_HOME}"
      pnpm setup >/dev/null 2>&1 || true
    else
      # `pnpm setup` rewrites shell rc files, which chezmoi owns on Linux; the
      # zsh template already exports PNPM_HOME and puts it on PATH.
      PNPM_HOME="${PNPM_HOME:-${HOME}/.local/share/pnpm}"
      mkdir -p "${PNPM_HOME}" 2>/dev/null || warn "Could not create PNPM_HOME at ${PNPM_HOME}"
    fi
  fi
}

ensure_nvm_dirs() {
  [[ -d "${HOME}/.nvm" ]] || mkdir -p "${HOME}/.nvm"
}

apply_chezmoi() {
  if ! command_exists chezmoi; then
    warn "chezmoi is not available; the configuration was not applied."
    return 1
  fi

  local source_path=""
  source_path="$(chezmoi source-path 2>/dev/null || true)"

  # Running from a local dotfiles checkout: apply it directly without rebasing
  # the user's working tree or re-running `chezmoi init` on subsequent runs.
  if is_local_dotfiles_checkout; then
    if [[ "$source_path" == "$SCRIPT_DIR" && -f "${HOME}/.config/chezmoi/chezmoi.yaml" ]]; then
      run chezmoi apply --source="${SCRIPT_DIR}" --keep-going
    else
      run chezmoi init --apply --source="${SCRIPT_DIR}" --keep-going
    fi
    return
  fi

  # Remote / piped install: update an initialized checkout, initialize a
  # pre-cloned one, or shallow-clone fresh.
  if [[ -n "$source_path" && -d "$source_path" ]]; then
    if [[ -f "${HOME}/.config/chezmoi/chezmoi.yaml" ]]; then
      run chezmoi update --keep-going || {
        warn "chezmoi update failed; applying current source state."
        run chezmoi apply --keep-going
      }
    else
      run chezmoi init --apply --source="${source_path}" --keep-going
    fi
    return
  fi

  run chezmoi init --apply --depth=1 "${REPO_URL}"
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --minimal)
        MINIMAL=1
        shift
        ;;
      -h | --help)
        usage
        exit 0
        ;;
      *)
        warn "Unknown argument: $1"
        usage
        exit 1
        ;;
    esac
  done
}

main() {
  parse_args "$@"
  detect_os

  is_minimal && log "Running a minimal install."

  case "$OS_FAMILY" in
    darwin) install_macos_packages ;;
    linux) install_linux_packages ;;
  esac

  ensure_oh_my_zsh
  ensure_nvm_dirs
  ensure_pnpm_setup

  mkdir -p "${LOCAL_BIN}"

  apply_chezmoi

  ensure_login_shell

  log "Environment bootstrap complete. Open a new shell to load zsh configuration."
}

if [[ "${BASH_SOURCE[0]:-}" == "${0}" || -z "${BASH_SOURCE[0]:-}" ]]; then
  main "$@"
fi
