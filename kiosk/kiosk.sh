#!/usr/bin/env bash
#
# Запуск киоска: Xorg на tty1 + Chromium во весь экран.
# Устанавливается в /usr/local/bin/kiosk.
#
# Адрес читается из /etc/kiosk/url (одна строка). Если файла нет или он пуст,
# открывается локальная заглушка /usr/share/kiosk/index.html.
#
# Запускать от непривилегированного пользователя, без sudo.

set -euo pipefail

URL_FILE="${KIOSK_URL_FILE:-/etc/kiosk/url}"
FALLBACK_URL="file:///usr/share/kiosk/index.html"

URL="$(head -n 1 "${URL_FILE}" 2>/dev/null | tr -d '\r\n' || true)"
if [[ -z "${URL}" ]]; then
    URL="${FALLBACK_URL}"
fi

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
mkdir -p "${XDG_RUNTIME_DIR}" 2>/dev/null || true
chmod 700 "${XDG_RUNTIME_DIR}" 2>/dev/null || true

exec /usr/bin/xinit /usr/bin/chromium \
    --kiosk \
    --app="${URL}" \
    --noerrdialogs \
    --disable-infobars \
    --no-first-run \
    --disable-session-crashed-bubble \
    --disable-features=Translate \
    --check-for-update-interval=31536000 \
    --user-data-dir="${HOME}/.config/kiosk-chromium" \
    -- :0 vt1 -keeptty -nolisten tcp
