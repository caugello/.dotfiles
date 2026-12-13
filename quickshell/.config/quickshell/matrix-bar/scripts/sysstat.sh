#!/usr/bin/env bash
# Emits one JSON line every 2s for matrix-bar's SysStat:
#   cpu/mem %, cpu temp °C, rx/tx bytes/s, net type + connection name, uptime s.
# Pure bash reads of /proc and /sys; nmcli only every 5th tick.

interval=2

# cpu temp sensor: first hwmon matching a known cpu driver
temp_file=""
for h in /sys/class/hwmon/hwmon*; do
    case "$(<"$h/name")" in
        coretemp|k10temp|zenpower|cpu_thermal|acpitz)
            temp_file="$h/temp1_input"; break ;;
    esac
done

cpu_sample() {
    local _ u n s i w q sq st
    read -r _ u n s i w q sq st _ < /proc/stat
    cpu_idle=$((i + w))
    cpu_total=$((u + n + s + i + w + q + sq + st))
}

net_sample() {
    local iface rx tx rest
    net_rx=0; net_tx=0
    while read -r iface rx _ _ _ _ _ _ _ tx rest; do
        iface=${iface%:}
        [[ $iface == lo || -z $rx || $iface == Inter-* || $iface == face* ]] && continue
        net_rx=$((net_rx + rx)); net_tx=$((net_tx + tx))
    done < <(tail -n +3 /proc/net/dev | sed 's/:/: /')
}

json_escape() { local s=${1//\\/\\\\}; printf '%s' "${s//\"/\\\"}"; }

cpu_sample; prev_idle=$cpu_idle; prev_total=$cpu_total
net_sample; prev_rx=$net_rx; prev_tx=$net_tx
tick=0; net_type=""; net_name=""

while sleep "$interval"; do
    cpu_sample
    dt=$((cpu_total - prev_total)); di=$((cpu_idle - prev_idle))
    cpu=$(( dt > 0 ? (100 * (dt - di)) / dt : 0 ))
    prev_idle=$cpu_idle; prev_total=$cpu_total

    mem_total=0; mem_avail=0
    while read -r k v _; do
        case $k in
            MemTotal:) mem_total=$v ;;
            MemAvailable:) mem_avail=$v; break ;;
        esac
    done < /proc/meminfo
    mem=$(( mem_total > 0 ? (100 * (mem_total - mem_avail)) / mem_total : 0 ))

    temp=0
    [[ -n $temp_file && -r $temp_file ]] && temp=$(( $(<"$temp_file") / 1000 ))

    net_sample
    rx=$(( (net_rx - prev_rx) / interval )); tx=$(( (net_tx - prev_tx) / interval ))
    prev_rx=$net_rx; prev_tx=$net_tx

    if (( tick % 5 == 0 )); then
        net_type=""; net_name=""
        while IFS=: read -r type state conn; do
            [[ $state == connected ]] || continue
            case $type in
                wifi|ethernet) net_type=$type; net_name=$conn; break ;;
            esac
        done < <(nmcli -t -f TYPE,STATE,CONNECTION device 2>/dev/null)
    fi
    tick=$((tick + 1))

    read -r up _ < /proc/uptime; up=${up%.*}

    printf '{"cpu":%d,"mem":%d,"temp":%d,"rx":%d,"tx":%d,"net":"%s","conn":"%s","up":%d}\n' \
        "$cpu" "$mem" "$temp" "$rx" "$tx" "$net_type" "$(json_escape "$net_name")" "$up"
done
