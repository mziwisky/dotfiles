#!/usr/bin/env bash
# pane-move.sh — Interactive "grab and move" mode for tmux panes
#
# Install:
#   mkdir -p ~/.tmux/scripts
#   cp pane-move.sh ~/.tmux/scripts/
#   chmod +x ~/.tmux/scripts/pane-move.sh
#   # Add the contents of pane-move.tmux.conf to your ~/.tmux.conf
#   # Then: tmux source ~/.tmux.conf
#
# Usage:  prefix + X  to grab the active pane, then:
#   h/j/k/l  — swap with neighbor in that direction
#   n/p      — move pane to next/prev window
#   t        — break pane into its own new window
#   Enter/Esc — drop pane (exit mode)

set -euo pipefail

ACTION="${1:?Usage: pane-move.sh <enter|exit|swap|next|prev|break>}"

# ── Appearance ────────────────────────────────────────────────
# Tweak these to taste. The background tint is subtle; the border is bright.
GRAB_BG="#2d2000"
GRAB_BORDER="fg=#e0a020,bold"

highlight() {
    tmux select-pane -P "bg=${GRAB_BG}"
    tmux set -w pane-active-border-style "${GRAB_BORDER}"
}

unhighlight() {
    tmux select-pane -P default
    tmux set -wu pane-active-border-style 2>/dev/null || true
}

reenter() {
    tmux switch-client -T pane-move
}

# ── Actions ───────────────────────────────────────────────────
case "$ACTION" in

    enter)
        highlight
        reenter
        tmux display-message " GRAB  h/j/k/l=swap  n/p=window  t=break  Enter/Esc=drop"
        ;;

    exit)
        unhighlight
        tmux display-message "Placed."
        ;;

    swap)
        DIR="${2:?swap requires a direction: L R U D}"
        ORIG=$(tmux display-message -p '#{pane_id}')

        # Try to select the neighbor; silently no-op if none exists
        tmux select-pane "-${DIR}" 2>/dev/null || true
        NEIGHBOR=$(tmux display-message -p '#{pane_id}')

        if [ "$ORIG" != "$NEIGHBOR" ]; then
            # swap-pane exchanges the two panes in the layout tree.
            # Pane IDs follow their content, so $ORIG is now in
            # the neighbor's old position.
            tmux swap-pane -s "$ORIG" -t "$NEIGHBOR"
            tmux select-pane -t "$ORIG"
        fi

        highlight
        reenter
        ;;

    next|prev)
        [ "$ACTION" = "next" ] && TARGET=":+1" || TARGET=":-1"
        OLD_WIN=$(tmux display-message -p '#{window_id}')

        # Clear highlight before the cross-window move
        tmux select-pane -P default

        if tmux join-pane -h -t "$TARGET" 2>/dev/null; then
            # Clean up the amber border we left on the old window
            tmux set -w -t "$OLD_WIN" -u pane-active-border-style 2>/dev/null || true
            highlight
            reenter
            WIN=$(tmux display-message -p '#{window_index}:#{window_name}')
            tmux display-message " GRAB  → ${WIN}  n/p=window  Enter/Esc=drop"
        else
            # join-pane failed (only one window, or last pane in window)
            highlight
            reenter
            tmux display-message "No window in that direction"
        fi
        ;;

    break)
        unhighlight
        tmux break-pane
        WIN=$(tmux display-message -p '#{window_index}:#{window_name}')
        tmux display-message "Pane → new window ${WIN}"
        ;;

    *)
        echo >&2 "Unknown action: $ACTION"
        exit 1
        ;;
esac
