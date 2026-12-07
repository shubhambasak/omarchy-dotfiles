#!/bin/bash
# Set Vantablack theme, install custom backgrounds, keep apps' own icons.
# Uses omarchy commands — never touches ~/.config/omarchy/current/ directly.
set -euo pipefail
REPO_DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

GREEN='\033[0;32m'; NC='\033[0m'
ok() { echo -e "  ${GREEN}✓${NC} $1"; }

# 1. Copy custom Vantablack backgrounds into the user backgrounds dir.
#    omarchy theme bg next and the background selector both read from here.
DEST="$HOME/.config/omarchy/backgrounds/vantablack"
SRC="$REPO_DIR/.config/omarchy/backgrounds/vantablack"

mkdir -p "$DEST"
cp -r "$SRC/." "$DEST/"
ok "Custom Vantablack backgrounds installed ($(ls "$DEST" | wc -l) images)"

# 2. Install the Limine boot-menu theme-sync hook (recolors /boot/limine.conf
#    to match the active Omarchy theme on every `omarchy theme set`).
#    MUST happen before the `omarchy theme set` call below, or the very first
#    theme-set never triggers it (the hook doesn't exist yet at that point).
mkdir -p "$HOME/.config/omarchy/hooks/theme-set.d"
cp "$REPO_DIR/.config/omarchy/hooks/theme-set.d/limine-theme-sync.sh" \
  "$HOME/.config/omarchy/hooks/theme-set.d/limine-theme-sync.sh"
chmod 755 "$HOME/.config/omarchy/hooks/theme-set.d/limine-theme-sync.sh"
ok "Limine theme-sync hook installed"

# 2b. Install the GTK color hook (recolors Nautilus and the GTK file picker
#     from the active theme's palette instead of stock Adwaita grey + blue).
#     Same ordering rule as the Limine hook: before `omarchy theme set`.
cp "$REPO_DIR/.config/omarchy/hooks/theme-set.d/gtk-theme-colors.sh" \
  "$HOME/.config/omarchy/hooks/theme-set.d/gtk-theme-colors.sh"
chmod 755 "$HOME/.config/omarchy/hooks/theme-set.d/gtk-theme-colors.sh"
ok "GTK theme-colors hook installed"

# 3. Set theme via Omarchy's own command.
#    This wires up all symlinks in ~/.config/omarchy/current/ correctly, and
#    now also fires the theme-set hook installed above.
omarchy theme set Vantablack
ok "Theme set to Vantablack via omarchy"

# 4. App icons: every app keeps its own icon, except Omarchy's own four
#    (Calculator, Omawrite, cliamp, Game Vibes), which are drawn in the
#    active theme's colors. Omarchy's full Papercraft set redraws every icon
#    and under Vantablack turns them all black. A set only draws the icons it
#    contains, so this custom set holds just those four, linked to
#    Papercraft's templates so Omarchy's updates to them still come through.
#    Built fresh each run, not stored here. Survives later theme switches.
ICON_SET_DIR="$HOME/.config/omarchy/icons/themed-omarchy-apps"
PAPERCRAFT="${OMARCHY_PATH:-/usr/share/omarchy}/icons/papercraft"
mkdir -p "$ICON_SET_DIR"
for icon in omacalc omawrite cliamp omarchy-game-vibes; do
  ln -sfn "$PAPERCRAFT/$icon.svg.tpl" "$ICON_SET_DIR/$icon.svg.tpl"
done
omarchy icons set themed-omarchy-apps
ok "App icon set: themed-omarchy-apps (own icons; Omarchy's four in theme colors)"
