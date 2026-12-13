#!/usr/bin/env bash

# author: somniasum
# description: DedSec Hyprland desktop for Fedora (coding, binary exploitation, gaming)
# version: 0.1
#
# usage: ./install.sh [--no-packages] [--no-copr] [--no-fonts] [--no-ly] [--gaming] [--dev] [--all] [-h]

set -u

# Script configuration
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_DIR
readonly CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
readonly TIMESTAMP
LOG_FILE="/tmp/hyprland_setup_${TIMESTAMP}.log"
readonly LOG_FILE
# Third-party COPRs, tried in order (Fedora does not ship Hyprland itself)
readonly COPRS=("ashbuk/Hyprland-Fedora" "lionheartp/Hyprland")

OPT_PACKAGES=true
OPT_COPR=true
OPT_FONTS=true
OPT_LY=true
OPT_GAMING=false
OPT_DEV=false
SUDO_PID=""

# Color definitions
declare -A COLORS=(
  [RED]='\033[0;31m'
  [GREEN]='\033[0;32m'
  [BLUE]='\033[0;34m'
  [PURPLE]='\033[0;35m'
  [YELLOW]='\033[1;33m'
  [CYAN]='\033[0;36m'
  [BOLD]='\033[1m'
  [NC]='\033[0m'
)

# Log level configurations
declare -A LOG_LEVELS=(
  [INFO]="${COLORS[BLUE]}[ - ]${COLORS[NC]}"
  [SUCCESS]="${COLORS[GREEN]}[ + ]${COLORS[NC]}"
  [NOTICE]="${COLORS[CYAN]}[ # ]${COLORS[NC]}"
  [ERROR]="${COLORS[RED]}[ ! ]${COLORS[NC]}"
  [WARN]="${COLORS[YELLOW]}[ * ]${COLORS[NC]}"
  [PROMPT]="${COLORS[PURPLE]}[ ? ]${COLORS[NC]}"
)

# Logging functions
log() {
  local level="$1"
  shift
  local message="$*"
  echo -e "${LOG_LEVELS[$level]} $message"
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$level] $message" >>"$LOG_FILE"
}

log_error() {
  local message="$*"
  echo -e "${LOG_LEVELS[ERROR]} $message" >&2
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ERROR] $message" >>"$LOG_FILE"
}

# Progress indicator for operations (command output goes to the log file)
run_with_progress() {
  local message="$1"
  shift
  log INFO "$message"
  "$@" >>"$LOG_FILE" 2>&1
}

# Banner
show_banner() {
  echo -e "${COLORS[RED]}"
  cat <<'EOF'
╔════════════════════════════════════════╗
║                r3dstar                 ║
║                 v.0.4                  ║
╚════════════════════════════════════════╝
EOF
  echo -e "${COLORS[NC]}"
  log NOTICE "Log file: $LOG_FILE"
  echo
}

# Prompt function to handle user input
prompt() {
  local prompt_text="${1:-}"
  local response
  echo -ne "${LOG_LEVELS[PROMPT]} ${prompt_text} [${COLORS[GREEN]}Y${COLORS[NC]}/${COLORS[RED]}n${COLORS[NC]}]: "
  read -r response || response=""
  # exit code for yes or no
  [[ "$response" =~ ^[Yy]$ || -z "$response" ]]
}

usage() {
  cat <<EOF
Usage: ./install.sh [options]

  --no-packages   skip dnf (only copy the config files)
  --no-copr       never enable a COPR (Hyprland must already be installed)
  --no-fonts      do not download the Nerd Font symbols (the bar icons need them)
  --no-ly         do not theme the ly login screen (needs sudo, ly must be installed)
  --gaming        also install gamemode, mangohud and gamescope
  --dev           also install coding and reverse-engineering tools (gdb, radare2, nasm, ...)
  --all           --gaming and --dev together
  -h, --help      show this help
EOF
}

