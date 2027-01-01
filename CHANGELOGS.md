## CHANGELOGS

## Jan 2027

- Added:
    - Foot terminal package
        - added `foot` (which includes themes on Fedora) to `hypr_package` in `install-scripts/00-hypr-pkgs.sh` and `install-scripts/02-Final-Check.sh`
        - added `foot` terminal verification and automatic installation to `install-scripts/update-deps.sh`

## Dec 2026

- Removed:
    - "ags", "rog", "gtk_themes", and "input_group" from install.sh menu and presets
        - Quickshell is already installed by default for desktop overview
        - ROG laptops package configuration removed from the default options checklist
        - GTK themes and input group configuration moved to default installation steps

- Changed:
    - `install.sh`:
        - GTK themes (`gtk_themes.sh`) now installs by default as part of the desktop stack
        - Input group configuration (`InputGroup.sh`) is now required and enabled by default for Waybar functionality
        - Updated input group whiptail dialog message to "Adding you to input group for waybar features"
        - Removed remaining option handling, defaults, and loop cases for "ags" and "rog"

- Fixed:
    - ghostty 1.4 still failed to install on Fedora 46 / Rawhide
        - newer `terra-release` packages ship the Terra repo in `/usr/share/dnf5/repos.d/terra.repo` instead of `/etc/yum.repos.d/terra.repo`, so `exclude_ghostty_from_terra` did nothing there
        - `exclude_ghostty_from_terra` now also writes the override `/etc/dnf/repos.override.d/terra-ghostty-exclude.repo` when the dnf5 vendor repo file is present
        - `ghostty-fish-completion` is now included in the stale split package removal list
    - ghostty 1.4 failed to install over the older 1.3 split subpackages on Fedora 44+
        - `ghostty` 1.4 bundles the files that `ghostty-terminfo`, `ghostty-bash-completion`, `ghostty-zsh-completion` and `ghostty-shell-integration` 1.3.1 ship, so the packages conflict
        - those 1.3.1 subpackages come from the Terra repository, and Terra declares them as `Supplements` for `ghostty`, so dnf pulls them back as weak dependencies even after removal
        - `exclude_ghostty_from_terra` in `Global_functions.sh` adds `excludepkgs=ghostty*` to `/etc/yum.repos.d/terra.repo`; `copr.sh` and `luciole.sh` call it
        - `copr.sh` also removes the stale subpackages before running `dnf update` and reinstalls `ghostty` only if the removal took it out
        - `update-deps.sh` runs the same check and fix, excludes ghostty from Terra, removes the stale subpackages, and reinstalls `ghostty` only when needed
    - installs on Fedora 45 failed because the obsolete `alternateved/eza` COPR returned `404 for .../fedora-45-x86_64/repodata/repomd.xml`
        - eza is back in the official Fedora repositories as `rust-eza` starting with Fedora 43, and the COPR no longer publishes builds for newer releases
        - `copr.sh` no longer enables `alternateved/eza` and removes it from existing systems if a previous install had enabled it
        - `update-deps.sh` removes the stale COPR on Fedora 43+, installs eza from the Fedora repo when missing, and replaces a COPR-installed eza via `dnf distro-sync`
        - Older than Fedora 43 keeps the COPR, where the official eza package is not available
    - `ags.sh` reported `nodejs-npm` as failed although npm was usable
        - `nodejs-npm` is its own package on newer Fedora releases and part of `nodejs` on older ones, so the exact-name check missed a valid install
        - The dependency list now asks for `nodejs`, and the script checks the `npm` command instead of the package name
        - A missing npm now fails early with a clear message instead of breaking `npm install` later

- Added:
    - Witty terminal as an optional install (`install-scripts/install-witty-terminal.sh`)
        - Ported from Debian-Hyprland to Fedora using `rpm` architecture detection and `sort -V` version comparison, with install, update, remove, status, dry-run, and force options
        - Installs the latest GitHub release of `witty-terminal/witty` to `/usr/local` for `x86_64` and `aarch64`
        - Added a `witty` option to the `install.sh` checklist and `preset.sh` (default `OFF`)
        - `update-deps.sh` now checks for and updates Witty terminal when it is already installed
    - `luciole` (Noctalia file manager) to the default install and the final check
        - It is not in the Fedora repositories, so `install-scripts/luciole.sh` enables the third-party Terra repository (`https://terrapkg.com`) and installs the stable `luciole` package
        - `00-hypr-pkgs.sh` runs `luciole.sh` before the package loop, and `update-deps.sh` installs it on upgrades when it is missing
        - `02-Final-Check.sh` verifies `luciole`, and `uninstall.sh` can remove it

