#!/usr/bin/env bash
#
# Атомарно меняет адрес страницы киоска и перезапускает службу, если она активна.

set -euo pipefail

usage() {
    cat <<'EOF'
Использование:
  sudo ./scripts/set-kiosk-url.sh URL

Пример:
  sudo ./scripts/set-kiosk-url.sh "https://example.com/board"
EOF
}

die() {
    echo "Ошибка: $*" >&2
    exit 1
}

if [[ $# -ne 1 ]]; then
    usage >&2
    exit 2
fi

if [[ "${EUID}" -ne 0 ]]; then
    die "запустите через sudo"
fi

URL="$1"

case "${URL}" in
    http://*|https://*|file://*) ;;
    *) die "URL должен начинаться с http://, https:// или file://" ;;
esac

if [[ "${URL}" == *$'\n'* || "${URL}" == *$'\r'* ]]; then
    die "URL не должен содержать перевод строки"
fi

install -d -m 0755 /etc/kiosk

TMP_FILE="$(mktemp /etc/kiosk/url.XXXXXX)"
trap 'rm -f "${TMP_FILE}"' EXIT

printf '%s\n' "${URL}" > "${TMP_FILE}"
chmod 0644 "${TMP_FILE}"
mv "${TMP_FILE}" /etc/kiosk/url

if systemctl is-active --quiet kiosk 2>/dev/null; then
    systemctl restart kiosk
    echo "Адрес обновлён, киоск перезапущен."
else
    echo "Адрес обновлён. Киоск не запущен — изменения применятся при следующем запуске."
fi
