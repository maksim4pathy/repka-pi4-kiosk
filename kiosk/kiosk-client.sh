#!/usr/bin/env bash
#
# Клиент X-сессии: запускает Chromium во весь текущий экран.
# Вызывается из /usr/local/bin/kiosk уже после старта Xorg.
#
# Зачем нужен отдельный клиент: без оконного менеджера Chromium не всегда
# получает размер экрана от X11, и окно может открыться меньше экрана.
# Здесь размер берётся у xrandr и передаётся Chromium явно.

set -euo pipefail

URL_FILE="${KIOSK_URL_FILE:-/etc/kiosk/url}"
FALLBACK_URL="file:///usr/share/kiosk/index.html"

URL="$(head -n 1 "${URL_FILE}" 2>/dev/null | tr -d '\r\n' || true)"
if [[ -z "${URL}" ]]; then
    URL="${FALLBACK_URL}"
fi

SCREEN=""
if command -v xrandr >/dev/null 2>&1; then
    SCREEN="$(xrandr --current 2>/dev/null \
        | sed -n 's/.*current \([0-9][0-9]*\) x \([0-9][0-9]*\).*/\1x\2/p' \
        | head -n 1)"
fi
if [[ -z "${SCREEN}" ]] && command -v xdpyinfo >/dev/null 2>&1; then
    SCREEN="$(xdpyinfo 2>/dev/null | awk '/dimensions:/ {print $2; exit}')"
fi

CHROMIUM_ARGS=(
    --kiosk
    --app="${URL}"
    --force-device-scale-factor=1
    --window-position=0,0
    --noerrdialogs
    --disable-infobars
    --no-first-run
    --disable-session-crashed-bubble
    --disable-features=Translate
    --check-for-update-interval=31536000
    --user-data-dir="${HOME}/.config/kiosk-chromium"
)

if [[ "${SCREEN}" =~ ^([0-9]+)x([0-9]+)$ ]]; then
    CHROMIUM_ARGS+=(--window-size="${BASH_REMATCH[1]},${BASH_REMATCH[2]}")
fi

echo "kiosk-client: screen=${SCREEN:-unknown}, url=${URL}"

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
mkdir -p "${XDG_RUNTIME_DIR}" 2>/dev/null || true
chmod 700 "${XDG_RUNTIME_DIR}" 2>/dev/null || true

exec /usr/bin/chromium "${CHROMIUM_ARGS[@]}"
