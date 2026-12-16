#!/usr/bin/env bash

# author: somniasum
# description: Fedora Minimal -> r3dstar. Base system, Hyprland, ly login screen, then the rice.
# version: 0.1
#
# usage: ./bootstrap.sh [--no-rpmfusion] [--no-brave] [--no-ghostty] [--no-kernel] [--no-gaming] [--no-dev] [--no-rice] [-h]
#
# Run it as your normal user (the one you made in the installer, with "administrator" ticked).
# Pin a Hyprland COPR with: HYPR_COPR=acidburnmonkey/hyprland ./bootstrap.sh

set -u

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
readonly RICE_URL="https://github.com/somniasum/r3dstar"
readonly RICE_DIR="$HOME/r3dstar"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
readonly TIMESTAMP
LOG_FILE="/tmp/bootstrap_${TIMESTAMP}.log"
readonly LOG_FILE
# Third-party COPRs, tried in order (Fedora does not ship Hyprland itself)
readonly HYPR_COPRS=("nett00n/hyprland" "acidburnmonkey/hyprland" "lionheartp/Hyprland" "ashbuk/Hyprland-Fedora")
readonly GHOSTTY_COPR="scottames/ghostty"
readonly KERNEL_COPR="bieszczaders/kernel-cachyos"
readonly BRAVE_REPO="https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo"

OPT_RPMFUSION=true
OPT_BRAVE=true
OPT_GHOSTTY=true
OPT_KERNEL=true
OPT_GAMING=true
OPT_DEV=true
OPT_RICE=true
SUDO_PID=""
FEDORA_VER=""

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
║            r3dstar bootstrap           ║
║          fedora minimal -> rice        ║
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
  [[ "$response" =~ ^[Yy]$ || -z "$response" ]]
}

usage() {
  cat <<EOF
Usage: ./bootstrap.sh [options]

  --no-rpmfusion  skip RPM Fusion (also skips the Intel media driver and full ffmpeg)
  --no-brave      skip Brave Origin (hyprland.lua launches it with Super+w)
  --no-ghostty    skip Ghostty (hyprland.lua uses it as the terminal)
  --no-kernel     skip the CachyOS kernel (the Fedora kernel stays either way)
  --no-gaming     do not pass --gaming to the r3dstar installer
  --no-dev        do not pass --dev to the r3dstar installer
  --no-rice       stop after the base system, Hyprland and ly
  -h, --help      show this help

Env: HYPR_COPR=user/project   use this COPR for Hyprland instead of the built-in list
EOF
}

parse_args() {
  while (($#)); do
    case "$1" in
    --no-rpmfusion) OPT_RPMFUSION=false ;;
    --no-brave) OPT_BRAVE=false ;;
    --no-ghostty) OPT_GHOSTTY=false ;;
    --no-kernel) OPT_KERNEL=false ;;
    --no-gaming) OPT_GAMING=false ;;
    --no-dev) OPT_DEV=false ;;
    --no-rice) OPT_RICE=false ;;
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
  FEDORA_VER="$(rpm -E %fedora)"

  if ! sudo -v; then
    log_error "Use sudo. Was your user made an administrator in the installer?"
    exit 1
  fi
  # keep sudo alive during long installs
  (while true; do
    sudo -n true 2>/dev/null
    sleep 50
    kill -0 "$$" 2>/dev/null || exit
  done) &
  SUDO_PID=$!

  if ! curl -fsSI --max-time 10 https://fedoraproject.org >/dev/null 2>&1; then
    log_error "No internet. For wifi run: nmtui"
    exit 1
  fi

  log SUCCESS "Prerequisites checked (Fedora $FEDORA_VER)."
}

# Faster downloads, then a full update (Minimal installs come from the ISO's package set)
prepare_system() {
  if ! grep -q '^max_parallel_downloads' /etc/dnf/dnf.conf 2>/dev/null; then
    sudo sed -i '/^\[main\]/a max_parallel_downloads=10' /etc/dnf/dnf.conf
  fi
  run_with_progress "Updating the system (this can take a while)." sudo dnf upgrade -y --refresh ||
    log WARN "System update had problems. Check the log file."
}

