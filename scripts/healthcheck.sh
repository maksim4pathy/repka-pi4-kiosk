#!/usr/bin/env bash
#
# Быстрая проверка состояния Repka Pi 4 после переноса на eMMC.
# Запускать от обычного пользователя: ./scripts/healthcheck.sh

set -u

FAIL=0

ok()   { printf '  [ ok ] %s\n' "$*"; }
warn() { printf '  [warn] %s\n' "$*"; }
bad()  { printf '  [fail] %s\n' "$*"; FAIL=1; }

echo "Repka Pi 4 — проверка состояния"
echo "================================"

KERNEL="$(uname -r)"
case "${KERNEL}" in
    *repka4*) ok "ядро ${KERNEL}" ;;
    *)        bad "ядро ${KERNEL}: ожидалось ...repka4..." ;;
esac

ROOT_SOURCE="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
case "${ROOT_SOURCE}" in
    /dev/mmcblk2p2) ok "корень ${ROOT_SOURCE} (eMMC)" ;;
    "")             warn "не удалось определить корневой раздел" ;;
    *)              warn "корень ${ROOT_SOURCE}: ожидался /dev/mmcblk2p2" ;;
esac

if command -v systemctl >/dev/null 2>&1; then
    if FAILED_OUTPUT="$(systemctl --failed --no-legend 2>/dev/null)"; then
        if [[ -z "${FAILED_OUTPUT}" ]]; then
            ok "нет упавших systemd-юнитов"
        else
            bad "есть упавшие systemd-юниты:"
            printf '%s\n' "${FAILED_OUTPUT}"
        fi
    else
        warn "не удалось получить список упавших юнитов"
    fi
else
    warn "systemctl не найден"
fi

if command -v ip >/dev/null 2>&1; then
    if ip link show end0 >/dev/null 2>&1; then
        ADDR="$(ip -br addr show end0 2>/dev/null | awk '{print $3}')"
        ok "Ethernet end0: ${ADDR:-без адреса}"
    else
        bad "интерфейс end0 не найден"
    fi
    echo "  --- интерфейсы ---"
    ip -br addr || true
else
    warn "ip не найден"
fi

if command -v curl >/dev/null 2>&1; then
    HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://localhost/ || true)"
    if [[ "${HTTP_CODE}" == "200" ]]; then
        ok "веб-сервер http://localhost/ отвечает 200"
    else
        warn "веб-сервер http://localhost/ вернул ${HTTP_CODE:-ошибку}"
    fi
else
    warn "curl не найден, проверка веб-сервера пропущена"
fi

if command -v systemctl >/dev/null 2>&1; then
    if systemctl is-active --quiet kiosk 2>/dev/null; then
        ok "служба kiosk активна"
    else
        warn "служба kiosk не запущена (это нормально при ручном запуске)"
    fi
    if systemctl is-active --quiet vosk-listener 2>/dev/null; then
        ok "служба vosk-listener активна"
    else
        warn "служба vosk-listener не запущена (голосовой ввод недоступен)"
    fi
fi

echo "  --- диск ---"
df -h / 2>/dev/null || true

if compgen -G "/sys/class/thermal/thermal_zone*" >/dev/null; then
    echo "  --- температура ---"
    for zone in /sys/class/thermal/thermal_zone*; do
        printf '  %s: %s C\n' "$(cat "${zone}/type" 2>/dev/null)" "$(( $(cat "${zone}/temp" 2>/dev/null || echo 0) / 1000 ))"
    done
fi

echo
if [[ "${FAIL}" -eq 1 ]]; then
    echo "Есть критические проблемы — см. отметки [fail]."
    exit 1
fi

echo "Критических проблем не найдено."