## Nov 2026

- Removed:
    - the unused `install-hyprmod.sh` module from `install-scripts/`
        - The script only piped the upstream `BlueManCZ/hyprmod` remote installer into `sh`,
        - and nothing invoked it: `install.sh` names its modules explicitly, and no menu,
        - tag or `preset.sh` entry referenced it, so it was dead weight in the module directory
        - Its `hyprMOD` note under Aug 2026 is dropped as well; removing the script leaves
        - the installed module set unchanged

- Fixed:
    - `quickshell.sh` failed when `quickshell-git` was already installed
        - Both packages ship `/usr/bin/quickshell`, so the COPR install aborted with `file /usr/bin/quickshell conflicts between attempted installs of quickshell and quickshell-git`
        - `quickshell-git` is now removed before `quickshell` is installed, and the script exits with an error if it cannot be removed
        - `02-Final-Check.sh` accepts `quickshell-git` as satisfying the `quickshell` requirement
        - `uninstall.sh` can now remove the `quickshell-git` build as well
- Fixed:
    - `Install-Logs` was created relative to the caller's cwd
        - `Global_functions.sh` ran a bare `mkdir Install-Logs`, so a module started from another directory wrote its logs outside the repo
        - `hyprland.sh` and `nvidia.sh` repeated the same relative `mkdir`
        - The directory is now resolved from `$PARENT_DIR`, and every module writes its log to `$LOG_DIR`
- Fixed:
    - `ags.sh` could never install AGS
        - `LOG` and `MLOG` were relative to the repo root, but the script `cd`s into `ags_v1.9.0` before writing them
        - `npm install >> "$MLOG"` failed on the redirect, so every run reported "npm install failed" and exited 1
        - Both logs are now anchored to `$PARENT_DIR/Install-Logs`
    - `./install.sh --preset preset.sh` was ignored
        - The checklist used hardcoded `OFF` values instead of the preset variables
        - Preset values are now normalized to `ON`/`OFF`, so a lowercase or mistyped value cannot break the menu
        - Choosing SDDM with another login manager running re-ran the whole installer (`exec "$0"`), now it warns and skips
    - Failed installs reported as successes
        - `install_package` returns non-zero when the package did not land
        - `show_progress` shows the real exit code instead of "Done!" every time
        - Package removal status in `00-hypr-pkgs.sh` read `tee`'s exit code instead of the package manager's (`PIPESTATUS`)
        - `fonts.sh` nerd font retry loop always passed, so a failed download never retried
        - `nwg-dock-hyprland` used `go build | tee`, so a failed compile looked successful and the `Makefile` fallback was skipped
        - Failed `git clone`/`git pull`/`copy.sh` in `dotfiles-main.sh` and failed COPR/RPM Fusion setup in `copr.sh` are now reported
    - sudo password prompt hidden behind the install spinner
        - Asked once up front, and the sudo timestamp is kept alive during long installs
    - `zsh.sh` `chsh` loop retried forever on a wrong password (now 3 attempts, then instructions)
    - Fantasque Mono font unzipped into `FantasqueSansMono` while the installer created `FantasqueSansMonoNerd`
    - `auto-install.sh` deleted `~/Fedora-Hyprland` without checking what was there
        - Only replaces a git checkout of this repo, and refuses when it has local changes
        - `git clone`, `cd` and `chmod` failures are reported instead of ignored
    - `ags.sh`
        - Removed a source directory named `ags` but cloned into `ags_v1.9.0`, so a second run always failed to clone
        - `npm install` and `meson setup build` failures are reported instead of ignored
        - Install status read `tee`'s exit code, and the `ags` binary was never verified afterwards
        - The clone URL still pointed at the old `KoolDots` org, so git stopped at a `Username for 'https://github.com':` prompt; it now clones from `LinuxBeginnings` with `GIT_TERMINAL_PROMPT=0` so a bad URL fails instead of hanging
    - `uninstall.sh`
        - ESC did not cancel (only exit code 1 was handled, whiptail returns 255 for ESC)
        - Running it under `sudo` removed `/root/.config` instead of the user's configs
        - Missing `whiptail` caused an endless "No packages selected" loop
        - `rofi-wayland` package name corrected to `rofi`
        - Deleted `~/.config/<name>*` for whatever name was in the selection file; only names offered in the menu are accepted now
        - Duplicate `quickshell` entry in the directory menu
    - `install.sh` reboot prompt looped forever when stdin was closed (EOF)
    - `02-Final-Check.sh` always exited 0, so missing essentials were never reported to the installer
