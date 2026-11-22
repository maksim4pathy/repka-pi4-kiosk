#!/usr/bin/env bash
#
# Установка локального Vosk-сервиса для киоска.
# Пакеты python3-module-vosk и vosk-model-small-ru должны быть уже установлены
# через apt (см. docs/voice-vosk.md).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

VOSK_USER="${SUDO_USER:-student}"
VOSK_MODEL=""
VOSK_DEVICE=""
VOSK_DEVICE_EXPLICIT=0
VOSK_SECONDS=4
VOSK_PORT=2700

usage() {
    cat <<'EOF'
Использование:
  sudo ./scripts/install-vosk.sh [--user ИМЯ] [--model КАТАЛОГ]
                                 [--device ALSA] [--seconds N] [--port N]

Параметры:
  --user ИМЯ       пользователь, от которого работает сервис (по умолчанию SUDO_USER)
  --model КАТАЛОГ  каталог модели Vosk (иначе ищется автоматически)
  --device ALSA    устройство arecord (по умолчанию USB-микрофон или plughw:0,0)
  --seconds N      длительность записи, 1–10 (по умолчанию 4)
  --port N         HTTP-порт, по умолчанию 2700
  -h, --help       эта справка
EOF
}

die() {
    echo "Ошибка: $*" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)    [[ $# -ge 2 ]] || die "после --user нужно имя"; VOSK_USER="$2"; shift 2 ;;
        --model)   [[ $# -ge 2 ]] || die "после --model нужен путь"; VOSK_MODEL="$2"; shift 2 ;;
        --device)  [[ $# -ge 2 ]] || die "после --device нужно устройство"; VOSK_DEVICE="$2"; VOSK_DEVICE_EXPLICIT=1; shift 2 ;;
        --seconds) [[ $# -ge 2 ]] || die "после --seconds нужно число"; VOSK_SECONDS="$2"; shift 2 ;;
        --port)    [[ $# -ge 2 ]] || die "после --port нужно число"; VOSK_PORT="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "неизвестный параметр: $1" ;;
    esac
done

[[ "${EUID}" -eq 0 ]] || die "запустите через sudo"
id "${VOSK_USER}" >/dev/null 2>&1 || die "пользователь ${VOSK_USER} не найден"

for command_name in python3 arecord systemctl sed install; do
    command -v "${command_name}" >/dev/null 2>&1 \
        || die "не найдена команда ${command_name}"
done

if ! python3 -c "import vosk" >/dev/null 2>&1; then
    die "модуль vosk не установлен. Выполните:
  sudo apt-get update
  sudo apt-get install -y python3-module-vosk vosk-model-small-ru"
fi

if [[ -z "${VOSK_MODEL}" ]]; then
    for candidate in \
        /usr/share/vosk-api/models/vosk-model-small-ru \
        /usr/share/vosk-api/models/vosk-model-small-ru-* \
        /usr/share/vosk*/vosk-model-small-ru* \
        /opt/vosk/vosk-model-small-ru*; do
        if [[ -d "${candidate}" ]]; then
            VOSK_MODEL="${candidate}"
            break
        fi
    done
fi

[[ -n "${VOSK_MODEL}" && -d "${VOSK_MODEL}" ]] \
    || die "не найдена модель vosk-model-small-ru. Укажите --model или установите пакет"

[[ "${VOSK_SECONDS}" =~ ^[0-9]+$ ]] || die "--seconds должен быть числом"
(( VOSK_SECONDS >= 1 && VOSK_SECONDS <= 10 )) || die "--seconds должен быть от 1 до 10"
[[ "${VOSK_PORT}" =~ ^[0-9]+$ ]] || die "--port должен быть числом"
(( VOSK_PORT >= 1024 && VOSK_PORT <= 65535 )) || die "--port должен быть от 1024 до 65535"

if [[ "${VOSK_DEVICE_EXPLICIT}" -eq 0 ]]; then
    if arecord -l 2>/dev/null | grep -q 'Microphone'; then
        VOSK_DEVICE="plughw:CARD=Microphone,DEV=0"
    else
        VOSK_DEVICE="plughw:0,0"
    fi
fi

if ! arecord -l 2>/dev/null | grep -q '^card '; then
    echo "Предупреждение: arecord не видит устройств записи." >&2
    echo "  Проверьте: arecord -l; возможно, микрофон занят или не выбран." >&2
fi

if ! id -nG "${VOSK_USER}" | tr ' ' '\n' | grep -qx audio; then
    echo "Добавляю ${VOSK_USER} в группу audio..."
    usermod -aG audio "${VOSK_USER}"
fi

install -d -m 0755 /etc /usr/local/bin
install -m 0755 "${REPO_DIR}/voice/vosk_listener.py" /usr/local/bin/vosk-listener.py

cat > /etc/vosk-listener.env <<EOF
VOSK_MODEL=${VOSK_MODEL}
VOSK_DEVICE=${VOSK_DEVICE}
VOSK_SECONDS=${VOSK_SECONDS}
VOSK_PORT=${VOSK_PORT}
EOF
chmod 0644 /etc/vosk-listener.env

TMP_UNIT="$(mktemp)"
trap 'rm -f "${TMP_UNIT}"' EXIT
sed -e "s|^User=.*|User=${VOSK_USER}|" \
    "${REPO_DIR}/voice/vosk-listener.service" > "${TMP_UNIT}"
install -m 0644 "${TMP_UNIT}" /etc/systemd/system/vosk-listener.service

systemctl daemon-reload
systemctl enable vosk-listener
systemctl restart vosk-listener

if command -v curl >/dev/null 2>&1; then
    HEALTH_OK=0
    for _ in $(seq 1 30); do
        if curl -fsS --max-time 1 "http://127.0.0.1:${VOSK_PORT}/health" >/dev/null 2>&1; then
            HEALTH_OK=1
            break
        fi
        sleep 0.5
    done
    if [[ "${HEALTH_OK}" -ne 1 ]]; then
        echo "Сервис не ответил на http://127.0.0.1:${VOSK_PORT}/health" >&2
        systemctl --no-pager --full status vosk-listener || true
        journalctl -u vosk-listener -n 40 --no-pager || true
        exit 1
    fi
fi

echo
echo "Готово."
echo "  Пользователь: ${VOSK_USER}"
echo "  Модель:       ${VOSK_MODEL}"
echo "  Устройство:   ${VOSK_DEVICE}"
echo "  HTTP:         http://127.0.0.1:${VOSK_PORT}"
echo
echo "Проверка:"
echo "  curl http://127.0.0.1:${VOSK_PORT}/health"
echo "  curl -X POST http://127.0.0.1:${VOSK_PORT}/listen"
echo "  journalctl -u vosk-listener -n 30 --no-pager"