# RPM Fusion: intel-media-driver (hardware video decode) and full ffmpeg live here
enable_rpmfusion() {
  if rpm -q rpmfusion-free-release rpmfusion-nonfree-release &>/dev/null; then
    log SUCCESS "RPM Fusion already enabled."
    return 0
  fi
  local base="https://mirrors.rpmfusion.org"
  if run_with_progress "Enabling RPM Fusion (free + nonfree)." sudo dnf install -y \
    "$base/free/fedora/rpmfusion-free-release-${FEDORA_VER}.noarch.rpm" \
    "$base/nonfree/fedora/rpmfusion-nonfree-release-${FEDORA_VER}.noarch.rpm"; then
    log SUCCESS "RPM Fusion enabled."
  else
    log WARN "Could not enable RPM Fusion. Skipping the Intel media driver and full ffmpeg."
    OPT_RPMFUSION=false
  fi
}

# Everything a Minimal install is missing before Hyprland and the rice make sense
install_base() {
  local -a pkgs=(
    # tools the installers and rice scripts use
    dnf5-plugins git curl wget unzip tar xz which rsync bash-completion
    # boot tooling for the kernel step
    grubby mokutil
    # network (nmtui for wifi) and the VPN you need for CTF boxes
    NetworkManager NetworkManager-wifi NetworkManager-tui NetworkManager-openvpn openvpn
    # audio (wpctl in the keybinds comes from wireplumber)
    pipewire pipewire-alsa pipewire-pulseaudio wireplumber alsa-utils
    # session plumbing
    polkit xdg-user-dirs xdg-utils xdg-desktop-portal xdg-desktop-portal-gtk
    # graphics, Intel iGPU (hyprland.lua sets LIBVA_DRIVER_NAME=iHD)
    mesa-dri-drivers mesa-vulkan-drivers vulkan-loader libva-utils linux-firmware
    # toolkits and fonts (Minimal ships almost no fonts)
    qt5-qtwayland qt6-qtwayland fontconfig google-noto-sans-fonts google-noto-color-emoji-fonts
    # bar and game mode helpers
    power-profiles-daemon lm_sensors pciutils usbutils
  )
  if run_with_progress "Installing base packages (${#pkgs[@]})." sudo dnf install -y --skip-unavailable "${pkgs[@]}"; then
    log SUCCESS "Base packages installed."
  else
    log WARN "Some base packages failed. Check the log file."
  fi
  xdg-user-dirs-update 2>/dev/null || true
  # shellcheck disable=SC2024
  sudo systemctl enable --now NetworkManager.service >>"$LOG_FILE" 2>&1 || true
}

install_media() {
  run_with_progress "Installing the Intel media driver (VA-API)." \
    sudo dnf install -y --skip-unavailable intel-media-driver ||
    log WARN "intel-media-driver failed. Check the log file."
  # swaps Fedora's limited ffmpeg-free for the full one if it is installed
  run_with_progress "Installing full ffmpeg." sudo dnf install -y --allowerasing ffmpeg ||
    log WARN "ffmpeg install failed. mpv and others will lack some codecs."
}

# Is Hyprland installable from the repos we have enabled right now?
hyprland_available() {
  [[ -n "$(dnf repoquery --quiet hyprland 2>/dev/null)" ]]
}

install_hyprland() {
  if rpm -q hyprland &>/dev/null; then
    log SUCCESS "Hyprland already installed ($(rpm -q hyprland))."
    return 0
  fi

  if ! hyprland_available; then
    local -a coprs=("${HYPR_COPRS[@]}")
    [[ -n "${HYPR_COPR:-}" ]] && coprs=("$HYPR_COPR")

    log WARN "Hyprland is not in the Fedora repos, trying COPRs: ${coprs[*]}"
    log WARN "A COPR is built by a third party, you are trusting that maintainer."

    local copr found=false
    for copr in "${coprs[@]}"; do
      if run_with_progress "Enabling COPR $copr." sudo dnf copr enable -y "$copr" && hyprland_available; then
        log SUCCESS "Using COPR $copr."
        found=true
        break
      fi
      log WARN "$copr has no Hyprland build for Fedora $FEDORA_VER, disabling it."
      # shellcheck disable=SC2024
      sudo dnf copr disable -y "$copr" >>"$LOG_FILE" 2>&1
    done

    if [[ "$found" == false ]]; then
      log_error "No Hyprland package found for Fedora $FEDORA_VER."
      log_error "Check https://copr.fedorainfracloud.org for a build, then re-run."
      return 1
    fi
  fi

  if run_with_progress "Installing Hyprland." sudo dnf install -y --skip-unavailable hyprland xdg-desktop-portal-hyprland; then
    log SUCCESS "Hyprland installed ($(rpm -q hyprland 2>/dev/null))."
  else
    log_error "Hyprland install failed. Check the log file."
    return 1
  fi
}