parse_args() {
  while (($#)); do
    case "$1" in
    --no-packages) OPT_PACKAGES=false ;;
    --no-copr) OPT_COPR=false ;;
    --no-fonts) OPT_FONTS=false ;;
    --no-ly) OPT_LY=false ;;
    --gaming) OPT_GAMING=true ;;
    --dev) OPT_DEV=true ;;
    --all)
      OPT_GAMING=true
      OPT_DEV=true
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      exit 2
      ;;
    esac
    shift
  done
}

cleanup() {
  [[ -n "$SUDO_PID" ]] && kill "$SUDO_PID" 2>/dev/null
  return 0
}

# Check prerequisites
check_prerequisites() {
  if [[ $EUID -eq 0 ]]; then
    log_error "Do not run as root. Run as a normal user, the script uses sudo."
    exit 1
  fi

  if [[ ! -r /etc/fedora-release ]] || ! command -v dnf &>/dev/null; then
    log_error "DNF not found. Are you running Fedora?"
    exit 1
  fi

  if [[ ! -f "$REPO_DIR/hypr/hyprland.lua" ]]; then
    log_error "Run this from the repo root (hypr/hyprland.lua not found)."
    exit 1
  fi

  if [[ "$OPT_PACKAGES" == true ]]; then
    if ! sudo -v; then
      log_error "Use sudo."
      exit 1
    fi
    # keep sudo alive during long installs
    (while true; do
      sudo -n true 2>/dev/null
      sleep 50
      kill -0 "$$" 2>/dev/null || exit
    done) &
    SUDO_PID=$!
  fi

  log SUCCESS "Prerequisites checked."
}

# Is Hyprland installable from the repos we have enabled right now?
hyprland_available() {
  [[ -n "$(dnf repoquery --quiet hyprland 2>/dev/null)" ]]
}

# Hyprland: Fedora repos first, third-party COPR only if needed and only with your OK
install_hyprland() {
  if rpm -q hyprland &>/dev/null; then
    log SUCCESS "Hyprland already installed ($(rpm -q hyprland))."
    return 0
  fi

  if ! hyprland_available; then
    if [[ "$OPT_COPR" == false ]]; then
      log_error "Hyprland is not in your enabled repos and --no-copr was given."
      return 1
    fi

    log WARN "Hyprland is not in the Fedora repos. It is available from unofficial COPR repos."
    log WARN "A COPR is built by a third party, you are trusting that maintainer."
    if ! prompt "Enable a Hyprland COPR (${COPRS[*]})?"; then
      log NOTICE "Skipping Hyprland install."
      return 1
    fi

    run_with_progress "Installing dnf COPR support." sudo dnf install -y dnf5-plugins

    local copr found=false
    for copr in "${COPRS[@]}"; do
      if run_with_progress "Enabling COPR $copr." sudo dnf copr enable -y "$copr" && hyprland_available; then
        log SUCCESS "Using COPR $copr."
        found=true
        break
      fi
      log WARN "$copr has no Hyprland build for Fedora $(rpm -E %fedora), disabling it."
      # shellcheck disable=SC2024
      sudo dnf copr disable -y "$copr" >>"$LOG_FILE" 2>&1
    done

    if [[ "$found" == false ]]; then
      log_error "No Hyprland package found for Fedora $(rpm -E %fedora)."
      log_error "Check https://copr.fedorainfracloud.org for a build, then re-run."
      return 1
    fi
  fi

  if run_with_progress "Installing Hyprland." sudo dnf install -y --skip-unavailable hyprland xdg-desktop-portal-hyprland; then
    log SUCCESS "Hyprland installed."
  else
    log_error "Hyprland install failed. Check the log file."
    return 1
  fi
}

# Packages from packages/*.txt (one dnf call)
install_packages() {
  local file="$1" label="$2" line
  local -a pkgs=()

  while IFS= read -r line; do
    line="${line%%#*}"
    line="${line//[[:space:]]/}"
    [[ -n "$line" ]] && pkgs+=("$line")
  done <"$file"

  if run_with_progress "Installing $label packages (${#pkgs[@]})." sudo dnf install -y --skip-unavailable "${pkgs[@]}"; then
    log SUCCESS "$label packages installed."
  else
    log WARN "Some $label packages failed. Check the log file."
  fi
}

