#!/usr/bin/env bash
# One JSON snapshot for matrix-agent's local commands (no model involved):
#   cpu %, mem %, cpu temp °C, battery % + state, and the top processes by
#   *current* cpu (top's second sample — ps %cpu is a lifetime average).
set -u

temp=0
for h in /sys/class/hwmon/hwmon*; do
    case "$(<"$h/name")" in
        coretemp|k10temp|zenpower|cpu_thermal|acpitz)
            temp=$(( $(<"$h/temp1_input") / 1000 )); break ;;
    esac
done

bat=-1; bat_state=""
for b in /sys/class/power_supply/BAT*; do
    [[ -r $b/capacity ]] || continue
    bat=$(<"$b/capacity"); bat_state=$(<"$b/status"); break
done

read -r _ mem_total _ < <(grep MemTotal /proc/meminfo)
read -r _ mem_avail _ < <(grep MemAvailable /proc/meminfo)
mem=$(( (mem_total - mem_avail) * 100 / mem_total ))

# top: 2 iterations 0.5 s apart, keep the second block; idle % -> cpu %
top -b -n 2 -d 0.5 -w 512 -o %CPU | awk -v temp="$temp" -v mem="$mem" -v bat="$bat" -v bs="$bat_state" '
    /^top -/ { block++ ; n = 0; next }
    block < 2 { next }
    /^%Cpu/ { for (i = 1; i <= NF; i++) if ($i ~ /^id,?$/) idle = $(i - 1); gsub(",", ".", idle); next }
    /^ *PID/ { head = 1; next }
    head && n < 5 && $9 + 0 > 0 {
        cmd = $12; for (i = 13; i <= NF; i++) cmd = cmd " " $i
        gsub(/["\\]/, "", cmd)
        cpu9 = $9; gsub(",", ".", cpu9); mem10 = $10; gsub(",", ".", mem10)
        procs[n++] = sprintf("{\"pid\":%d,\"user\":\"%s\",\"cpu\":%.1f,\"mem\":%.1f,\"cmd\":\"%s\"}", $1, $2, cpu9, mem10, cmd)
    }
    END {
        printf "{\"cpu\":%d,\"mem\":%d,\"temp\":%d,\"battery\":%d,\"batteryState\":\"%s\",\"top\":[", 100 - idle, mem, temp, bat, bs
        for (i = 0; i < n; i++) printf "%s%s", (i ? "," : ""), procs[i]
        print "]}"
    }'
