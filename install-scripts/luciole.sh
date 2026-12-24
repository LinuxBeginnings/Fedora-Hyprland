#!/usr/bin/env bash
# ==================================================
#  KoolDots (2026)
#  Project URL: https://github.com/LinuxBeginnings
#  License: GNU GPLv3
#  SPDX-License-Identifier: GPL-3.0-or-later
# ==================================================
# 💫 https://github.com/KoolDots 💫 #
# Noctalia Luciole file manager install (Fedora)
# Docs: https://docs.noctalia.dev/luciole/installation/
# Luciole is not in the Fedora repositories. It ships from the third-party
# Terra repository (https://terrapkg.com), which this script enables first.

# Terra bootstrap: terra-release installs the signing key and /etc/yum.repos.d/terra.repo
TERRA_RELEASE_REPOFILE="/etc/yum.repos.d/terra.repo"
TERRA_REPO_QUERY="terra,https://repos.fyralabs.com/terra\$releasever"

## WARNING: DO NOT EDIT BEYOND THIS LINE IF YOU DON'T KNOW WHAT YOU ARE DOING! ##
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Change the working directory to the parent directory of the script
PARENT_DIR="$SCRIPT_DIR/.."
cd "$PARENT_DIR" || {
    echo "Failed to change directory to $PARENT_DIR"
    exit 1
}

# Source the global functions script
if ! source "$(dirname "$(readlink -f "$0")")/Global_functions.sh"; then
    echo "Failed to source Global_functions.sh"
    exit 1
fi

# Surface failures from `cmd | tee` instead of tee's exit status
set -o pipefail

# Set the name of the log file to include the current date and time
LOG="$LOG_DIR/install-$(date +%d-%H%M%S)_luciole.log"

# Terra publishes luciole for x86_64 and aarch64 only.
arch="$(uname -m)"
case "$arch" in
x86_64 | aarch64) ;;
*)
    echo "${WARN} Terra provides luciole for x86_64 and aarch64 only (host: ${arch}). Skipping Luciole." | tee -a "$LOG"
    exit 0
    ;;
esac

terra_repo_configured() {
    rpm -q terra-release &>/dev/null || [ -f "$TERRA_RELEASE_REPOFILE" ]
}

ensure_terra_repo() {
    if terra_repo_configured; then
        echo "${INFO} Terra repository is already configured." | tee -a "$LOG"
        return 0
    fi

    if [ "${DRY_RUN:-0}" = "1" ]; then
        echo "[DRY-RUN] sudo dnf install --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra\$releasever' terra-release" | tee -a "$LOG"
        return 0
    fi

    echo "${INFO} Enabling the ${YELLOW}Terra${RESET} repository (provides luciole)..." | tee -a "$LOG"
    prime_sudo || return 1
    # --nogpgcheck is only for the terra-release bootstrap: that package installs
    # the Terra signing key, so every package installed afterwards is verified.
    if ! sudo dnf install -y --nogpgcheck --repofrompath "$TERRA_REPO_QUERY" terra-release 2>&1 | tee -a "$LOG"; then
        echo "${ERROR} Failed to enable the Terra repository." | tee -a "$LOG"
        return 1
    fi
    return 0
}

install_luciole() {
    if rpm -q luciole &>/dev/null; then
        echo "${OK} ${YELLOW}Luciole${RESET} is already installed." | tee -a "$LOG"
        return 0
    fi

    if [ "${DRY_RUN:-0}" = "1" ]; then
        echo "[DRY-RUN] sudo dnf install -y luciole" | tee -a "$LOG"
        return 0
    fi

    if ! install_package luciole "$LOG"; then
        echo "${ERROR} Failed to install ${YELLOW}luciole${RESET}. See ${SKY_BLUE}$LOG${RESET}" | tee -a "$LOG"
        return 1
    fi

    if command -v luciole >/dev/null 2>&1; then
        local installed_ver=""
        installed_ver="$(luciole --version 2>/dev/null | head -n 1 || echo "installed")"
        echo "${OK} ${YELLOW}Luciole${RESET} is ready: ${GREEN}${installed_ver:-installed}${RESET}" | tee -a "$LOG"
    else
        echo "${WARN} Luciole was installed but is not found in PATH." | tee -a "$LOG"
    fi
    return 0
}

printf "\n%s - Installing ${SKY_BLUE}Noctalia Luciole file manager${RESET}...\n" "${NOTE}"

if ! ensure_terra_repo; then
    echo "${ERROR} Failed to configure the Terra repository for Luciole." | tee -a "$LOG"
    exit 1
fi

# Keep Terra from pulling its old ghostty split subpackages, which conflict
# with ghostty 1.4 from the scottames COPR
exclude_ghostty_from_terra

if ! install_luciole; then
    echo "${ERROR} Failed to install Luciole." | tee -a "$LOG"
    exit 1
fi

printf "\n%.0s" {1..1}
