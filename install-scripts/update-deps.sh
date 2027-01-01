#!/usr/bin/env bash
# ==================================================
#  KoolDots (2026)
#  Project URL: https://github.com/LinuxBeginnings
#  License: GNU GPLv3
#  SPDX-License-Identifier: GPL-3.0-or-later
# ==================================================
# 💫 https://github.com/LinuxBeginnings 💫 #
# Update dependencies and summarize results

usage() {
  cat <<'EOF'
Usage: install-scripts/update-deps.sh [options]

Options:
  -d, --dry-run           Print scripts that would run, then exit.
  -p, --pre-cleanup       Run 0*-pre-cleanup.sh if present.
  -h, --help              Show this help and exit.

Env overrides:
  DEPENDENCIES_SCRIPT     Path to dependencies script
  PACKAGES_SCRIPT         Path to packages script
  LUCIOLE_SCRIPT          Path to Noctalia Luciole script
  WITTY_SCRIPT            Path to Witty terminal script
  CHECK_SCRIPT            Path to final check script
EOF
}

DRY_RUN=0
INCLUDE_PRE_CLEANUP=0

while [ $# -gt 0 ]; do
  case "$1" in
  -d|--dry-run)
    DRY_RUN=1
    shift
    ;;
  -p|--pre-cleanup)
    INCLUDE_PRE_CLEANUP=1
    shift
    ;;
  -h|--help)
    usage
    exit 0
    ;;
  *)
    echo "Unknown option: $1"
    usage
    exit 1
    ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARENT_DIR="$SCRIPT_DIR/.."
LOG_DIR="$PARENT_DIR/Install-Logs"
EZA_COPR="alternateved/eza"
EZA_COPR_REPO_FILE="/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:alternateved:eza.repo"
# eza returned to the official Fedora repositories (rust-eza) in Fedora 43
EZA_FEDORA_MIN=43
TERRA_REPO_FILE="/etc/yum.repos.d/terra.repo"
# Newer terra-release packages (Fedora 46 / Rawhide) ship the repo file under
# /usr/share/dnf5/repos.d/ and take overrides from /etc/dnf/repos.override.d/
TERRA_DNF5_REPO_FILE="/usr/share/dnf5/repos.d/terra.repo"
TERRA_OVERRIDE_FILE="/etc/dnf/repos.override.d/terra-ghostty-exclude.repo"
# ghostty 1.4 bundles the files these older 1.3 split subpackages ship
GHOSTTY_SPLIT_PKGS=(ghostty-terminfo ghostty-bash-completion ghostty-zsh-completion ghostty-shell-integration ghostty-fish-completion)

mkdir -p "$LOG_DIR"
cd "$PARENT_DIR" || {
  echo "Failed to change directory to $PARENT_DIR"
  exit 1
}

mapfile -t scripts < <(ls "$SCRIPT_DIR"/0*-*.sh 2>/dev/null | sort)

pick_script() {
  local pattern="$1"
  local s
  for s in "${scripts[@]}"; do
    case "$s" in
      *"$pattern"*) echo "$s"; return 0 ;;
    esac
  done
  return 1
}

DEPENDENCIES_SCRIPT="${DEPENDENCIES_SCRIPT:-$(pick_script "dependencies" || pick_script "base")}"
PACKAGES_SCRIPT="${PACKAGES_SCRIPT:-$(pick_script "hypr-pkgs" || pick_script "pkgs")}"
CHECK_SCRIPT="${CHECK_SCRIPT:-$(pick_script "Final-Check" || pick_script "Final")}"
LUCIOLE_SCRIPT="${LUCIOLE_SCRIPT:-$SCRIPT_DIR/luciole.sh}"
WITTY_SCRIPT="${WITTY_SCRIPT:-$SCRIPT_DIR/install-witty-terminal.sh}"
PRE_CLEANUP_SCRIPT="$(pick_script "pre-cleanup" || true)"

if [ -n "$DEPENDENCIES_SCRIPT" ] && [ ! -f "$DEPENDENCIES_SCRIPT" ]; then
  echo "Script not found: $DEPENDENCIES_SCRIPT"
  exit 1
fi
if [ -n "$PACKAGES_SCRIPT" ] && [ ! -f "$PACKAGES_SCRIPT" ]; then
  echo "Script not found: $PACKAGES_SCRIPT"
  exit 1