# Copy one file, keeping a backup if yours differs
deploy_file() {
  local src="$1" dst="$2" mode="$3"
  if [[ -f "$dst" ]] && ! cmp -s "$src" "$dst"; then
    cp -a "$dst" "${dst}.bak.${TIMESTAMP}"
    log NOTICE "Backed up $dst"
  fi
  install -Dm"$mode" "$src" "$dst"
}

# Like deploy_file, but fills in @HOME@ first (so re-runs do not look like changes)
deploy_template() {
  local src="$1" dst="$2" mode="$3" tmp
  tmp=$(mktemp)
  sed "s|@HOME@|$HOME|g" "$src" >"$tmp"
  deploy_file "$tmp" "$dst" "$mode"
  rm -f "$tmp"
}

# Like deploy_file, but for system paths like /etc (needs sudo)
deploy_file_root() {
  local src="$1" dst="$2" mode="$3"
  if sudo test -f "$dst" && ! sudo cmp -s "$src" "$dst"; then
    sudo cp -a "$dst" "${dst}.bak.${TIMESTAMP}"
    log NOTICE "Backed up $dst"
  fi
  sudo install -Dm"$mode" "$src" "$dst"
}

# ly login screen: theme, console palette helper and a systemd drop-in that runs the helper.
# ly is not restarted here (that would kill your session), the theme shows at the next boot.
deploy_ly() {
  if ! rpm -q ly &>/dev/null; then
    log NOTICE "ly is not installed, skipping the login screen theme."
    return 0
  fi
  if [[ ! -f "$REPO_DIR/ly/config.ini" || ! -f "$REPO_DIR/ly/ly-palette" ]]; then
    log WARN "ly/ files not found in the repo, skipping the login screen theme."
    return 0
  fi
  if ! sudo -v; then
    log WARN "No sudo, skipping the login screen theme."
    return 0
  fi

  # Newer ly ships a template unit (ly@tty2), older ones a plain ly.service
  local dropin tty_arg tmp
  if systemctl cat ly@.service &>/dev/null; then
    dropin="/etc/systemd/system/ly@.service.d/r3dstar.conf"
    tty_arg='%I'
  else
    dropin="/etc/systemd/system/ly.service.d/r3dstar.conf"
    tty_arg="tty2"
  fi

  deploy_file_root "$REPO_DIR/ly/config.ini" /etc/ly/config.ini 644
  deploy_file_root "$REPO_DIR/ly/ly-palette" /usr/local/bin/ly-palette 755

  tmp=$(mktemp)
  printf '[Service]\nExecStartPre=-/usr/local/bin/ly-palette %s\n' "$tty_arg" >"$tmp"
  deploy_file_root "$tmp" "$dropin" 644
  rm -f "$tmp"

  # fresh SELinux labels for the files we just put in system paths
  sudo restorecon -R /etc/ly /usr/local/bin/ly-palette "$(dirname "$dropin")" 2>/dev/null || true
  sudo systemctl daemon-reload
  log SUCCESS "ly theme installed (shows at the next boot)."
}

