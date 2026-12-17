#!/bin/bash

set -Eeuo pipefail

# Australian METAR Maps
# WS2812B-2020-V6 compatibility installer

VENV="/opt/rpi_metar_au"
PYTHON="$VENV/bin/python"
SERVICE="rpi_metar.service"
BACKUP="/opt/ws281x-original-backup"

# Replace these with your GitHub wheel URL and SHA256
WHEEL_URL="https://raw.githubusercontent.com/thommo17/rpi_metar_au/Main/rpi_metar/ws281x-v6/rpi_ws281x-4.3.4-cp37-cp37m-linux_armv6l.whl"
WHEEL_SHA256="e2c0ff798b792ff9d044554fd8b34d85f448786aa7710b9f21d48fa1d19cd290"

if [ "$EUID" -ne 0 ]; then
    echo "Please run this installer using sudo."
    exit 1
fi

echo "========================================"
echo " Australian METAR Maps"
echo " WS2812B-V6 Compatibility Installer"
echo "========================================"

if [ ! -x "$PYTHON" ]; then
    echo "ERROR: METAR software is not installed."
    exit 1
fi

SITE=$("$PYTHON" -c \
    'import sysconfig; print(sysconfig.get_path("platlib"))')

# Restore the original library if requested
if [ "${1:-}" = "--restore" ]; then
    if [ ! -d "$BACKUP" ]; then
        echo "ERROR: No original library backup found."
        exit 1
    fi

    if ! compgen -G "$BACKUP/_rpi_ws281x*.so" > /dev/null; then
        echo "ERROR: Backup is incomplete."
        exit 1
    fi

    systemctl stop "$SERVICE"
    cp -a "$BACKUP"/_rpi_ws281x*.so "$SITE/"
    systemctl start "$SERVICE"

    echo "Original LED library restored."
    exit 0
fi

# Check compatibility
if ! "$PYTHON" -c \
    'import sys; sys.exit(sys.version_info[:2] != (3, 7))'; then
    echo "ERROR: This wheel requires Python 3.7."
    exit 1
fi

if [ "$(uname -m)" != "armv6l" ]; then
    echo "ERROR: This installer is validated for the Pi Zero W."
    exit 1
fi

if ! systemctl cat "$SERVICE" > /dev/null 2>&1; then
    echo "ERROR: METAR service not found."
    exit 1
fi

if [ "$WHEEL_URL" = "YOUR_GITHUB_RAW_WHEEL_URL" ] ||
   [ "$WHEEL_SHA256" = "YOUR_WHEEL_SHA256" ]; then
    echo "ERROR: Installer download settings not configured."
    exit 1
fi

# Download and verify the modified library
TMP=$(mktemp -d)
WHEEL="$TMP/$(basename "$WHEEL_URL")"
STOPPED=0
INSTALLING=0

cleanup() {
    RESULT=$?
    trap - EXIT

    if [ "$RESULT" -ne 0 ] && [ "$STOPPED" -eq 1 ]; then
        echo "Installation failed."

        if [ "$INSTALLING" -eq 1 ]; then
            echo "Restoring previous LED library..."
            cp -a "$TMP/previous.so" "$CURRENT" || true
        fi

        systemctl start "$SERVICE" || true
    fi

    rm -rf "$TMP"
    exit "$RESULT"
}

trap cleanup EXIT

echo "Downloading V6-compatible library..."

curl --fail --location --silent --show-error \
    "$WHEEL_URL" -o "$WHEEL"

echo "$WHEEL_SHA256  $WHEEL" | sha256sum -c -

# Locate the existing compiled library
CURRENT=$("$PYTHON" -c \
    'import _rpi_ws281x; print(_rpi_ws281x.__file__)')

# Extract the tested replacement
"$PYTHON" -m zipfile -e "$WHEEL" "$TMP/extracted"

PATCHED="$TMP/extracted/$(basename "$CURRENT")"

if [ ! -f "$PATCHED" ]; then
    echo "ERROR: Downloaded library is incompatible."
    exit 1
fi

# Check whether the patch is already installed
if cmp -s "$CURRENT" "$PATCHED"; then
    echo "V6 compatibility patch is already installed."
    exit 0
fi

# Back up the original library only once
mkdir -p "$BACKUP"

if [ ! -f "$BACKUP/$(basename "$CURRENT")" ]; then
    echo "Backing up original library..."
    cp -a "$CURRENT" "$BACKUP/"
fi

cp -a "$CURRENT" "$TMP/previous.so"

echo "Stopping METAR service..."
systemctl stop "$SERVICE"
STOPPED=1

echo "Installing V6 compatibility patch..."
INSTALLING=1

install -m 755 "$PATCHED" "$CURRENT"

echo "Verifying installation..."

cmp "$CURRENT" "$PATCHED"

"$PYTHON" -c \
    'import rpi_ws281x; import _rpi_ws281x; print("Library loaded successfully.")'

echo "Restarting METAR service..."
systemctl start "$SERVICE"

sleep 5

systemctl is-active --quiet "$SERVICE"

STOPPED=0
INSTALLING=0

echo ""
echo "========================================"
echo " Installation successful!"
echo " WS2812B-V6 compatibility enabled."
echo ""
echo " Raspberry Pi will reboot in 10 seconds."
echo " Your SSH connection will disconnect."
echo "========================================"


sleep 10
sync
systemctl reboot