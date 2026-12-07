#!/bin/bash
# Fix Omarchy quattro's app-drawer launch-or-focus bug for apps that declare
# DBusActivatable=true. The drawer launches everything via `gtk-launch
# <id>.desktop`; for an already-running D-Bus-activatable app that sends an
# Activate() call instead of spawning a process, which just re-presents the
# existing window rather than opening a new one — so trying to open a second
# Files/Power-Stats/Disks window from the drawer while one is already open
# silently does nothing (confirmed reproduced on Omarchy quattro).
#
# Fix: user-level .desktop overrides in ~/.local/share/applications/ win over
# the system ones (standard XDG lookup order) with that one line stripped.
# Generated fresh from the current system file each run rather than stored
# statically, so it survives upstream package updates.
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
ok()   { echo -e "  ${GREEN}✓${NC} $1"; }
warn() { echo -e "  ${YELLOW}⚠${NC}  $1"; }

AFFECTED_APPS=(
  org.gnome.Nautilus      # Files
  org.gnome.PowerStats    # Power Statistics
  org.gnome.DiskUtility   # Disks
)

mkdir -p "$HOME/.local/share/applications"

for app in "${AFFECTED_APPS[@]}"; do
  SRC="/usr/share/applications/$app.desktop"
  DEST="$HOME/.local/share/applications/$app.desktop"
  if [[ -f "$SRC" ]]; then
    grep -v '^DBusActivatable=true$' "$SRC" > "$DEST"
    ok "$app.desktop override installed (DBusActivatable stripped)"
  else
    warn "$SRC not found — skipping $app (package not installed?)"
  fi
done

# Hide Omarchy's generic "Browser" entry from the app drawer. It can't be
# deleted: hyprland-mimeapps.list routes clicked links through it to the
# default browser. NoDisplay=true keeps that working while dropping it from
# the drawer (Vivaldi has its own entry). Edited in place rather than stored
# here, so whatever Omarchy ships in the rest of the file is kept.
BROWSER_ENTRY="$HOME/.local/share/applications/omarchy-browser.desktop"
if [[ -f "$BROWSER_ENTRY" ]]; then
  if grep -q '^NoDisplay=' "$BROWSER_ENTRY"; then
    sed -i 's/^NoDisplay=.*/NoDisplay=true/' "$BROWSER_ENTRY"
  else
    sed -i '/^\[Desktop Entry\]/a NoDisplay=true' "$BROWSER_ENTRY"
  fi
  ok "omarchy-browser.desktop hidden from app drawer (link routing kept)"
else
  warn "$BROWSER_ENTRY not found — skipping Browser entry hide"
fi

update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
ok "desktop database updated"

# Dock: the real apps, not Omarchy's wrappers. Its defaults pin
# omarchy-browser and omarchy-terminal, which launch the default browser and
# terminal but carry generic globe/prompt icons, plus folio (removed by
# 01-prerequisites.sh) and omarchy-agent (no desktop entry). Pinning the apps
# themselves shows their own icons. Same order as Omarchy's defaults.
# A pinned app that isn't installed yet just stays out of the dock until it is.
omarchy dock pinned org.gnome.Nautilus vivaldi-stable foot omacalc omawrite cliamp "Game Vibes"
ok "Dock pins: Nautilus, Vivaldi, foot, Calculator, Omawrite, cliamp, Game Vibes"

# Dock only slides up when the pointer reaches the bottom edge, never stays out.
omarchy dock visibility hidden
ok "Dock visibility: hidden until the pointer reaches the bottom edge"