- Added:
    - AGS (Aylur's GTK Shell) back as an install option and in `preset.sh`
        - Still the fallback overview when quickshell is unavailable, and some prefer it to the quickshell overview
    - `quickshell` to the essential package check (it is a dependency, not an optional app)
    - `cd` guard in `install.sh` so relative paths resolve no matter where it is started from
    - Interrupt trap (cursor restore) and 14-day log pruning in `install.sh`
    - `uninstall.sh` cleanup for `ags` and `nwg-dock-hyprland` binaries, their share files, and the battery/disk/temp monitor user services
    - `mktemp` for the uninstall selection lists instead of predictable `/tmp` filenames
    - `hypr-tags.env` so the `nwg-dock-hyprland` version pin is discoverable
    - `install_package` now honours the log file passed by its callers
    - pokemon-colorscripts installs to `~/.local/share` instead of the repo root

## Oct 2026

- Added:
    - `lua` (provides `luac`) to default package dependencies
    - `lua`, `hyprland-guiutils`, `luac`, and `hyprland-dialog` to final check script

## Sep 2026

- Fixed:
    - Wrong GH URL in `auto-install.sh`
        - Thank you `DerRKDCB` for finding that
- Removed:
    - quickshell and XDPH from install menu
        - They are now installed by default
- Added:
    - dependency check for `util-linux/flock` for rofi emoji update

## Aug 2026

- Fixed:
    - SDDM background being overwriten
    - Final check looked for `nwg-dock-hyprland` in `/usr/bin` not `/usr/local/bin`
        - Thanks @sdegler for finding that
- Added:
    - `nwg-dock-hyprland`
        - Building from source COPR version had issues
    - UV and PIPX to dependencies

## May 2026

- Fixed:
    - Some scripts not executable
    - Set dark theme for whiptail fixes colors washed out on some terminals
        - Removed some duplicate colors
        - Fixed hight on OK/Cancel button
    - Hyprland-Dots download error due to bad link
    - `auto-install.sh`
        - The script would got a git pull if Distro-Hyprland directory exsited
        - If user started with JakooLit installer it would not get updated code
        - Changed to remove `Distro-Hyprland` and do fresh git clone

- Added:
    - `yazi.sh` to check for yazi and install if needed
    - `update-deps.sh` Install new dependencies since last install
        - You don't have to re-install everything, verifies you have all new deps
        - If not it will install them
    - `ddcutil` to support external monitor brightness
    - `socat` to fix `Tak0` scripts
    - `stylua` COPR for LUA support

## Apr 2026

- Fixed download link in `install.sh`
    - Was pointing to old `Jakoolit` repo
    - Thank you `@0x733` for finding and fixing that
- Removed overwriting of fastfetch config
- Fixed: Issue with polkit
    - Added missing QT kvantum packages
    ```bash
    sudo dnf install qt5-qtdeclarative qt5-qtquickcontrols2 qt6-qtdeclarative qt6-qtquickcontrols2
    ```
- Improved: Error handling in the `install.sh` script
    - Thank you `@moukhtar22` for finding this and filing an issue
- Removed invalid `qt` packages
    - Thank you `@moukhtar22` for finding this and filing an issue
- Added `hyrpsunset`
- Fixed error handling in the instal.sh script
- Added missing KDE kvantum apps for Polkit
- Fixed missing element in youtube thumbnail link
- Updated COPR maintainer to sdegler
- Fixed discord link
- Fixing links
- Add: xfce polkit to resolve issues with HL dots
- Fixed sddm theme URL (#2)
- Fixed sddm theme URL
- GTK theme repo moved to new location

## Mar 2026

- Added `mate-polkit` and `xfce4-polkit` as fallbacks
- Fixed: GTK themes was still pointing to JakooLit
- Added `rsync` to dependencies
- Added `Toggle-Active-Window-Audio.sh`
- Updated discord link
- Migrated jakloolit links to LinuxBeginnings
- Added `rofi` presence and version check
- Switched `sddm_theme.sh` URL to `LinuxBeginnings`

## Dec 2025

- Added `hyprland-guituils`
- Added `hyprpaper`
- Added COPRs for wezterm, eza, ghostty
    - They are not installed by default but can be with `dnf`

## Nov 2025 (Late Nov)

- Enhanced quickshell.sh with Fedora version detection and COPR availability checking
- Added graceful fallback messaging for Rawhide and other unsupported Fedora versions
- Improved installation verification and error handling for quickshell package
- Updated install.sh UI to inform users about quickshell COPR support dependency
- Fixed shellcheck warnings in quickshell.sh (SC2066, SC1091)
- Updated COPR to `sdegler/hyprland` Support Fedora43/Rawhide

## Nov 2025 (Earlier)

- Updated Quickshell-Overview integration with corrected IPC commands
- Fixed OverviewToggle.sh script to use proper `qs ipc` syntax
- Quickshell-Overview now properly handles startup and toggling via Hyprland keybinds
- AGS remains as fallback option if Quickshell is unavailable

## Nov 2025

- Moved COPR to `lionhardp/Hyprland`
    - `solopasha` hasn't been getting updates
- Added Hyprsunset to required packages
- AGSv1 kept as backup if Quickshell fails
- Hyprland-Dots now has switcher to fallback to AGS if QS fails or not isntalled
- Remove distro-specific notifier. Thanks Deekshith

## 22 July 2025

- Updated sddm theme and script to work with the updated simple_sddm_2 theme

## 17 July 2025

- Added quickshell.sh for installing quickshell for desktop overview (replacing ags with quickshell)

## 08 June 2025

- updated SDDM theme.

## 20 March 2025

- added findutils as dependencies

## 11 March 2025

- Added uninstall script
- forked AGS v1 into JakooLit repo. This is just incase Aylur decide to take down v1

## 10 March 2025

- Dropped pyprland in favor of hyprland built in tool for a drop down like terminal and Desktop magnifier

## 06 March 2025

- Switched to whiptail version for Y & N questions
- switched eza to lsd

## 23 Feb 2025

- added Victor Mono Font for proper hyprlock font rendering for Dots v2.3.12
- added Fantasque Sans Mono Nerd for Kitty

## 22 Feb 2025

- replaced eog with loupe
- changed url for installing oh-my-zsh to get wider coverage. Some countries are blocking github raw url's

## 20 Feb 2025

- Added nwg-displays for the upcoming Kools dots v2.3.12

## 18 Feb 2025

- Change default zsh theme to adnosterzak
- pokemon coloscript integrated with fastfetch when opted with pokemon to add some bling
- additional external oh-my-zsh theme

## 06 Feb 2025

- added semi-unattended function.
- move all the initial questions at the beginning

## 04 Feb 2025

- Re-coded for better visibility
- Offered a new SDDM theme.
- script will automatically detect if you have nvidia but script still offer if you want to set up for user

## 30 Jan 2025

- AGS (aylur's GTK shell) v1 for desktop overview is now optional

## 13 Jan 2025

- replaced mate polkit with hyprpolkitagent

## 12 Jan 2025

- switch to final version of aylurs-gtk-shell-v1

## 06 Jan 2025

- added fastfetch compact-config for fedora
- remove copr tofik/nwg-shell since solopasha has nwg-look plus tofik-nwg-shell copr is installing all kinds of shits
- default theme for oh my zsh theme is now "funky"

## 26 Dec 2024

- Removal of Bibata Ice cursor on assets since its integrated in the GTK Themes and Icons extract from a separate repo
- integrated hyprcursor in Bibata Ice Cursor

## 16 Nov 2024

- adjusted ags v1.8.2 install script

## 15 Nov 2024

- revert Aylurs GTK Shell (AGS) to install older version

## 20 Sep 2024

- User will be ask if they want to set Thunar as default file manager if they decided to install it

## 19 Sep 2024

- Added fastfetch on tty. However, will be disabled if user decided to install pokemon colorscripts

## 18 Sep 2024

- refactored to work with Fedora 41. Tested on Fedora 41 server install
- dotfiles will now be downloaded from main or master branch instead of from the releases version.

## 14 Sep 2024

- remove the final error checks instead, introduced a final check of essential packages to ran Hyprland
- switched from manual build to copr repo - nwg-look

## 08 Sep 2024

- Added final error checks on install-logs

## 03 Sep 2024

- Some re-arranging of hyprland packages and added hyprland-eco.sh script for -eco packages

## 28 Aug 2024

- Added final check if hyprland is installed and will give an error to user

## 26 Aug 2024

- added nvidia_drm.fbdev=1 for grub

## 22 Aug 2024

- Added pre-clean up script

## 13 Aug 2024

- updated to download from Hyprland-Dots releases as usual

## 09 Aug 2024

- updated dotfiles.sh to download from Hyprland-Dots main branch for Hyprland 0.42.0 update

## 08 Aug 2024

- added aquamarine for Hyprland v0.42.0

## 07 Jul 2024

- added eza (ls replacement for tty). Note only on .zshrc
-

## 04 Jul 2024

- Added uninstall.sh. USE THIS WITH CAUTION!

## 26 May 2024

- Added fzf for zsh (CTRL R to invoke FZF history)

## 23 May 2024

- added qalculate-gtk to work with rofi-calc. Default keybinds (SUPER ALT C)
- added power-profiles-daemon for ROG laptops. Note, I cant add to all since it conflicts with TLP, CPU-Auto-frequency etc.
- added fastfetch

## 22 May 2024

- change the sddm theme destination to /etc/sddm.conf.d/10-theme.conf to theme.conf.user

## 19 May 2024

- Disabled the auto-login in .zprofile as it causes auto-login to Hyprland if any wayland was chosen. Can enabled if only using hyprland

## 10 May 2024

- added wallust-git and remove python-pywal for migration to wallust on Hyprland-Dots v2.2.11

## 03 May 2024

- added python3-pyquery for new weather-waybar python based on Hyprland-Dots

## 02 May 2024

- Added pyprland (hyprland plugin)

## 28 Apr 2024

- Fixed nvidia.sh

## 26 Apr 2024

- Updated sddm.sh for Qt6 variant

## 23 Apr 2024

- Dropping swayidle and swaylock in favor of hypridle and hyprlock

## 20 Apr 2024

- Change default Oh-my-zsh theme to xiong-chiamiov-plus
- updated nvidia.sh (added hyprcursor and changed to hyprland only from git for nvidia)

## 11 Jan 2024

- dropped wlsunset

## 29 December 2023

- Remove dunst in favor of swaync. NOTE: Part of the script is to also uninstall mako and dunst (if installed) as on my experience, dunst is sometimes taking over the notification even if it is not set to start

## 16 Dec 2023

- zsh theme switched to `agnoster` theme by default
- pywal tty color change disabled by default

## 11 Dec 2023

- Changing over to zsh automatically if user opted
- If chose to install zsh and have no login manager, zsh auto login will auto start Hyprland
- added as optional, with zsh, pokemon colorscripts
- improved zsh install scripts, so even the existing zsh users of can still opt for zsh and oh-my-zsh installation :)

## 03 Dec 2023

- Added kvantum for qt apps theming
- return of wlogout due to theming issues of rofi-power

## 26 Nov 2023

- nvidia - Move to hyprland-git. see [`commit`](https://github.com/hyprwm/Hyprland/commit/cd96ceecc551c25631783499bd92c6662c5d3616)

## 25 Nov 2023

- drop wlogout since Hyprland-Dots v2.1.9 uses rofi-power

## 23-Nov-2023

- Added Bibata cursor to install if opted for GTK Themes. However, it is not pre-applied. Use nwg-look utility to apply

## 19-Nov-2023

- Adjust dotfiles script to download from releases instead of from upstream

## 27 Oct 2023

- Moving to a centralized Hyprland-dots

## 30-Sep-2023

- added gnome-system-monitor (right click cpu module in waybar)

## 27-Sep-2023

- remove auto start of portal-hyprland-hyprland
- removal of Virtual-1 monitor in Monitors.conf

## 22-Sep-2023

- initial release
