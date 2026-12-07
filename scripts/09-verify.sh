#!/bin/bash
# Verify the full system is clean and working after all personalisation is applied.
set -euo pipefail

GREEN='\033[0;32m'; RED='\033[0;31m'; NC='\033[0m'
ok()  { echo -e "  ${GREEN}✓${NC} $1"; }
err() { echo -e "  ${RED}✗${NC} $1"; exit 1; }

# 1. Hyprland config must be error-free
hyprctl reload >/dev/null 2>&1
sleep 1
ERRORS="$(hyprctl configerrors 2>&1)"
[[ -z "$ERRORS" ]] || err "Hyprland config errors:\n$ERRORS"
ok "Hyprland config reloaded — no errors"

# 2. Omarchy theme system must still be intact
THEME_COUNT="$(omarchy theme list | wc -l)"
[[ "$THEME_COUNT" -gt 10 ]] \
  || err "omarchy theme list returned only $THEME_COUNT themes — something broke"
ok "omarchy theme list — $THEME_COUNT themes available"

CURRENT="$(omarchy theme current)"
[[ "$CURRENT" == "Vantablack" ]] \
  || err "Expected theme Vantablack, got: $CURRENT"
ok "omarchy theme current — Vantablack"

# 3. Background symlink must point to a real file
BG_LINK="$HOME/.local/state/omarchy/current/background"
[[ -L "$BG_LINK" && -f "$BG_LINK" ]] \
  || err "Background symlink is broken: $BG_LINK"
ok "Background symlink → $(readlink "$BG_LINK" | xargs basename)"

# 4. Waybar must be running (and its package must actually be installed —
#    Omarchy quattro doesn't ship it by default)
command -v waybar >/dev/null 2>&1 || err "waybar package not installed"
pgrep -x waybar >/dev/null || err "waybar is not running"
ok "waybar is installed and running"

# 5. Omarchy's own bar must be hidden (waybar is the visible one)
omarchy toggle enabled bar-off \
  || err "Omarchy's own bar is not hidden — run: omarchy toggle bar-off on"
ok "Omarchy's own bar is hidden"

# 6. cpu_temp_avg script must be executable
CPU_SCRIPT="$HOME/.config/waybar/scripts/cpu_temp_avg.sh"
[[ -x "$CPU_SCRIPT" ]] \
  || err "cpu_temp_avg.sh is not executable"
ok "waybar scripts/cpu_temp_avg.sh is executable"

# 7. SUPER+Q bar-panel-close helper must be in place
[[ -x "$HOME/.local/bin/omarchy-hide-all-panels" ]] \
  || err "~/.local/bin/omarchy-hide-all-panels missing or not executable"
ok "omarchy-hide-all-panels (SUPER+Q helper) is in place"

# 8. Vantablack custom backgrounds must be in place
BG_DIR="$HOME/.config/omarchy/backgrounds/vantablack"
BG_COUNT="$(ls "$BG_DIR" 2>/dev/null | wc -l)"
[[ "$BG_COUNT" -ge 6 ]] \
  || err "Expected 6 custom Vantablack backgrounds, found $BG_COUNT"
ok "Custom Vantablack backgrounds — $BG_COUNT images"

# 9. Font must be set to Adwaita Mono
FONT_CURRENT="$(omarchy font current)"
[[ "$FONT_CURRENT" == "Adwaita Mono" ]] \
  || err "Expected font Adwaita Mono, got: $FONT_CURRENT"
ok "omarchy font current — Adwaita Mono"

# 10. Screensaver and idle auto-lock must be disabled
omarchy toggle enabled screensaver-off \
  || err "Screensaver is not disabled — run: omarchy toggle screensaver-off on"
ok "Screensaver disabled"

IDLE_STATUS="$(omarchy toggle idle status | python3 -c 'import json,sys; print(json.load(sys.stdin)["enabled"])' 2>/dev/null || echo "unknown")"
[[ "$IDLE_STATUS" == "True" ]] \
  || err "Idle stay-awake is not enabled — run: omarchy toggle idle stay-awake"
ok "Idle auto-lock disabled (stay-awake)"

# 11. Git identity must be set
GIT_NAME="$(git config --file "$HOME/.config/git/config" user.name 2>/dev/null || true)"
[[ -n "$GIT_NAME" ]] || err "git user.name not set in ~/.config/git/config"
ok "git identity — $GIT_NAME"

# 12. Global gitignore must be installed and registered
[[ -f "$HOME/.gitignore_global" ]] \
  || err "~/.gitignore_global not found — run 07-git.sh"
EXCLUDES="$(git config --file "$HOME/.config/git/config" core.excludesfile 2>/dev/null || true)"
[[ -n "$EXCLUDES" ]] \
  || err "core.excludesfile not set in git config — run 07-git.sh"
ok "global gitignore registered ($EXCLUDES)"

# 13. Global pre-commit hook must be installed and executable
[[ -x "$HOME/.git-hooks/pre-commit" ]] \
  || err "~/.git-hooks/pre-commit not executable — run 07-git.sh"