fi
if [ -n "$CHECK_SCRIPT" ] && [ ! -f "$CHECK_SCRIPT" ]; then
  echo "Script not found: $CHECK_SCRIPT"
  exit 1
fi
if [ -n "$LUCIOLE_SCRIPT" ] && [ ! -f "$LUCIOLE_SCRIPT" ]; then
  echo "Script not found: $LUCIOLE_SCRIPT"
  exit 1
fi
if [ -n "$WITTY_SCRIPT" ] && [ ! -f "$WITTY_SCRIPT" ]; then
  echo "Script not found: $WITTY_SCRIPT"
  exit 1
fi
if [ "$INCLUDE_PRE_CLEANUP" -eq 1 ] && [ -n "$PRE_CLEANUP_SCRIPT" ] && [ ! -f "$PRE_CLEANUP_SCRIPT" ]; then
  echo "Script not found: $PRE_CLEANUP_SCRIPT"
  exit 1
fi

is_foot_installed() {
  command -v foot >/dev/null 2>&1 && {
    if command -v rpm >/dev/null 2>&1; then
      rpm -q foot-themes &>/dev/null
    else
      [ -d /usr/share/foot/themes ]
    fi
  }
}

fedora_eza_available() {
  local ver
  ver="$(rpm -E %fedora 2>/dev/null)"
  [[ "$ver" =~ ^[0-9]+$ ]] && [ "$ver" -ge "$EZA_FEDORA_MIN" ]
}

# Remove the obsolete alternateved/eza COPR when eza is in the official Fedora
# repos, and make sure eza is installed from there instead of the COPR.
ensure_eza_from_fedora() {
  if ! fedora_eza_available; then
    echo "eza is only in the official Fedora repos from Fedora ${EZA_FEDORA_MIN} onward; keeping ${EZA_COPR} on Fedora $(rpm -E %fedora 2>/dev/null)."
    return 0
  fi

  if sudo dnf copr list 2>/dev/null | grep -q "$EZA_COPR"; then
    echo "Removing obsolete COPR repository: $EZA_COPR"
    if ! sudo dnf copr remove -y "$EZA_COPR"; then
      echo "Failed to remove COPR repository: $EZA_COPR"
      return 1
    fi
  fi
  if [ -f "$EZA_COPR_REPO_FILE" ]; then
    sudo rm -f "$EZA_COPR_REPO_FILE"
  fi

  if ! rpm -q eza >/dev/null 2>&1; then
    echo "Installing eza from the Fedora repository"
    if ! sudo dnf install -y eza; then
      echo "Failed to install eza from the Fedora repository"
      return 1
    fi
  elif rpm -q --qf '%{VENDOR}\n' eza 2>/dev/null | grep -qi 'copr'; then
    echo "Replacing COPR eza with the Fedora repository package"
    if ! sudo dnf distro-sync -y eza; then
      echo "Failed to replace eza with the Fedora repository package"
      return 1
    fi
  else
    echo "eza is installed from the Fedora repository"
  fi
  return 0
}

# The Terra repo ships ghostty 1.3.1 split subpackages that conflict with
# ghostty 1.4. Terra declares them as Supplements for ghostty, so dnf pulls them
# back as weak dependencies. Exclude ghostty from Terra and remove the stale
# split subpackages.
ghostty_excluded_from_terra() {
  { [ -f "$TERRA_REPO_FILE" ] && grep -q '^excludepkgs=.*ghostty' "$TERRA_REPO_FILE" 2>/dev/null; } ||
    { [ -f "$TERRA_DNF5_REPO_FILE" ] && grep -q '^excludepkgs=.*ghostty' "$TERRA_OVERRIDE_FILE" 2>/dev/null; }
}

