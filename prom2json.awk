# Reduce node_exporter /metrics text to the widget's JSON shape (cpu as raw
# counters: busy/total seconds; state.sh turns them into % using the last poll).
function lab(s, k,   r) { r = s; if (match(r, k "=\"[^\"]*\"")) { r = substr(r, RSTART + length(k) + 2, RLENGTH - length(k) - 3); gsub(/[^A-Za-z0-9._\/-]/, "", r); return r } return "" }
/^#/ { next }
{ name = $1; val = $NF + 0; base = name; sub(/\{.*/, "", base) }
base == "node_cpu_seconds_total" {
  c = lab(name, "cpu"); m = lab(name, "mode"); cpus[c] = 1; total += val
  if (m == "idle" || m == "iowait") idle += val
}
base == "node_memory_MemTotal_bytes" { mt = val }
base == "node_memory_MemAvailable_bytes" { ma = val }
base == "node_memory_SwapTotal_bytes" { st = val }
base == "node_memory_SwapFree_bytes" { sf = val }
base == "node_load1" { l1 = val } base == "node_load5" { l5 = val } base == "node_load15" { l15 = val }
base == "node_boot_time_seconds" { boot = val }
base == "node_time_seconds" { now = val }
base == "node_uname_info" { host = lab(name, "nodename") }
base == "node_filesystem_size_bytes" || base == "node_filesystem_avail_bytes" {
  fs = lab(name, "fstype"); mp = lab(name, "mountpoint"); dev = lab(name, "device")
  if (fs !~ /^(ext[234]|xfs|btrfs|zfs|f2fs)$/ || mp ~ /^\/(boot|var\/lib\/docker|run|snap)/) next
  if (base ~ /size/) { size[dev] = val; if (!(dev in mnt) || length(mp) < length(mnt[dev])) mnt[dev] = mp } else avail[dev] = val
}
END {
  n = 0; for (c in cpus) n++
  d = ""; k = 0
  for (dv in size) d = d sprintf("%s{\"mount\":\"%s\",\"total\":%.0f,\"used\":%.0f}", (k++ ? "," : ""), mnt[dv], size[dv], size[dv] - avail[dv])
  printf "{\"host\":\"%s\",\"uptime\":%.0f,\"load\":[%.2f,%.2f,%.2f],\"cpus\":%d,\"cpuBusy\":%.2f,\"cpuTotal\":%.2f,", host, (now > 0 ? now : systime()) - boot, l1, l5, l15, n, total - idle, total
  printf "\"mem\":{\"total\":%.0f,\"used\":%.0f},\"swap\":{\"total\":%.0f,\"used\":%.0f},\"disks\":[%s]}\n", mt, mt - ma, st, st - sf, d
}
