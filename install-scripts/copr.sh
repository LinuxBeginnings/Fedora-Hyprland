#!/bin/bash
# ==================================================
#  KoolDots (2026)
#  Project URL: https://github.com/LinuxBeginnings
#  License: GNU GPLv3
#  SPDX-License-Identifier: GPL-3.0-or-later
# ==================================================
# 💫 https://github.com/KoolDots 💫 #
# COPR repo and tweaking of dnf #

# COPR Repos and packages needed from them
# solopasha/hyprland - most packages
# erikreider/SwayNotificationCenter swaync
# errornointernet/packages - wallust ONLY
# tofik/nwg-shell - nwg-displays ONLY

# List of COPR repositories to be added and enabled
# solopasha/hyprland   # No longer getting updated
# Replaced with sdegler/hypr-test 11/21/2025
# Replaced sdegler/hypr-test with lionheartp/Hyprland  11/24/25
# Replaced  lionheartp/Hyprland  with updated sdegler/hyprland COPR
#  Sdegler supports RAWHIDE and Fedora 43

COPR_REPOS=(
    sdegler/hyprland
    erikreider/SwayNotificationCenter
    errornointernet/packages
    tofik/nwg-shell
    # alternateved/eza removed: eza is back in the official Fedora repos (rust-eza)
    # and the COPR has no builds for newer Fedora releases (404 repomd.xml)
    lihaohong/yazi
    opuk/bottom
    atim/lazygit
    atim/lazydocker
    atim/starship
    wezfurlong/wezterm-nightly
    scottames/ghostty
    scottames/awww
    yorickpeterse/stylua
)

## WARNING: DO NOT EDIT BEYOND THIS LINE IF YOU DON'T KNOW WHAT YOU ARE DOING! ##
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Change the working directory to the parent directory of the script
PARENT_DIR="$SCRIPT_DIR/.."
cd "$PARENT_DIR" || {
    echo "${ERROR} Failed to change directory to $PARENT_DIR"
    exit 1
}

# Source the global functions script
if ! source "$(dirname "$(readlink -f "$0")")/Global_functions.sh"; then
    echo "Failed to source Global_functions.sh"
    exit 1
fi

# Set the name of the log file
LOG="$LOG_DIR/install-$(date +%d-%H%M%S)_copr.log"

# Function to add dnf config if not present
add_config_if_not_present() {
    local file="$1"
    local config="$2"
    grep -qF "$config" "$file" || echo "$config" | sudo tee -a "$file" >/dev/null
}

# Check and add configuration settings to /etc/dnf/dnf.conf
add_config_if_not_present "/etc/dnf/dnf.conf" "max_parallel_downloads=5"
add_config_if_not_present "/etc/dnf/dnf.conf" "fastestmirror=True"
add_config_if_not_present "/etc/dnf/dnf.conf" "defaultyes=True"

# Enable RPM Fusion repositories
printf "%s - Enabling ${SKY_BLUE}RPM Fusion${RESET} repositories...\n" "${NOTE}"
if ! sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm" >> "$LOG" 2>&1; then
    printf "%s - Failed to enable RPM Fusion repositories. See %s\n" "${ERROR}" "$LOG"
    exit 1
fi

# Remove the obsolete alternateved/eza COPR if a previous install enabled it,
# otherwise dnf keeps failing on its missing repodata
if sudo dnf copr list 2>/dev/null | grep -q "alternateved/eza"; then
    printf "%s - Removing obsolete ${SKY_BLUE}%s${RESET} COPR...\n" "${NOTE}" "alternateved/eza"
    sudo dnf copr remove -y "alternateved/eza" >> "$LOG" 2>&1 || true
fi

# Enable COPR Repositories
for repo in "${COPR_REPOS[@]}"; do
    printf "%s - Enabling ${SKY_BLUE}%s${RESET}...\n" "${NOTE}" "$repo"
    if ! sudo dnf copr enable -y "$repo" >> "$LOG" 2>&1; then
        printf "%s - Failed to enable necessary copr repo: %s (see %s)\n" "${ERROR}" "$repo" "$LOG"
        exit 1
    fi
done

printf "\n%.0s" {1..1}

# Limit package installation to specific packages from certain COPRs
declare -A COPR_PACKAGE_LIMITS=(
    ["errornointernet/packages"]="wallust"
    ["tofik/nwg-shell"]="nwg-displays"
)

# Function to modify repo files to restrict package installation
restrict_copr_packages() {
    local repo="$1"
    local package="$2"
    local repo_file="/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:${repo//\//:}.repo"

    if [ -f "$repo_file" ]; then
        if grep -q "^includepkgs=$package$" "$repo_file"; then
            echo "${NOTE} Package restriction already exists for ${YELLOW}$repo${RESET}."
        else
            echo "includepkgs=$package" | sudo tee -a "$repo_file" >/dev/null
            echo "${OK} Restricting ${YELLOW}$repo${RESET} to only install ${MAGENTA}$package${RESET}."
        fi
    else
        echo "${WARN} Repo file not found: $repo_file"
    fi
}

# Apply package restrictions
for repo in "${!COPR_PACKAGE_LIMITS[@]}"; do
    restrict_copr_packages "$repo" "${COPR_PACKAGE_LIMITS[$repo]}"
done

printf "\n%.0s" {1..1}

# ghostty 1.4 bundles the files that older 1.3 builds shipped in separate
# subpackages (installed from the Terra repo as weak dependencies). Terra
# still offers those 1.3.1 subpackages, and they conflict with the new
# ghostty package, so exclude them from Terra and remove them first.
exclude_ghostty_from_terra
was_ghostty_installed=false
rpm -q ghostty &>/dev/null && was_ghostty_installed=true
stale_ghostty=()
for subpkg in ghostty-terminfo ghostty-bash-completion ghostty-zsh-completion ghostty-shell-integration ghostty-fish-completion; do
    if rpm -q "$subpkg" &>/dev/null; then
        stale_ghostty+=("$subpkg")
    fi
done
if [ ${#stale_ghostty[@]} -gt 0 ]; then
    printf "%s - Removing old ghostty split packages: %s\n" "${NOTE}" "${stale_ghostty[*]}"
    sudo dnf remove -y "${stale_ghostty[@]}" >> "$LOG" 2>&1 || true
fi
# Removing a required subpackage can also remove ghostty itself
if [ "$was_ghostty_installed" = "true" ] && ! rpm -q ghostty &>/dev/null; then
    sudo dnf install -y ghostty >> "$LOG" 2>&1 || true
fi

# Update package cache and install packages
if ! sudo dnf update -y >> "$LOG" 2>&1; then
    printf "%s - dnf update failed. See %s\n" "${WARN}" "$LOG"
fi

printf "\n%.0s" {1..2}
