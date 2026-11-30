#!/usr/bin/env bash
# sway-focus-or-ws.sh down|up
# Niri-style focus-window-or-workspace-down/up: move focus within the
# workspace, or switch to the neighbouring workspace on the same output when
# already at the edge. Stops at the first/last workspace instead of wrapping.
dir=$1
fid() { swaymsg -t get_tree | jq '.. | objects | select(.focused? == true) | .id'; }
fws() { swaymsg -t get_workspaces | jq -r '.[] | select(.focused).name'; }

# Neighbouring workspace on the focused output, in Sway's own order; no-op at the ends.
go_ws() {
  local target
  target=$(swaymsg -t get_workspaces | jq -r --arg d "$dir" '
    (map(select(.focused))[0].output) as $o
    | map(select(.output == $o)) as $ws
    | ($ws | map(.focused) | index(true)) as $i
    | (if $d == "down" then $i + 1 else $i - 1 end) as $j
    | if $j >= 0 and $j < ($ws | length) then $ws[$j].name else empty end')
  [[ -n $target ]] && swaymsg -q workspace "$target"
}

id0=$(fid); ws0=$(fws)
swaymsg -q focus "$dir"
if [[ $(fws) != "$ws0" ]]; then          # jumped to another monitor: undo
  swaymsg -q workspace "$ws0"; go_ws
elif [[ $(fid) == "$id0" ]]; then        # already at the edge: change workspace
  go_ws
fi
