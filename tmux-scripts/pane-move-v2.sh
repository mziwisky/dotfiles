#!/usr/bin/env bash
# pane-move-v2.sh — Cut-and-paste pane relocation for tmux
#
# Install:
#   mkdir -p ~/.tmux/scripts
#   cp pane-move-v2.sh ~/.tmux/scripts/
#   chmod +x ~/.tmux/scripts/pane-move-v2.sh
#   # Add pane-move-v2.tmux.conf to your ~/.tmux.conf, then:
#   tmux source ~/.tmux.conf
#
# Flow:
#   prefix+X  → "cuts" the active pane (it vanishes; a target pane is highlighted)
#   Tab       → cycle target highlight to the next pane
#   S-Tab     → cycle target highlight to the previous pane
#   h/j/k/l   → place the cut pane left/below/above/right of the highlighted target
#   n/p       → switch to next/prev window (pick a target there instead)
#   t         → drop into its own new window
#   Enter     → quick-drop to the right of the current target
#   Escape    → cancel (restore original layout)

set -euo pipefail

ACTION="${1:?Usage: pane-move-v2.sh <enter|cancel|place|navigate|navigate-prev|next-win|prev-win|break|quick-drop>}"

# ── Appearance ────────────────────────────────────────────────
TARGET_BG="#1a2a1a"           # subtle green tint on the insertion target
TARGET_BORDER="fg=#5faf5f"    # green border while in grab mode
GRAB_MSG=" ✂  h/j/k/l=place  Tab=cycle  n/p=window  t=own-win  Esc=undo"

# ── State helpers (persisted as tmux global user options) ─────
get()  { tmux show -gqv "@pm-$1" 2>/dev/null || echo ""; }
put()  { tmux set -g "@pm-$1" "$2"; }
del()  { tmux set -gu "@pm-$1" 2>/dev/null || true; }

cleanup() {
    tmux select-pane -P default 2>/dev/null || true
    tmux set -wu pane-active-border-style 2>/dev/null || true
    del pane; del src-win; del src-layout; del state
}

highlight_target() {
    tmux select-pane -P "bg=${TARGET_BG}"
    tmux set -w pane-active-border-style "${TARGET_BORDER}"
}

unhighlight() {
    tmux select-pane -P default 2>/dev/null || true
    tmux set -wu pane-active-border-style 2>/dev/null || true
}

reenter() {
    tmux switch-client -T pane-move
}

# Verify the grabbed pane still exists somewhere
grabbed_ok() {
    local p; p=$(get pane)
    [ -n "$p" ] && tmux list-panes -a -F '#{pane_id}' | grep -qF "$p"
}

