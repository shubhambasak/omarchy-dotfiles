#!/bin/bash
# post-update hook: after every `omarchy update`, run this repo's health checks
# and raise a desktop notification if an update undid a personalisation.
# Installed via: omarchy hook install post-update verify-personalisation.sh
#
# Updates have reverted this setup silently before (Folio swapped back in,
# yaru-icon-theme removed, the file picker pointed at Folio), and the only
# symptom was things quietly not working. Silent on success.
set -uo pipefail

REPO_DIR="${OMARCHY_DOTFILES_DIR:-$HOME/omarchy-dotfiles-repo}"
VERIFY="$REPO_DIR/scripts/09-verify.sh"
[[ -f $VERIFY ]] || exit 0

# The checks query Hyprland, gsettings and the desktop session; outside one
# (an update over SSH) they'd all fail for reasons that aren't regressions.
[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} && -n ${WAYLAND_DISPLAY:-} ]] || exit 0

output=$(bash "$VERIFY" "$REPO_DIR" 2>&1) && exit 0

# 09-verify.sh stops at the first failing check and marks it with ✗.
failed=$(sed 's/\x1b\[[0-9;]*m//g' <<<"$output" | grep -m1 '✗' | sed 's/^[[:space:]]*✗[[:space:]]*//')

omarchy-notification-send -u critical --sticky -g 󰀦 \
  "Update undid a personalisation" \
  "${failed:-09-verify.sh failed}"$'\n\n'"Re-check after fixing: bash $VERIFY"