exclude_ghostty_from_terra() {
  if [ ! -f "$TERRA_REPO_FILE" ] && [ ! -f "$TERRA_DNF5_REPO_FILE" ]; then
    echo "Terra repo not present; nothing to exclude"
    return 0
  fi

  if [ -f "$TERRA_REPO_FILE" ]; then
    if grep -q '^excludepkgs=.*ghostty' "$TERRA_REPO_FILE" 2>/dev/null; then
      echo "ghostty packages are already excluded from Terra"
    else
      echo "Excluding ghostty packages from the Terra repository"
      if ! sudo awk '
        /^\[/ { in_terra = ($0 == "[terra]") }
        { print }
        in_terra && !added { print "excludepkgs=ghostty*"; added = 1 }
      ' "$TERRA_REPO_FILE" | sudo tee "$TERRA_REPO_FILE.tmp" >/dev/null; then
        echo "Failed to update $TERRA_REPO_FILE"
        return 1
      fi
      if ! sudo mv "$TERRA_REPO_FILE.tmp" "$TERRA_REPO_FILE"; then
        echo "Failed to replace $TERRA_REPO_FILE"
        return 1
      fi
    fi
  fi

  if [ -f "$TERRA_DNF5_REPO_FILE" ]; then
    if grep -q '^excludepkgs=.*ghostty' "$TERRA_OVERRIDE_FILE" 2>/dev/null; then
      echo "ghostty packages are already excluded from Terra"
    else
      echo "Excluding ghostty packages from the Terra repository"
      if ! sudo mkdir -p "$(dirname "$TERRA_OVERRIDE_FILE")"; then
        echo "Failed to create $(dirname "$TERRA_OVERRIDE_FILE")"
        return 1
      fi
      if ! printf '[terra]\nexcludepkgs=ghostty*\n' | sudo tee "$TERRA_OVERRIDE_FILE" >/dev/null; then
        echo "Failed to write $TERRA_OVERRIDE_FILE"
        return 1
      fi
    fi
  fi
  return 0
}

fix_ghostty_split_packages() {
  local was_installed=false
  local stale=()
  local pkg

  if rpm -q ghostty >/dev/null 2>&1; then
    was_installed=true
  fi
  for pkg in "${GHOSTTY_SPLIT_PKGS[@]}"; do
    if rpm -q "$pkg" >/dev/null 2>&1; then
      stale+=("$pkg")
    fi
  done

  if [ ${#stale[@]} -gt 0 ]; then
    echo "Removing old ghostty split packages: ${stale[*]}"
    if ! sudo dnf remove -y "${stale[@]}"; then
      echo "Failed to remove old ghostty split packages"
      return 1
    fi
  else
    echo "Old ghostty split packages are not installed"
  fi

  # Removing a required subpackage can also remove ghostty itself
  if [ "$was_installed" = "true" ] && ! rpm -q ghostty >/dev/null 2>&1; then
    echo "Installing ghostty"
    if ! sudo dnf install -y ghostty; then
      echo "Failed to install ghostty"
      return 1
    fi
  fi
  return 0
}

if [ "$DRY_RUN" -eq 1 ]; then
  echo "Dry run. Scripts that would execute:"
  if ! ghostty_excluded_from_terra && { [ -f "$TERRA_REPO_FILE" ] || [ -f "$TERRA_DNF5_REPO_FILE" ]; }; then
    echo "  ghostty: exclude ghostty* from Terra, remove old ghostty split subpackages, reinstall ghostty if needed"
  else
    echo "  ghostty: check and remove old ghostty split subpackages if installed"
  fi
  if fedora_eza_available; then
    echo "  eza: remove ${EZA_COPR} COPR if enabled and ensure eza is installed from the Fedora repo"
  else
    echo "  eza: keep ${EZA_COPR} COPR (official eza requires Fedora ${EZA_FEDORA_MIN}+)"
  fi
  [ -n "$DEPENDENCIES_SCRIPT" ] && echo "  dependencies: $DEPENDENCIES_SCRIPT"
  [ -n "$PACKAGES_SCRIPT" ] && echo "  packages: $PACKAGES_SCRIPT"
  if ! is_foot_installed; then
    echo "  foot terminal / themes: not installed (will install foot foot-themes)"
  else
    echo "  foot terminal / themes: skipped (already installed at $(command -v foot))"
  fi
  if ! command -v luciole >/dev/null 2>&1; then
    [ -n "$LUCIOLE_SCRIPT" ] && echo "  luciole: $LUCIOLE_SCRIPT (adds the Terra repo and installs luciole)"
  else
    echo "  luciole: skipped (luciole already installed at $(command -v luciole))"
  fi
  if command -v witty >/dev/null 2>&1 || [ -x /usr/local/bin/witty ]; then
    [ -n "$WITTY_SCRIPT" ] && echo "  witty: $WITTY_SCRIPT --update (updates installed Witty terminal)"
  else
    echo "  witty: skipped (Witty terminal not installed)"
  fi
  [ "$INCLUDE_PRE_CLEANUP" -eq 1 ] && [ -n "$PRE_CLEANUP_SCRIPT" ] && echo "  pre-cleanup: $PRE_CLEANUP_SCRIPT"
  [ -n "$CHECK_SCRIPT" ] && echo "  final check: $CHECK_SCRIPT"
  exit 0
fi

RUN_STAMP="$(date +%d-%H%M%S)"
GHOSTTY_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_ghostty.log"
EZA_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_eza.log"
DEPENDENCIES_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_dependencies.log"
PACKAGES_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_packages.log"
LUCIOLE_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_luciole.log"
WITTY_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_witty.log"
PRE_CLEANUP_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_pre-cleanup.log"
CHECK_LOG="$LOG_DIR/update-deps-${RUN_STAMP}_check.log"

strip_ansi() {
  sed -r 's/\x1B\[[0-9;]*[mK]//g'
}

ghostty_status=0
eza_status=0
dependencies_status=0
packages_status=0
luciole_status=0
witty_status=0
pre_cleanup_status=0
check_status=0

echo "Checking ghostty packages and Terra repo"
{
  exclude_ghostty_from_terra
  exclude_status=$?
  fix_ghostty_split_packages
  split_status=$?
  if [ "$exclude_status" -ne 0 ] || [ "$split_status" -ne 0 ]; then
    exit 1
  fi
} 2>&1 | tee "$GHOSTTY_LOG"
ghostty_status=${PIPESTATUS[0]}

echo "Checking eza COPR and Fedora repo package"
ensure_eza_from_fedora 2>&1 | tee "$EZA_LOG"
eza_status=${PIPESTATUS[0]}

if [ -n "$DEPENDENCIES_SCRIPT" ]; then
  echo "Running dependencies script: $(basename "$DEPENDENCIES_SCRIPT")"
  bash "$DEPENDENCIES_SCRIPT" 2>&1 | tee "$DEPENDENCIES_LOG"
  dependencies_status=${PIPESTATUS[0]}
fi

if [ -n "$PACKAGES_SCRIPT" ]; then
  echo
  echo "Running packages script: $(basename "$PACKAGES_SCRIPT")"
  bash "$PACKAGES_SCRIPT" 2>&1 | tee "$PACKAGES_LOG"
  packages_status=${PIPESTATUS[0]}
fi

# Ensure foot terminal and foot-themes are installed
if ! is_foot_installed; then
  echo
  echo "foot or foot-themes not found. Installing foot and foot-themes..."
  if ! sudo dnf install -y foot foot-themes 2>&1 | tee -a "$PACKAGES_LOG"; then
    echo "foot / foot-themes install failed."
  fi
fi

# Luciole is not in the Fedora repositories: the dedicated script enables the
# Terra repository and installs it. Run it only when luciole is missing.
if ! command -v luciole >/dev/null 2>&1; then
  if [ -n "$LUCIOLE_SCRIPT" ]; then
    echo
    echo "luciole not found. Running Luciole script (adds the Terra repo): $(basename "$LUCIOLE_SCRIPT")"
    bash "$LUCIOLE_SCRIPT" 2>&1 | tee "$LUCIOLE_LOG"
    luciole_status=${PIPESTATUS[0]}
  fi
else
  echo
  echo "luciole already installed ($(command -v luciole)). Skipping Luciole script."
fi

# Witty terminal is optional; only check for updates when it is already installed.
if command -v witty >/dev/null 2>&1 || [ -x /usr/local/bin/witty ]; then
  if [ -n "$WITTY_SCRIPT" ]; then
    echo
    echo "Witty terminal is installed. Checking for updates: $(basename "$WITTY_SCRIPT")"
    bash "$WITTY_SCRIPT" --update 2>&1 | tee "$WITTY_LOG"
    witty_status=${PIPESTATUS[0]}
  fi
else
  echo
  echo "Witty terminal is not installed. Skipping Witty update."
fi

if [ "$INCLUDE_PRE_CLEANUP" -eq 1 ] && [ -n "$PRE_CLEANUP_SCRIPT" ]; then
  echo
  echo "Running pre-cleanup script: $(basename "$PRE_CLEANUP_SCRIPT")"
  bash "$PRE_CLEANUP_SCRIPT" 2>&1 | tee "$PRE_CLEANUP_LOG"
  pre_cleanup_status=${PIPESTATUS[0]}
fi

if [ -n "$CHECK_SCRIPT" ]; then
  echo
  echo "Running final check: $(basename "$CHECK_SCRIPT")"
  bash "$CHECK_SCRIPT" 2>&1 | tee "$CHECK_LOG"
  check_status=${PIPESTATUS[0]}
fi

clean_dependencies_log="$(mktemp)"
clean_packages_log="$(mktemp)"
clean_luciole_log="$(mktemp)"
clean_witty_log="$(mktemp)"
clean_check_log="$(mktemp)"
if [ -f "$DEPENDENCIES_LOG" ]; then
  strip_ansi < "$DEPENDENCIES_LOG" > "$clean_dependencies_log"
fi
if [ -f "$PACKAGES_LOG" ]; then
  strip_ansi < "$PACKAGES_LOG" > "$clean_packages_log"
fi
if [ -f "$LUCIOLE_LOG" ]; then
  strip_ansi < "$LUCIOLE_LOG" > "$clean_luciole_log"
fi
if [ -f "$WITTY_LOG" ]; then
  strip_ansi < "$WITTY_LOG" > "$clean_witty_log"
fi
if [ -f "$CHECK_LOG" ]; then
  strip_ansi < "$CHECK_LOG" > "$clean_check_log"
fi

mapfile -t installed_pkgs < <(cat "$clean_packages_log" "$clean_luciole_log" 2>/dev/null | awk '/\[OK\] Package /{print $3}' | sort -u)
mapfile -t failed_pkgs < <(cat "$clean_packages_log" "$clean_luciole_log" 2>/dev/null | awk '/failed to install/{print $2}' | sort -u)

latest_final_log="$(ls -t "$LOG_DIR"/00_CHECK-*_installed.log 2>/dev/null | head -n 1)"
missing_pkgs=()
if [ -n "$latest_final_log" ] && [ -f "$latest_final_log" ]; then
  mapfile -t missing_pkgs < <(strip_ansi < "$latest_final_log" | awk 'NF==1')
fi

rm -f "$clean_dependencies_log" "$clean_packages_log" "$clean_luciole_log" "$clean_witty_log" "$clean_check_log"

echo
echo "Summary"
echo "-------"
echo "Dependencies script: ${DEPENDENCIES_SCRIPT:-none}"
echo "Packages script: ${PACKAGES_SCRIPT:-none}"
if is_foot_installed; then
  echo "Foot terminal & themes: present"
else
  echo "Foot terminal & themes: missing"
fi
if ! command -v luciole >/dev/null 2>&1; then
  echo "Luciole script: ${LUCIOLE_SCRIPT:-none}"
else
  echo "Luciole script: ${LUCIOLE_SCRIPT:-none} (luciole present)"
fi
if command -v witty >/dev/null 2>&1 || [ -x /usr/local/bin/witty ]; then
  echo "Witty script: ${WITTY_SCRIPT:-none} (witty present)"
else
  echo "Witty script: ${WITTY_SCRIPT:-none} (witty not installed)"
fi
if [ "$INCLUDE_PRE_CLEANUP" -eq 1 ]; then
  echo "Pre-cleanup script: ${PRE_CLEANUP_SCRIPT:-none}"
fi
echo "Final check script: ${CHECK_SCRIPT:-none}"
echo "ghostty setup exit status: $ghostty_status"
echo "eza setup exit status: $eza_status"
echo "Dependencies exit status: $dependencies_status"
echo "Packages exit status: $packages_status"
echo "Luciole exit status: $luciole_status"
echo "Witty update exit status: $witty_status"
if [ "$INCLUDE_PRE_CLEANUP" -eq 1 ]; then
  echo "Pre-cleanup exit status: $pre_cleanup_status"
fi
echo "Check exit status: $check_status"
echo

if [ ${#installed_pkgs[@]} -gt 0 ]; then
  echo "Installed packages (${#installed_pkgs[@]}): ${installed_pkgs[*]}"
else
  echo "Installed packages: none detected"
fi

if [ ${#failed_pkgs[@]} -gt 0 ]; then
  echo "Failed installs (${#failed_pkgs[@]}): ${failed_pkgs[*]}"
else
  echo "Failed installs: none detected"
fi

if [ ${#missing_pkgs[@]} -gt 0 ]; then
  echo "Missing packages from final check (${#missing_pkgs[@]}): ${missing_pkgs[*]}"
else
  echo "Missing packages from final check: none detected"
fi
