#!/usr/bin/env bash
#
# Установка киоска на Repka Pi 4 / ALT Linux.
#
# Что делает:
#   - ставит /usr/local/bin/kiosk и /usr/local/bin/kiosk-client;
#   - создаёт /etc/kiosk/url (если файла ещё нет);
#   - ставит самодостаточную страницу /usr/share/kiosk/index.html;
#   - генерирует /etc/systemd/system/kiosk.service под выбранного пользователя;
#   - по желанию включает автозапуск и сразу запускает службу.
#
# Пользователя и пароль скрипт НЕ создаёт.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

KIOSK_USER="${SUDO_USER:-}"
KIOSK_URL=""
ENABLE=0
START=0

usage() {
    cat <<'EOF'
Использование:
  sudo ./scripts/install-kiosk.sh [--user ИМЯ] [--url URL] [--enable] [--start]

Параметры:
  --user ИМЯ   пользователь, от которого работает киоск (по умолчанию SUDO_USER)
  --url URL    адрес страницы (http://, https:// или file://)
  --enable     включить автозапуск при загрузке
  --start      запустить службу сразу после установки
  -h, --help   показать эту справку

Пример:
  sudo ./scripts/install-kiosk.sh --user kiosk --url https://example.com/board --start
EOF
}

die() {
    echo "Ошибка: $*" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)
            [[ $# -ge 2 ]] || die "после --user нужно имя пользователя"
            KIOSK_USER="$2"
            shift 2
            ;;
        --url)
            [[ $# -ge 2 ]] || die "после --url нужен адрес"
            KIOSK_URL="$2"
            shift 2
            ;;
        --enable)
            ENABLE=1
            shift
            ;;
        --start)
            START=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            die "неизвестный параметр: $1"
            ;;
    esac
done

if [[ "${EUID}" -ne 0 ]]; then
    die "запустите через sudo"
fi

if [[ -z "${KIOSK_USER}" ]]; then
    die "не удалось определить пользователя; укажите --user ИМЯ"
fi

if ! id "${KIOSK_USER}" >/dev/null 2>&1; then
    die "пользователь ${KIOSK_USER} не найден"
fi

for command_name in xinit chromium systemctl sed install; do
    if ! command -v "${command_name}" >/dev/null 2>&1; then
        die "не найдена команда ${command_name}. Установите пакеты xinit и chromium"
    fi
done

if ! command -v getent >/dev/null 2>&1; then
    die "не найдена команда getent"
fi

HOME_DIR="$(getent passwd "${KIOSK_USER}" | cut -d: -f6)"
UID_NUM="$(id -u "${KIOSK_USER}")"
[[ -n "${HOME_DIR}" ]] || die "не удалось определить домашний каталог ${KIOSK_USER}"

if [[ -n "${KIOSK_URL}" ]]; then
    case "${KIOSK_URL}" in
        http://*|https://*|file://*) ;;
        *) die "URL должен начинаться с http://, https:// или file://" ;;
    esac
fi

if ! id -nG "${KIOSK_USER}" | tr ' ' '\n' | grep -qx video; then
    echo "Предупреждение: ${KIOSK_USER} не состоит в группе video." >&2
    echo "  sudo usermod -aG video,audio ${KIOSK_USER}" >&2
fi

for required_file in \
    "${REPO_DIR}/kiosk/kiosk.sh" \
    "${REPO_DIR}/kiosk/kiosk-client.sh" \
    "${REPO_DIR}/kiosk/index.html" \
    "${REPO_DIR}/kiosk/kiosk.service"; do
    [[ -f "${required_file}" ]] || die "не найден ${required_file}"
done

install -d -m 0755 /etc/kiosk /usr/share/kiosk
install -m 0755 "${REPO_DIR}/kiosk/kiosk.sh" /usr/local/bin/kiosk
install -m 0755 "${REPO_DIR}/kiosk/kiosk-client.sh" /usr/local/bin/kiosk-client
install -m 0644 "${REPO_DIR}/kiosk/index.html" /usr/share/kiosk/index.html

CURRENT_URL="$(head -n 1 /etc/kiosk/url 2>/dev/null || true)"
if [[ -z "${CURRENT_URL}" || "${CURRENT_URL}" == *"retro_switchboard_kiosk.html" ]]; then
    # Пустой файл или старая страница из предыдущей версии — переключаем
    # на актуальную. Пользовательский http(s)-адрес не трогаем.
    printf '%s\n' "file:///usr/share/kiosk/index.html" > /etc/kiosk/url
    chmod 0644 /etc/kiosk/url
fi

if [[ -n "${KIOSK_URL}" ]]; then
    printf '%s\n' "${KIOSK_URL}" > /etc/kiosk/url
    chmod 0644 /etc/kiosk/url
fi

TMP_UNIT="$(mktemp)"
trap 'rm -f "${TMP_UNIT}"' EXIT

sed \
    -e "s|^User=.*|User=${KIOSK_USER}|" \
    -e "s|^Environment=HOME=.*|Environment=HOME=${HOME_DIR}|" \
    -e "s|^Environment=XDG_RUNTIME_DIR=.*|Environment=XDG_RUNTIME_DIR=/run/user/${UID_NUM}|" \
    "${REPO_DIR}/kiosk/kiosk.service" > "${TMP_UNIT}"

install -m 0644 "${TMP_UNIT}" /etc/systemd/system/kiosk.service
systemctl daemon-reload

if [[ "${ENABLE}" -eq 1 ]]; then
    systemctl enable kiosk
fi

if [[ "${START}" -eq 1 ]]; then
    systemctl restart kiosk
fi

echo
echo "Готово."
echo "  Пользователь: ${KIOSK_USER}"
echo "  URL:          $(head -n 1 /etc/kiosk/url)"
echo "  Служба:       /etc/systemd/system/kiosk.service"
echo
echo "Запуск:      sudo systemctl start kiosk"
echo "Остановка:   sudo systemctl stop kiosk"
echo "Автозапуск:  sudo systemctl enable kiosk"
