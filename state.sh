#!/usr/bin/env bash
# Collect every machine's snapshot into one JSON array for the widget.
# Machines come from ~/.config/omarchy/machines.json:
#   {"machines":[{"name":"web-1","url":"http://100.64.0.10:9100/metrics"}, ...]}
# "optional": true hides a machine while it is unreachable (e.g. another PC that
# is off). An entry whose name is this machine's hostname is skipped, since this
# machine is already read locally, so one shared list works on every PC.
# Remotes are prometheus node_exporter endpoints (tailnet-only); this laptop is
# read locally. CPU % comes from counter deltas against the previous poll,
# kept in $XDG_RUNTIME_DIR. Remote data is untrusted: size-capped, re-shaped
# through jq with forced types and truncated strings.
set -uo pipefail
dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
config="${MACHINES_CONFIG:-$HOME/.config/omarchy/machines.json}"
cache="${XDG_RUNTIME_DIR:-/tmp}/omarchy-machines"; mkdir -p "$cache"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

shape='def n: (tonumber? // 0); def s: (tostring | .[0:40]);
  {ok:true, name:$name, host:(.host|s), uptime:(.uptime|n), cpus:(.cpus|n), cpu:(.cpu|n),
   load:[(.load // [])[0:3][] | n],
   mem:{total:(.mem.total|n), used:(.mem.used|n)},
   swap:{total:(.swap.total|n), used:(.swap.used|n)},
   disks:[(.disks // [])[0:6][] | {mount:(.mount|s), total:(.total|n), used:(.used|n)}]}'
down() { jq -cn --arg name "$1" --arg e "$2" '{ok:false,name:$name,error:$e}'; }

self="$(hostname -s)"
"$dir/local-stats" | jq -c --arg name "$self" "$shape" > "$tmp/000" 2>/dev/null \
  || down "$self" "local read failed" > "$tmp/000"

i=0
if [[ -r "$config" ]]; then
  while IFS=$'\t' read -r name url optional; do
    [[ "$name" == "$self" ]] && continue
    i=$((i+1)); f="$tmp/$(printf %03d $i)"; key="$cache/$(printf %s "$name" | tr -c 'A-Za-z0-9._-' _)"
    [[ "$url" =~ ^https?://[A-Za-z0-9.:_-]+(/[A-Za-z0-9._/-]*)?$ ]] || { down "$name" "bad url" > "$f"; continue; }
    (
      raw="$(curl -fsS --max-time 4 --max-filesize 4194304 "$url" 2>/dev/null | head -c 4194304 \
             | grep -E '^node_(cpu_seconds_total|memory_(MemTotal|MemAvailable|SwapTotal|SwapFree)_bytes|load(1|5|15)|boot_time_seconds|time_seconds|uname_info|filesystem_(size|avail)_bytes)[{ ]' \
             | awk -f "$dir/prom2json.awk")"
      prev="$(cat "$key" 2>/dev/null || echo '{}')"
      printf %s "$raw" | jq -c --argjson prev "$prev" '
          . as $c | ($c.cpuTotal - ($prev.cpuTotal // 0)) as $dt
          | .cpu = (if ($prev.cpuTotal // 0) > 0 and $dt > 0 then (100 * ($c.cpuBusy - $prev.cpuBusy) / $dt) else 0 end)' \
        > "$tmp/r$i" 2>/dev/null && jq -e '.mem.total > 0' "$tmp/r$i" >/dev/null 2>&1 \
        && jq -c '{cpuBusy, cpuTotal}' "$tmp/r$i" > "$key" \
        && jq -c --arg name "$name" "$shape" "$tmp/r$i" > "$f" \
        || { [[ "$optional" == true ]] && : > "$f" || down "$name" "unreachable" > "$f"; }
      rm -f "$tmp/r$i"
    ) &
  done < <(jq -r '.machines[]? | [(.name // "?" | tostring | .[0:30]), (.url // "" | tostring), (.optional == true | tostring)] | @tsv' "$config" 2>/dev/null)
  wait
fi
cat "$tmp"/[0-9]* | jq -sc '.'