HOOKS_PATH="$(git config --file "$HOME/.config/git/config" core.hooksPath 2>/dev/null || true)"
[[ -n "$HOOKS_PATH" ]] \
  || err "core.hooksPath not set in git config — run 07-git.sh"
ok "global pre-commit hook installed ($HOOKS_PATH)"

# 14. git-purge-ai must be available
[[ -x "$HOME/.local/bin/git-purge-ai" ]] \
  || err "~/.local/bin/git-purge-ai not executable — run 07-git.sh"
ok "git-purge-ai available"

# 15. git-filter-repo must be available (required by git-purge-ai)
[[ -x "$HOME/.local/bin/git-filter-repo" ]] \
  || err "~/.local/bin/git-filter-repo not found — run 07-git.sh"
ok "git-filter-repo available"

# 16. Desktop-launch overrides for DBusActivatable apps must be in place
for app in org.gnome.Nautilus org.gnome.PowerStats org.gnome.DiskUtility; do
  OVERRIDE="$HOME/.local/share/applications/$app.desktop"
  [[ -f "$OVERRIDE" ]] \
    || err "$OVERRIDE missing — run scripts/03-desktop-overrides.sh"
  ! grep -q '^DBusActivatable=true$' "$OVERRIDE" \
    || err "$OVERRIDE still has DBusActivatable=true — app-drawer second-window bug will recur"
done
ok "Desktop-launch overrides in place (Files/Power Stats/Disks second-window fix)"

# 17. omarchy-shell popup panel font size must be set
SHELL_TOML="$HOME/.config/omarchy/shell.toml"
grep -q "^base-size" "$SHELL_TOML" 2>/dev/null \
  || err "$SHELL_TOML missing base-size — popup panels (bluetooth/network/agents) will render too small"
ok "omarchy-shell popup panel font size set"

# 18. Terminal font sizes must agree with each other (foot as the reference)
FOOT_SIZE="$(sed -n 's/.*Adwaita Mono:size=\([0-9]*\).*/\1/p' "$HOME/.config/foot/foot.ini" | head -n1)"
KITTY_SIZE="$(sed -n 's/^font_size \([0-9.]*\).*/\1/p' "$HOME/.config/kitty/kitty.conf" | head -n1)"
GHOSTTY_SIZE="$(sed -n 's/^font-size = \([0-9]*\).*/\1/p' "$HOME/.config/ghostty/config" | head -n1)"
[[ -n "$FOOT_SIZE" && "${KITTY_SIZE%.*}" == "$FOOT_SIZE" && "$GHOSTTY_SIZE" == "$FOOT_SIZE" ]] \
  || err "Terminal font sizes disagree (foot=$FOOT_SIZE kitty=$KITTY_SIZE ghostty=$GHOSTTY_SIZE)"
ok "Terminal font sizes agree across foot/kitty/ghostty ($FOOT_SIZE)"

# 19. Icon theme must be the grey-folders override (stock default
#     "Yaru-gray" doesn't even exist as a package variant)
ICON_THEME="$(gsettings get org.gnome.desktop.interface icon-theme | tr -d "'")"
[[ "$ICON_THEME" == "Yaru-dark-grey-folders" ]] \
  || err "icon-theme is '$ICON_THEME', expected Yaru-dark-grey-folders"
ICON_THEME_DIR="$HOME/.local/share/icons/Yaru-dark-grey-folders"
ICON_COUNT="$(find "$ICON_THEME_DIR" -name '*.png' 2>/dev/null | wc -l)"
[[ "$ICON_COUNT" -ge 100 ]] \
  || err "$ICON_THEME_DIR has only $ICON_COUNT recolored icons, expected 100+"
ok "Icon theme — Yaru-dark-grey-folders ($ICON_COUNT recolored icons)"

# 20. Bibata-Modern-Ice cursor must actually be installed, not just
#     configured — the package name changed upstream once already
[[ -d "/usr/share/icons/Bibata-Modern-Ice" ]] \
  || err "Bibata-Modern-Ice not installed — run: yay -S --needed bibata-cursor-theme"
CURSOR_THEME="$(gsettings get org.gnome.desktop.interface cursor-theme | tr -d "'")"
[[ "$CURSOR_THEME" == "Bibata-Modern-Ice" ]] \
  || err "cursor-theme is '$CURSOR_THEME', expected Bibata-Modern-Ice"
ok "Cursor theme — Bibata-Modern-Ice (installed and configured)"

# 21. Limine theme-sync hook must be installed and executable
LIMINE_HOOK="$HOME/.config/omarchy/hooks/theme-set.d/limine-theme-sync.sh"
[[ -x "$LIMINE_HOOK" ]] \
  || err "$LIMINE_HOOK missing or not executable — run scripts/02-theme.sh"
ok "Limine theme-sync hook installed"