deploy_configs() {
  local f
  deploy_file "$REPO_DIR/hypr/hyprland.lua" "$CONFIG_DIR/hypr/hyprland.lua" 644
  for f in "$REPO_DIR"/hypr/scripts/*; do
    deploy_file "$f" "$CONFIG_DIR/hypr/scripts/$(basename "$f")" 755
  done
  deploy_file "$REPO_DIR/waybar/config.jsonc" "$CONFIG_DIR/waybar/config.jsonc" 644
  deploy_file "$REPO_DIR/waybar/style.css" "$CONFIG_DIR/waybar/style.css" 644
  deploy_file "$REPO_DIR/ghostty/config" "$CONFIG_DIR/ghostty/config" 644
  deploy_file "$REPO_DIR/fuzzel/fuzzel.ini" "$CONFIG_DIR/fuzzel/fuzzel.ini" 644
  deploy_file "$REPO_DIR/mako/config" "$CONFIG_DIR/mako/config" 644
  deploy_file "$REPO_DIR/wallpaper.png" "$CONFIG_DIR/wallpaper.png" 644
  deploy_file "$REPO_DIR/fastfetch/dedsec.txt" "$CONFIG_DIR/fastfetch/dedsec.txt" 644
  deploy_template "$REPO_DIR/fastfetch/config.jsonc" "$CONFIG_DIR/fastfetch/config.jsonc" 644
  log SUCCESS "Config files installed to $CONFIG_DIR"
  if [[ "$OPT_LY" == true ]]; then
    deploy_ly
  fi
}

# ctf, lhost and doctor become normal commands (~/.local/bin is on PATH on Fedora)
link_bins() {
  local bin="$HOME/.local/bin" name target dst
  mkdir -p "$bin"
  for name in ctf lhost doctor; do
    target="$CONFIG_DIR/hypr/scripts/$name"
    dst="$bin/$name"
    [[ "$name" == "doctor" ]] && dst="$bin/dedsec-doctor"
    if [[ -e "$dst" && ! -L "$dst" ]]; then
      log WARN "$dst already exists and is not a link, leaving it alone."
      continue
    fi
    ln -sfn "$target" "$dst"
  done
  log SUCCESS "Commands linked in $bin: ctf, lhost, dedsec-doctor"
}

# Nerd Font symbols for the bar icons (per user, no root, safe to repeat)
install_font() {
  if "$CONFIG_DIR/hypr/scripts/nerd-font" >>"$LOG_FILE" 2>&1; then
    log SUCCESS "Nerd Font symbols ready (bar icons)."
  else
    log WARN "Could not install the Nerd Font symbols. Run nerd-font later (see $LOG_FILE)."
  fi
}

# Summary report
show_summary() {
  echo
  echo -e "${COLORS[CYAN]}╔════════════════════════════════════════╗${COLORS[NC]}"
  echo -e "${COLORS[CYAN]}║                SUMM4RY                 ║${COLORS[NC]}"
  echo -e "${COLORS[CYAN]}╚════════════════════════════════════════╝${COLORS[NC]}"
  echo

  log SUCCESS "Setup finished."
  echo
  log NOTICE "Next steps:"
  echo " • Log out and choose ${COLORS[BOLD]}Hyprland${COLORS[NC]} on the login screen"
  echo " • Or from a TTY run: start-hyprland"
  echo " • Press Super+/ for the keybind cheat sheet"
  echo " • Check everything with: dedsec-doctor"
  echo " • Errors after login? run: hyprctl configerrors"
  echo " • Terminal is ghostty (not in the Fedora repos, install it separately)"
  echo " • New CTF box: ctf <name> <ip>"
  echo " • ly theme (if ly is installed) shows at the next boot, tweak it in ly/config.ini"
  echo " • Clipboard history stores text you copy. Wipe it with Super+Shift+v after copying secrets"
  echo
  log INFO "Log file saved: $LOG_FILE"
}

# Main execution
main() {
  parse_args "$@"
  show_banner
  check_prerequisites

  if [[ "$OPT_PACKAGES" == true ]]; then
    install_hyprland || log WARN "Continuing without Hyprland, install it later and re-run."
    install_packages "$REPO_DIR/packages/fedora.txt" "desktop"
    if [[ "$OPT_GAMING" == true ]]; then
      install_packages "$REPO_DIR/packages/gaming.txt" "gaming"
    fi
    if [[ "$OPT_DEV" == true ]]; then
      install_packages "$REPO_DIR/packages/dev.txt" "dev"
    fi
  else
    log NOTICE "Skipping packages."
  fi

  deploy_configs
  link_bins
  if [[ "$OPT_FONTS" == true ]]; then
    install_font
  else
    log NOTICE "Skipping the Nerd Font download."
  fi
  show_summary
}

trap cleanup EXIT

# Only run when executed, so the functions can be sourced for testing
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