# ── Actions ───────────────────────────────────────────────────
case "$ACTION" in

    # ── Enter grab mode ──────────────────────────────────────
    enter)
        PANE_ID=$(tmux display-message -p '#{pane_id}')
        SRC_WIN=$(tmux display-message -p '#{window_id}')
        SRC_LAYOUT=$(tmux display-message -p '#{window_layout}')
        PANE_COUNT=$(tmux display-message -p '#{window_panes}')

        put pane       "$PANE_ID"
        put src-win    "$SRC_WIN"
        put src-layout "$SRC_LAYOUT"

        if [ "$PANE_COUNT" -gt 1 ]; then
            put state "grabbed"
            # Detach the pane into a hidden temp window; stay on source window
            tmux break-pane -d -s "$PANE_ID" -n "[moving]"
            # Remaining panes reflow; highlight whichever is now active as the target
            highlight_target
            reenter
            tmux display-message "$GRAB_MSG"
        else
            # Only pane — can't do within-window placement. Offer cross-window moves.
            put state "single"
            tmux set -w pane-active-border-style "${TARGET_BORDER}"
            reenter
            tmux display-message " ✂  n/p=move to window  t=own-win  Esc=cancel"
        fi
        ;;

    # ── Cancel / undo ────────────────────────────────────────
    cancel)
        STATE=$(get state)
        GRABBED=$(get pane)
        SRC_WIN=$(get src-win)
        SRC_LAYOUT=$(get src-layout)

        unhighlight

        if [ "$STATE" = "single" ]; then
            cleanup
            tmux display-message "Cancelled."
            exit 0
        fi

        if grabbed_ok; then
            if [ -n "$SRC_WIN" ] && tmux list-windows -a -F '#{window_id}' | grep -qF "$SRC_WIN"; then
                # Source window still exists — rejoin and restore exact layout
                tmux join-pane -s "$GRABBED" -t "$SRC_WIN" 2>/dev/null || true
                tmux select-pane -t "$GRABBED" 2>/dev/null || true
                if [ -n "$SRC_LAYOUT" ]; then
                    tmux select-layout -t "$SRC_WIN" "$SRC_LAYOUT" 2>/dev/null || true
                fi
                tmux select-window -t "$SRC_WIN" 2>/dev/null || true
            else
                # Source window was destroyed; just go to the temp window
                tmux select-window -t "$GRABBED" 2>/dev/null || true
                tmux rename-window "" 2>/dev/null || true
            fi
        fi

        cleanup
        tmux display-message "Restored."
        ;;

    # ── Place: insert grabbed pane relative to target ────────
    place)
        DIR="${2:?place requires direction: h j k l}"
        GRABBED=$(get pane)

        if ! grabbed_ok; then
            cleanup
            tmux display-message "Nothing to place."
            exit 0
        fi

        unhighlight

        # join-pane inserts $GRABBED next to the current (target) pane.
        #   -h  = horizontal split (left ↔ right)   default = vertical (top ↔ bottom)
        #   -b  = before (left / above)              default = after (right / below)
        case "$DIR" in
            h) tmux join-pane -hb -s "$GRABBED" ;;   # LEFT  of target
            j) tmux join-pane     -s "$GRABBED" ;;   # BELOW target
            k) tmux join-pane  -b -s "$GRABBED" ;;   # ABOVE target
            l) tmux join-pane -h  -s "$GRABBED" ;;   # RIGHT of target
        esac

        tmux select-pane -t "$GRABBED" 2>/dev/null || true
        cleanup
        ;;

    # ── Quick-drop (Enter) → place right of target ───────────
    quick-drop)
        GRABBED=$(get pane)
        STATE=$(get state)

        if [ "$STATE" = "single" ]; then
            cleanup
            tmux display-message "Cancelled."
            exit 0
        fi

        if ! grabbed_ok; then
            cleanup
            exit 0
        fi

        unhighlight
        tmux join-pane -h -s "$GRABBED" 2>/dev/null || true
        tmux select-pane -t "$GRABBED" 2>/dev/null || true
        cleanup
        ;;

    # ── Navigate: cycle which pane is the insertion target ───
    navigate)
        unhighlight
        tmux select-pane -t :.+
        highlight_target
        reenter
        ;;

    navigate-prev)
        unhighlight
        tmux select-pane -t :.-
        highlight_target
        reenter
        ;;

    # ── Cross-window: switch windows while holding the pane ──
    next-win|prev-win)
        STATE=$(get state)
        GRABBED=$(get pane)
        [ "$ACTION" = "next-win" ] && DELTA="+1" || DELTA="-1"

        if [ "$STATE" = "single" ]; then
            # Pane was never broken out — use join-pane directly
            unhighlight
            OLD_WIN=$(tmux display-message -p '#{window_id}')

            if tmux join-pane -h -t ":${DELTA}" 2>/dev/null; then
                tmux set -w -t "$OLD_WIN" -u pane-active-border-style 2>/dev/null || true
                # Now in the new window; re-break so the user can pick a target
                put state "grabbed"
                tmux break-pane -d -s "$GRABBED" -n "[moving]"
                highlight_target
                reenter
                WIN=$(tmux display-message -p '#{window_index}:#{window_name}')
                tmux display-message " ✂  → ${WIN} $GRAB_MSG"
            else
                tmux set -w pane-active-border-style "${TARGET_BORDER}"
                reenter
                tmux display-message "No other window"
            fi
            exit 0
        fi

        # Normal grabbed state: hop to another window to pick a target there
        unhighlight

        if tmux select-window -t ":${DELTA}" 2>/dev/null; then
            # Skip the [moving] temp window
            CUR_NAME=$(tmux display-message -p '#{window_name}')
            if [ "$CUR_NAME" = "[moving]" ]; then
                if ! tmux select-window -t ":${DELTA}" 2>/dev/null; then
                    # Only other window is the temp; go back
                    tmux select-window -t ":-${DELTA}" 2>/dev/null || true
                    highlight_target
                    reenter
                    tmux display-message "No other window"
                    exit 0
                fi
            fi
            highlight_target
            reenter
            WIN=$(tmux display-message -p '#{window_index}:#{window_name}')
            tmux display-message " ✂  → ${WIN}  h/j/k/l=place  Tab=cycle  Esc=undo"
        else
            highlight_target
            reenter
            tmux display-message "No other window"
        fi
        ;;

    # ── Break to own window ──────────────────────────────────
    break)
        STATE=$(get state)
        GRABBED=$(get pane)

        unhighlight

        if [ "$STATE" = "single" ]; then
            cleanup
            tmux display-message "Already its own window."
            exit 0
        fi

        if grabbed_ok; then
            # Pane is already in a temp window — just go there and rename
            tmux select-window -t "$GRABBED" 2>/dev/null || true
            tmux rename-window "" 2>/dev/null || true
            WIN=$(tmux display-message -p '#{window_index}')
            cleanup
            tmux display-message "→ window ${WIN}"
        else
            cleanup
        fi
        ;;

    *)
        echo >&2 "Unknown action: $ACTION"
        exit 1
        ;;
esac
