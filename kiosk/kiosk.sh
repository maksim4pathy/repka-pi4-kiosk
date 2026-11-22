#!/usr/bin/env bash
#
# Запуск киоска: Xorg на tty1 + Chromium во весь экран.
# Устанавливается в /usr/local/bin/kiosk.
#
# Запускать от непривилегированного пользователя, без sudo.

set -euo pipefail

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
mkdir -p "${XDG_RUNTIME_DIR}" 2>/dev/null || true
chmod 700 "${XDG_RUNTIME_DIR}" 2>/dev/null || true

CLIENT="/usr/local/bin/kiosk-client"
if [[ ! -x "${CLIENT}" ]]; then
    SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    CLIENT="${SCRIPT_DIR}/kiosk-client.sh"
fi

exec /usr/bin/xinit "${CLIENT}" -- :0 vt1 -keeptty -nolisten tcp
