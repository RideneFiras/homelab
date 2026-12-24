#!/bin/sh
# /usr/local/sbin/net-watchdog, run every minute by a systemd timer.
# Resets the wired network if the default gateway stops answering.
IF="${IF:-enp1s0}"
GW=$(ip -4 route show default dev "$IF" 2>/dev/null | awk '{print $3; exit}')
[ -n "$GW" ] && ping -c 3 -W 2 "$GW" >/dev/null 2>&1 && exit 0
logger -t net-watchdog "gateway unreachable (gw='${GW:-none}'), resetting $IF"
ip link set "$IF" down; sleep 2; ip link set "$IF" up; sleep 3
systemctl restart networking

# Units:
# /etc/systemd/system/net-watchdog.service  -> [Service] Type=oneshot, ExecStart=/usr/local/sbin/net-watchdog
# /etc/systemd/system/net-watchdog.timer    -> [Timer] OnBootSec=2min, OnUnitActiveSec=1min ; [Install] WantedBy=timers.target
