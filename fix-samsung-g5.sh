#!/usr/bin/env bash
# Fix: Samsung Odyssey G5 (LC34G55T / LC34G55TWWPXEN) never wakes from
# display sleep on Linux and needs a power-cord pull to recover.
#
# Cause: the desktop sends DDC/CI (brightness) commands to the monitor while
# it is going into / coming out of standby. The monitor's controller locks up
# (stops answering DDC and even EDID) until it loses power.
#
# Fix: stop all DDC/CI traffic to the monitor.
#   - KWin (Plasma 6): per-output "DDC/CI" setting -> disallow
#   - PowerDevil:      POWERDEVIL_NO_DDCUTIL=1
#   - GNOME/other:     nothing to do unless you installed a DDC brightness
#                      extension / ddcutil service; disable that instead.
#
# Usage: ./fix-samsung-g5.sh [apply|revert|status]
#
# Other G5 sizes may have the same problem. Point the script at yours with
#   G5_EDID_NAME=LC27G55T ./fix-samsung-g5.sh
set -euo pipefail

if [[ ${EUID} -eq 0 ]]; then
    echo "Run this as your normal user, not root: it changes per-user settings." >&2
    exit 1
fi

ENV_FILE="${XDG_CONFIG_HOME:-${HOME}/.config}/environment.d/90-samsung-g5-no-ddc.conf"
EDID_NAME="${G5_EDID_NAME:-LC34G55T}"

find_connector() {
    local c
    for c in /sys/class/drm/card*-*; do
        [[ -r "${c}/edid" ]] || continue
        if grep -aq "${EDID_NAME}" "${c}/edid" 2>/dev/null; then
            basename "${c}" | sed 's/^card[0-9]*-//'
            return 0
        fi
    done
    return 1
}

have_kde() { command -v kscreen-doctor >/dev/null 2>&1; }

apply() {
    if have_kde; then
        local conn
        if conn=$(find_connector); then
            echo "Samsung G5 found on ${conn} -> disallowing DDC/CI in KWin"
            if ! kscreen-doctor "output.${conn}.ddcCi.disallow" >/dev/null; then
                echo "kscreen-doctor could not change the DDC/CI setting." >&2
                echo "Your Plasma version may be too old to have it; update Plasma and retry." >&2
                exit 1
            fi
            # Without DDC/CI, KWin falls back to software dimming and keeps the
            # old brightness %, darkening the picture on top of the monitor's
            # own backlight. Reset it so only the monitor's OSD brightness applies.
            kscreen-doctor "output.${conn}.brightness.100" >/dev/null
        else
            echo "Samsung G5 not detected right now (asleep/unplugged?)."
            echo "Re-run this script once it is on to set the KWin option."
        fi
    fi

    mkdir -p "$(dirname "${ENV_FILE}")"
    cat > "${ENV_FILE}" <<'EOF'
# Samsung Odyssey G5 (LC34G55T) locks up when it receives DDC/CI traffic
# around standby, and only recovers after a power-cord pull.
# Stop PowerDevil from talking DDC/CI to monitors.
POWERDEVIL_NO_DDCUTIL=1
EOF
    echo "Wrote ${ENV_FILE}"

    if systemctl --user cat plasma-powerdevil.service >/dev/null 2>&1; then
        systemctl --user set-environment POWERDEVIL_NO_DDCUTIL=1
        systemctl --user try-restart plasma-powerdevil.service
        echo "PowerDevil will no longer use DDC/CI (restarted if running)"
    fi
    status
}

revert() {
    if have_kde; then
        local conn
        if conn=$(find_connector); then
            kscreen-doctor "output.${conn}.ddcCi.allow" >/dev/null
            echo "Re-allowed DDC/CI on ${conn}"
        fi
    fi
    rm -f "${ENV_FILE}"
    if systemctl --user cat plasma-powerdevil.service >/dev/null 2>&1; then
        systemctl --user unset-environment POWERDEVIL_NO_DDCUTIL
        systemctl --user try-restart plasma-powerdevil.service
    fi
    echo "Reverted."
}

status() {
    echo "--- status"
    if have_kde; then
        kscreen-doctor -o 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^Output:|DDC/CI' || true
    fi
    if [[ -f "${ENV_FILE}" ]]; then
        echo "PowerDevil DDC/CI: disabled (${ENV_FILE})"
    else
        echo "PowerDevil DDC/CI: enabled"
    fi
}

case "${1:-apply}" in
    apply) apply ;;
    revert) revert ;;
    status) status ;;
    *) echo "usage: $0 [apply|revert|status]" >&2; exit 2 ;;
esac
