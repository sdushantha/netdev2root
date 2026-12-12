#!/bin/sh
set -e

mkdir -p /run/dbus
chown messagebus:messagebus /run/dbus

# The dbus package postinst can leave a stale pid/socket in the image.
if ! pgrep -x dbus-daemon >/dev/null 2>&1; then
    rm -f /run/dbus/pid /run/dbus/system_bus_socket
fi

# dbus-daemon needs a machine-id in containers without an init system.
if [ ! -s /etc/machine-id ]; then
    dbus-uuidgen > /etc/machine-id
fi

dbus-daemon --system --fork

# Vulnerable daemon: no -x prefix restriction.
wpa_supplicant -u -O "DIR=/run/wpa_supplicant GROUP=netdev" &

# Wait for the D-Bus name to appear.
i=0
while [ "$i" -lt 20 ]; do
    busctl --system status fi.w1.wpa_supplicant1 >/dev/null 2>&1 && break
    i=$((i + 1))
    sleep 0.5
done

if ! busctl --system status fi.w1.wpa_supplicant1 >/dev/null 2>&1; then
    echo "[-] wpa_supplicant failed to start" >&2
    exit 1
fi

# Keep the container alive for "docker compose exec".
exec sleep infinity
