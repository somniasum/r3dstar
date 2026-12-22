#!/usr/bin/env bash

# author: somniasum
# description: hyprland rice inspired by dedsec
# version: 0.2
#
# usage: ./install.sh [--no-packages] [--no-copr] [--no-fonts] [--no-greeter] [--gaming] [--dev] [--all] [-h]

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
readonly COPRS=("nett00n/hyprland" "acidburnmonkey/hyprland" "lionheartp/Hyprland" "ashbuk/Hyprland-Fedora")
# Quickshell is in the Fedora repos on 44 and up, this is the fallback
readonly QUICKSHELL_COPR="errornointernet/quickshell"

OPT_PACKAGES=true
OPT_COPR=true
OPT_FONTS=true
OPT_GREETER=true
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
  --no-greeter    do not install or set up the greetd login screen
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
        --no-greeter) OPT_GREETER=false ;;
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

# greetd + cage + Quickshell from packages/greeter.txt. Quickshell falls back to a COPR.
install_greeter_packages() {
    install_packages "$REPO_DIR/packages/greeter.txt" "greeter"

    if command -v quickshell &>/dev/null; then
        return 0
    fi
    if [[ "$OPT_COPR" == false ]]; then
        log WARN "quickshell is not in your repos and --no-copr was given, the login screen will be skipped."
        return 0
    fi

    log WARN "quickshell is not in the Fedora repos. It is available from the $QUICKSHELL_COPR COPR."
    log WARN "A COPR is built by a third party, you are trusting that maintainer."
    if ! prompt "Enable COPR $QUICKSHELL_COPR?"; then
        log NOTICE "Skipping quickshell, the login screen will be skipped."
        return 0
    fi
    run_with_progress "Installing dnf COPR support." sudo dnf install -y dnf5-plugins
    if run_with_progress "Enabling COPR $QUICKSHELL_COPR." sudo dnf copr enable -y "$QUICKSHELL_COPR" &&
        run_with_progress "Installing quickshell." sudo dnf install -y quickshell; then
        log SUCCESS "quickshell installed."
    else
        log WARN "quickshell install failed. Check the log file."
    fi
}

deploy_yazi() {
    local ydir="$REPO_DIR/yazi" f d
    if [[ ! -d "$ydir" ]]; then
        log WARN "yazi/ not found in the repo, skipping yazi."
        return 0
    fi

    for f in yazi.toml keymap.toml theme.toml init.lua r3dstar.tmTheme; do
        deploy_file "$ydir/$f" "$CONFIG_DIR/yazi/$f" 644
    done
    for d in "$ydir"/plugins/*; do
        [[ -f "$d/main.lua" ]] && deploy_file "$d/main.lua" "$CONFIG_DIR/yazi/plugins/$(basename "$d")/main.lua" 644
    done
    # Fedora's default ~/.bashrc sources every file in ~/.bashrc.d/
    deploy_file "$ydir/y.sh" "$HOME/.bashrc.d/r3dstar-yazi.sh" 644
    log SUCCESS "yazi config installed to $CONFIG_DIR/yazi (open a new shell, then run: y)"

    if ! command -v ya &>/dev/null; then
        log NOTICE "ya (yazi's package manager) not found, skipping the plugins."
        return 0
    fi
    local p
    for p in "${YAZI_PLUGINS[@]}"; do
        if [[ -d "$CONFIG_DIR/yazi/plugins/$p.yazi" ]]; then
            continue
        fi
        if run_with_progress "Installing yazi plugin $p." ya pkg add "yazi-rs/plugins:$p"; then
            log SUCCESS "yazi plugin $p installed."
        else
            log WARN "yazi plugin $p failed (needs git and internet). Run later: ya pkg add yazi-rs/plugins:$p"
        fi
    done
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

# greetd + Quickshell greeter (neo-login): greeter files, greetd config, group access, SELinux
# labels, graphical boot. greetd is not restarted here (that would kill your session), the
# login screen shows at the next boot.
deploy_greeter() {
    local gdir="$REPO_DIR/greetd" dest="/usr/local/share/neo-login" gu="" u f tmp

    if ! rpm -q greetd &>/dev/null || ! command -v cage &>/dev/null || ! command -v quickshell &>/dev/null; then
        log NOTICE "greetd, cage or quickshell is missing, skipping the login screen (re-run without --no-packages)."
        return 0
    fi
    if [[ ! -f "$gdir/shell.qml" || ! -f "$gdir/config.toml" ]]; then
        log WARN "greetd/ files not found in the repo, skipping the login screen."
        return 0
    fi
    if ! sudo -v; then
        log WARN "No sudo, skipping the login screen."
        return 0
    fi

    # Fedora's greetd package creates the user "greetd" (Arch: "greeter"). A wrong name here
    # means greetd cannot start the greeter.
    for u in greetd greeter; do
        if getent passwd "$u" &>/dev/null; then
            gu="$u"
            break
        fi
    done
    if [[ -z "$gu" ]]; then
        log WARN "No greetd user found (is the greetd package complete?), skipping the login screen."
        return 0
    fi

    for f in shell.qml config.json; do
        deploy_file_root "$gdir/$f" "$dest/$f" 644
    done
    for f in "$gdir"/fonts/*; do
        deploy_file_root "$f" "$dest/fonts/$(basename "$f")" 644
    done

    tmp=$(mktemp)
    sed "s|@GREETD_USER@|$gu|g" "$gdir/config.toml" >"$tmp"
    deploy_file_root "$tmp" /etc/greetd/config.toml 644
    rm -f "$tmp"

    # cage needs the graphics device, a missing group is a classic black screen
    # shellcheck disable=SC2024
    sudo usermod -aG video "$gu" >>"$LOG_FILE" 2>&1 || log WARN "Could not add $gu to the video group."

    # SELinux labels for what we put in /usr/local and /etc
    sudo restorecon -R "$dest" /etc/greetd /etc/neo-login 2>/dev/null || true

    # Minimal installs boot to multi-user.target, where no display manager starts
    # shellcheck disable=SC2024
    sudo systemctl set-default graphical.target >>"$LOG_FILE" 2>&1
    # Two display managers fight over the screen (and both claim display-manager.service)
    local dm
    for dm in gdm sddm lightdm ly@tty2 ly; do
        if systemctl is-enabled --quiet "$dm.service" 2>/dev/null; then
            log NOTICE "Disabling $dm, greetd replaces it."
            # shellcheck disable=SC2024
            sudo systemctl disable "$dm.service" >>"$LOG_FILE" 2>&1
        fi
    done

    # shellcheck disable=SC2024
    if ! sudo systemctl enable greetd.service >>"$LOG_FILE" 2>&1; then
        log WARN "Could not enable greetd. Check the log file."
        return 0
    fi
    log SUCCESS "Login screen installed (greetd as $gu, shows at the next boot)."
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
    if [[ "$OPT_GREETER" == true ]]; then
        deploy_greeter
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
    echo " • Login screen (greetd + neo-login) shows at the next boot, edit it in greetd/shell.qml"
    echo "   Try it in a window first: cage -s -- env QT_QPA_PLATFORM=wayland quickshell -p /usr/local/share/neo-login"
    echo "   (demo password: open, Esc quits). Login problems: journalctl -u greetd -b, Ctrl+Alt+F3 for a TTY"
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
        if [[ "$OPT_GREETER" == true ]]; then
            install_greeter_packages
        fi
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
