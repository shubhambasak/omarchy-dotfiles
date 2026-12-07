#!/bin/bash
# Check the system is a working Omarchy quattro install before we touch anything,
# then install the few packages later scripts depend on (step 7).
set -euo pipefail
REPO_DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; NC='\033[0m'
ok()   { echo -e "  ${GREEN}✓${NC} $1"; }
err()  { echo -e "  ${RED}✗${NC} $1"; exit 1; }
warn() { echo -e "  ${YELLOW}→${NC} $1"; }

# 1. Omarchy must be installed
command -v omarchy >/dev/null 2>&1 \
  || err "omarchy command not found. Run this on an Omarchy install."
ok "omarchy is installed"

# 2. Must be the package-backed quattro layout, not a legacy git-checkout install.
[[ -d "/usr/share/omarchy" ]] \
  || err "/usr/share/omarchy not found. This repo targets Omarchy quattro (package-backed) — run 'omarchy upgrade to quattro' first on legacy installs."
ok "/usr/share/omarchy present (package-backed quattro layout)"

# 3. Theme system must be working
[[ -f "$HOME/.local/state/omarchy/current/theme.name" ]] \
  || err "~/.local/state/omarchy/current/theme.name missing. Run: omarchy reinstall configs"
ok "omarchy theme system intact (current theme: $(cat "$HOME/.local/state/omarchy/current/theme.name"))"

# 4. Hyprland must be running (so hyprctl reload works at the end)
hyprctl version >/dev/null 2>&1 \
  || err "hyprctl not responding. Run this script from inside a Hyprland session."
ok "Hyprland is running"

# 5. Omarchy's own shell (bar/notifications/idle/lock/launcher) must be running —
#    04-hyprland.sh and 05-waybar.sh both call omarchy-toggle/omarchy-shell IPC.
pgrep -f "quickshell -n -p .*/omarchy/shell" >/dev/null 2>&1 \
  || warn "omarchy-shell doesn't appear to be running — idle/lock/panel toggles may no-op until it starts."

# 6. udiskie — warn if missing (disk automount is now an Omarchy default, but
#    only if the package is actually present)
if ! command -v udiskie >/dev/null 2>&1; then
  warn "udiskie not found — install it manually: omarchy pkg add udiskie"
else
  ok "udiskie is installed"
fi

# 7. File manager: Nautilus, not Folio. Omarchy now ships Folio as its Files
#    app and no longer installs Nautilus or yaru-icon-theme, but
#    03-desktop-overrides.sh (Nautilus .desktop override) and 08-misc.sh
#    (Nautilus gsettings, Yaru-dark-grey-folders) both need them in place,
#    and 10-packages.sh only runs at the very end. Folio and Nautilus both
#    ship org.freedesktop.FileManager1.service, so Folio has to go first or
#    pacman refuses the whole transaction on the file conflict.
if pacman -Q folio &>/dev/null; then
  sudo pacman -Rn --noconfirm folio
  ok "folio removed (conflicts with nautilus over the FileManager1 D-Bus service)"
fi
sudo pacman -S --needed --noconfirm nautilus sushi nautilus-python yaru-icon-theme
ok "nautilus, sushi, nautilus-python, yaru-icon-theme installed"

xdg-mime default org.gnome.Nautilus.desktop inode/directory
ok "Nautilus set as default for opening folders"

# 8. File picker: GTK, not Folio's. Omarchy's portal config prefers Folio's
#    own picker for "attach file"/"open file" dialogs (browsers, Gmail,
#    WhatsApp web, etc.). With Folio removed above, every such dialog fails
#    silently ("Backend call failed: The name is not activatable") until the
#    portal is pointed at GTK's picker instead.
PORTAL_CONF="$HOME/.config/xdg-desktop-portal/hyprland-portals.conf"
mkdir -p "$(dirname "$PORTAL_CONF")"
[[ -f "$PORTAL_CONF" ]] \
  || cp "${OMARCHY_PATH:-/usr/share/omarchy}/config/xdg-desktop-portal/hyprland-portals.conf" "$PORTAL_CONF" 2>/dev/null \
  || printf '[preferred]\ndefault=hyprland;gtk\n' >"$PORTAL_CONF"
if grep -q '^org.freedesktop.impl.portal.FileChooser=' "$PORTAL_CONF"; then
  sed -i 's/^org.freedesktop.impl.portal.FileChooser=.*/org.freedesktop.impl.portal.FileChooser=gtk/' "$PORTAL_CONF"
else
  sed -i '/^\[preferred\]/a org.freedesktop.impl.portal.FileChooser=gtk' "$PORTAL_CONF"
fi
# The running portal keeps whichever picker it found at startup.
systemctl --user restart xdg-desktop-portal.service xdg-desktop-portal-gtk.service 2>/dev/null || true
ok "File picker set to GTK (portal restarted)"