# ly: TUI display manager, lives in the Fedora repos. It runs on tty2.
install_ly() {
  if ! run_with_progress "Installing ly." sudo dnf install -y ly; then
    log_error "ly install failed. Check the log file."
    return 1
  fi

  # Minimal installs boot to multi-user.target, a display manager needs graphical
  run_with_progress "Booting to the graphical target." sudo systemctl set-default graphical.target

  # Two display managers fight over the screen
  local dm
  for dm in gdm sddm lightdm; do
    if systemctl is-enabled --quiet "$dm.service" 2>/dev/null; then
      run_with_progress "Disabling $dm." sudo systemctl disable "$dm.service"
    fi
  done

  # ly takes tty2, so getty must not
  run_with_progress "Freeing tty2 from getty." sudo systemctl disable getty@tty2.service

  # Newer ly ships a template unit (ly@tty2), older ones a plain ly.service
  local unit="ly.service"
  systemctl cat ly@.service &>/dev/null && unit="ly@tty2.service"

  if run_with_progress "Enabling $unit." sudo systemctl enable "$unit"; then
    log SUCCESS "ly will start on the next boot ($unit)."
  else
    log_error "Could not enable $unit. Check the log file."
    return 1
  fi

  # enable permissions
  sudo chmod 755 /etc/ly/setup.sh /etc/ly/startup.sh 
}

install_brave() {
  if rpm -q brave-origin &>/dev/null; then
    log SUCCESS "Brave Origin already installed."
    return 0
  fi
  if [[ ! -f /etc/yum.repos.d/brave-browser.repo ]]; then
    run_with_progress "Adding the Brave repo." sudo dnf config-manager addrepo --from-repofile="$BRAVE_REPO" ||
      {
        log WARN "Could not add the Brave repo. Change 'browser' in hyprland.lua to what you use."
        return 1
      }
  fi
  if run_with_progress "Installing Brave Origin." sudo dnf install -y brave-origin; then
    log SUCCESS "Brave Origin installed."
  else
    log WARN "Brave Origin failed. Change 'browser' in hyprland.lua to what you use."
  fi
}

# Ghostty is not in the Fedora repos, so it comes from a COPR too
install_ghostty() {
  if rpm -q ghostty &>/dev/null; then
    log SUCCESS "Ghostty already installed."
    return 0
  fi
  if run_with_progress "Enabling COPR $GHOSTTY_COPR." sudo dnf copr enable -y "$GHOSTTY_COPR" &&
    run_with_progress "Installing Ghostty." sudo dnf install -y ghostty; then
    log SUCCESS "Ghostty installed."
  else
    log WARN "Ghostty failed (no build for Fedora $FEDORA_VER yet?). Install a terminal and edit hyprland.lua."
  fi
}

# CachyOS kernel (BORE scheduler, x86-64-v3 build) next to the Fedora kernel.
# The Fedora kernel stays installed, so you can always pick it in the boot menu.
install_cachyos_kernel() {
  if rpm -q kernel-cachyos &>/dev/null || rpm -q kernel-cachyos-lts &>/dev/null; then
    log SUCCESS "A CachyOS kernel is already installed."
    return 0
  fi

  # The CachyOS kernel is not signed with a key your firmware trusts
  if mokutil --sb-state 2>/dev/null | grep -q 'SecureBoot enabled'; then
    log_error "Secure Boot is on, the CachyOS kernel would not boot. Turn it off in the firmware and re-run."
    return 1
  fi

  # The default kernel is built for x86-64-v3 (AVX2 and friends), on an older CPU it will not boot
  local -a pkgs=(kernel-cachyos kernel-cachyos-devel-matched)
  if ! /lib64/ld-linux-x86-64.so.2 --help 2>/dev/null | grep -q 'x86-64-v3 (supported, searched)'; then
    log WARN "This CPU does not support x86-64-v3, using the LTS kernel instead."
    pkgs=(kernel-cachyos-lts kernel-cachyos-lts-devel-matched)
  fi

  if ! run_with_progress "Enabling COPR $KERNEL_COPR." sudo dnf copr enable -y "$KERNEL_COPR"; then
    log_error "Could not enable $KERNEL_COPR (no build for Fedora $FEDORA_VER?)."
    return 1
  fi
  if ! run_with_progress "Installing ${pkgs[*]} (big download)." sudo dnf install -y "${pkgs[@]}"; then
    log_error "CachyOS kernel install failed. Check the log file."
    return 1
  fi

  # SELinux must allow the kernel to load its modules
  run_with_progress "Allowing SELinux kernel module loading." sudo setsebool -P domain_kernel_load_modules on ||
    log WARN "setsebool failed, run it by hand: sudo setsebool -P domain_kernel_load_modules on"

  # Boot it by default (a Fedora kernel update will take the default back, see the summary)
  local vmlinuz
  vmlinuz="$(find /boot -maxdepth 1 -name 'vmlinuz-*cachyos*' 2>/dev/null | sort -V | tail -n1)"
  if [[ -n "$vmlinuz" ]] && run_with_progress "Making $(basename "$vmlinuz") the default." sudo grubby --set-default "$vmlinuz"; then
    log SUCCESS "CachyOS kernel installed and set as default."
  else
    log WARN "CachyOS kernel installed, but could not set it as default. Pick it in the boot menu."
  fi
}

