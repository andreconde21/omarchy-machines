# Machines

An Omarchy bar widget that shows the resources of every machine you run: this laptop plus any server exposing a Prometheus [node_exporter](https://github.com/prometheus/node_exporter).

Click the server icon for a card per machine with CPU, RAM, swap and the fullest disk, plus load and uptime. Right click refreshes. The icon turns red with a count when a machine needs attention.

| Colour | Means |
|---|---|
| Accent | Under 75% |
| Amber | 75% or more (a full swap never goes past amber: idle pages in swap are normal) |
| Red | 90% or more on CPU, RAM or disk, or the machine can't be reached |

## Install

```bash
omarchy plugin add https://github.com/andreconde21/omarchy-machines.git --enable --yes
omarchy bar put andreconde.machines --section right
```

Requires `curl` and `jq`.

## Add your machines

List them in `~/.config/omarchy/machines.json` (see `machines.example.json`):

```json
{
  "machines": [
    { "name": "web-1", "url": "http://100.64.0.10:9100/metrics" }
  ]
}
```

The laptop itself is always shown, read straight from `/proc`; it needs no exporter.

Add `"optional": true` to hide a machine while it is unreachable instead of showing it as down, for example a second PC that is often off. An entry named like this machine's hostname (`hostname -s`) is skipped, so the same `machines.json` can be shared between your PCs, each listing all of them:

```json
{ "name": "desktop", "url": "http://100.64.0.20:9100/metrics", "optional": true }
```

On a PC, bind node_exporter to its tailnet IP the same way as on a server (Arch: `pacman -S prometheus-node-exporter`, set `NODE_EXPORTER_ARGS` in `/etc/conf.d/prometheus-node-exporter`).

## Server side

Install node_exporter on each server and bind it to a private address only, such as its Tailscale/Headscale IP, never a public one. It has no authentication.

```bash
# Debian/Ubuntu
apt install prometheus-node-exporter
# /etc/default/prometheus-node-exporter
ARGS="--web.listen-address=100.64.0.10:9100"
systemctl restart prometheus-node-exporter
```

Then restrict port 9100 to your own devices with your tailnet ACL or firewall.

## How it works

- `state.sh` polls every machine in parallel (4 s timeout): every 60 s in the background (setting `interval`), every 5 s while the card is open.
- `prom2json.awk` reduces `/metrics` to the few series the widget needs. CPU % is the delta of `node_cpu_seconds_total` since the previous poll, kept in `$XDG_RUNTIME_DIR`.
- Remote responses are treated as untrusted: size-capped, re-typed through `jq`, strings truncated, and rendered as plain text only.

## License

MIT