# 22. Nautilus must be the file manager, not Folio (01-prerequisites.sh swaps
#     them; a future Omarchy update could bring Folio back)
pacman -Q nautilus &>/dev/null \
  || err "nautilus not installed — run scripts/01-prerequisites.sh"
! pacman -Q folio &>/dev/null \
  || err "folio is installed again — run scripts/01-prerequisites.sh to swap it back to nautilus"
FOLDER_APP="$(xdg-mime query default inode/directory)"
[[ "$FOLDER_APP" == "org.gnome.Nautilus.desktop" ]] \
  || err "folders open in '$FOLDER_APP', expected org.gnome.Nautilus.desktop"
ok "Nautilus is the file manager (Folio absent, default for folders)"

# 23. App icons: own icons everywhere, Omarchy's four in theme colors
ICON_SET="$(omarchy-icons-current --id)"
[[ "$ICON_SET" == "themed-omarchy-apps" ]] \
  || err "App icon set is '$ICON_SET', expected themed-omarchy-apps — run scripts/02-theme.sh"
for icon in omacalc omawrite cliamp omarchy-game-vibes; do
  [[ -e "$HOME/.config/omarchy/icons/themed-omarchy-apps/$icon.svg.tpl" ]] \
    || err "themed-omarchy-apps is missing $icon (or its Papercraft template is gone) — run scripts/02-theme.sh"
done
ok "App icon set — themed-omarchy-apps (own icons; Omarchy's four themed)"

# 24. Vivaldi must be the default browser (web apps follow it)
DEFAULT_BROWSER="$(omarchy-cmd-default-browser)"
[[ "$DEFAULT_BROWSER" == "vivaldi-stable.desktop" ]] \
  || err "Default browser is '$DEFAULT_BROWSER', expected vivaldi-stable.desktop — run scripts/10-packages.sh"
ok "Default browser — Vivaldi (web apps open in it too)"

# 25. Omarchy's "Browser" entry must be hidden from the app drawer but kept
BROWSER_ENTRY="$HOME/.local/share/applications/omarchy-browser.desktop"
[[ -f "$BROWSER_ENTRY" ]] \
  || err "$BROWSER_ENTRY missing — clicked links lose their route to the default browser"
grep -q '^NoDisplay=true$' "$BROWSER_ENTRY" \
  || err "$BROWSER_ENTRY not hidden — run scripts/03-desktop-overrides.sh"
ok "Browser entry hidden from app drawer (link routing kept)"

# 26. File picker must be GTK's, not Folio's (Folio is removed, so a Folio
#     picker means every attach/open-file dialog fails silently)
PORTAL_CONF="$HOME/.config/xdg-desktop-portal/hyprland-portals.conf"
grep -q '^org.freedesktop.impl.portal.FileChooser=gtk$' "$PORTAL_CONF" 2>/dev/null \
  || err "File picker in $PORTAL_CONF isn't gtk — attach-file dialogs will fail; run scripts/01-prerequisites.sh"
ok "File picker — GTK (attach-file dialogs work)"

# 27. GTK apps must take their colors from the active theme
GTK_HOOK="$HOME/.config/omarchy/hooks/theme-set.d/gtk-theme-colors.sh"
[[ -x "$GTK_HOOK" ]] \
  || err "$GTK_HOOK missing or not executable — run scripts/02-theme.sh"
for v in 3 4; do
  grep -q '@import url("theme-colors.css")' "$HOME/.config/gtk-$v.0/gtk.css" 2>/dev/null \
    || err "gtk-$v.0/gtk.css doesn't import theme-colors.css — run scripts/08-misc.sh"
  [[ -s "$HOME/.config/gtk-$v.0/theme-colors.css" ]] \
    || err "gtk-$v.0/theme-colors.css missing — run: $GTK_HOOK \"\$(omarchy theme current)\""
done
ok "GTK theme colors — generated for GTK3 + GTK4 and imported"

# 28. Post-update hook must be installed, or update regressions go unnoticed
VERIFY_HOOK="$HOME/.config/omarchy/hooks/post-update.d/verify-personalisation.sh"
[[ -x "$VERIFY_HOOK" ]] \
  || err "$VERIFY_HOOK missing or not executable — run scripts/08-misc.sh"
ok "Post-update verify hook installed"

# 29. Dock pins the real apps and only appears at the bottom edge
DOCK_PINS="$(omarchy dock pinned | paste -sd '|')"
EXPECTED_PINS="org.gnome.Nautilus|vivaldi-stable|foot|omacalc|omawrite|cliamp|Game Vibes"
[[ "$DOCK_PINS" == "$EXPECTED_PINS" ]] \
  || err "Dock pins are '$DOCK_PINS', expected '$EXPECTED_PINS' — run scripts/03-desktop-overrides.sh"
[[ "$(omarchy dock visibility)" == "hidden" ]] \
  || err "Dock visibility is '$(omarchy dock visibility)', expected hidden — run scripts/03-desktop-overrides.sh"
ok "Dock — real apps pinned, appears only at the bottom edge"

echo ""
ok "All checks passed. System is personalised and fully functional."