# Hand over to the repo's own installer (it deploys the configs, scripts and font)
run_rice() {
  local dir
  if [[ -f "$SCRIPT_DIR/install.sh" && -f "$SCRIPT_DIR/hypr/hyprland.lua" ]]; then
    dir="$SCRIPT_DIR"
  else
    if [[ -d "$RICE_DIR/.git" ]]; then
      run_with_progress "Updating $RICE_DIR." git -C "$RICE_DIR" pull --ff-only
    else
      run_with_progress "Cloning r3dstar to $RICE_DIR." git clone "$RICE_URL" "$RICE_DIR" || {
        log_error "Clone failed. Check the log file."
        return 1
      }
    fi
    dir="$RICE_DIR"
  fi

  # --no-copr: this script already took care of Hyprland
  local -a flags=(--no-copr)
  [[ "$OPT_GAMING" == true ]] && flags+=(--gaming)
  [[ "$OPT_DEV" == true ]] && flags+=(--dev)

  log NOTICE "Running r3dstar install.sh ${flags[*]}"
  (cd "$dir" && bash ./install.sh "${flags[@]}")
}

show_summary() {
  echo
  echo -e "${COLORS[CYAN]}╔════════════════════════════════════════╗${COLORS[NC]}"
  echo -e "${COLORS[CYAN]}║                SUMM4RY                 ║${COLORS[NC]}"
  echo -e "${COLORS[CYAN]}╚════════════════════════════════════════╝${COLORS[NC]}"
  echo

  log SUCCESS "Bootstrap finished."
  echo
  log NOTICE "Next steps:"
  echo " • Reboot. ly shows up on tty2 (press Ctrl+Alt+F2 if you land on a text login)"
  echo " • Pick ${COLORS[BOLD]}Hyprland${COLORS[NC]} in ly with the arrow keys, then log in"
  echo " • Errors after login? run: hyprctl configerrors"
  echo " • Login drops you back to ly? SELinux: sudo ausearch -m avc -ts recent"
  echo " • ly config: /etc/ly/config.ini (themed from ly/config.ini in the repo)"
  echo " • After the reboot check the kernel with: uname -r (it should say cachyos)"
  echo " • A Fedora kernel update takes the default back, switch with: sudo grubby --set-default /boot/vmlinuz-<cachyos version>"
  echo
  log INFO "Log file saved: $LOG_FILE"
}

# Main execution
main() {
  parse_args "$@"
  show_banner
  check_prerequisites

  prepare_system
  [[ "$OPT_RPMFUSION" == true ]] && enable_rpmfusion
  install_base
  [[ "$OPT_RPMFUSION" == true ]] && install_media
  install_hyprland || log WARN "Continuing without Hyprland, install it later and re-run."
  install_ly || log WARN "Continuing without ly, you can start Hyprland from a TTY with: start-hyprland"
  [[ "$OPT_GHOSTTY" == true ]] && install_ghostty
  [[ "$OPT_BRAVE" == true ]] && install_brave
  if [[ "$OPT_KERNEL" == true ]]; then
    install_cachyos_kernel || log WARN "Continuing on the Fedora kernel."
  fi

  if [[ "$OPT_RICE" == true ]]; then
    run_rice || log WARN "The rice install had problems. Re-run: cd $RICE_DIR && ./install.sh --all"
  else
    log NOTICE "Skipping the rice."
  fi

  show_summary
  if prompt "Reboot now?"; then
    sudo systemctl reboot
  fi
}

trap cleanup EXIT

# Only run when executed, so the functions can be sourced for testing
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
