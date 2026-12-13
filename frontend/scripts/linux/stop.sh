#!/usr/bin/env bash
# stop.sh - остановить dev-сервер (uvicorn), как бы он ни был запущен.
# Использование: scripts/linux/stop.sh [--port N]
#
# Погасить сервер, запущенный через run.sh, в том числе после
# закрытия окна Dolphin (когда trap в run.sh не сработал).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"

port=8000

while [ $# -gt 0 ]; do
    case "$1" in
        --port|-p)
            port="${2:?--port требует номер}"
            shift 2
            ;;
        -h|--help)
            echo "Использование: $0 [--port N]"
            exit 0
            ;;
        *)
            echo "Неизвестный аргумент: $1" >&2
            echo "Использование: $0 [--port N]" >&2
            exit 2
            ;;
    esac
done

venv_py="$root/.venv/bin/python"
pid_file="$root/.run-uvicorn.pid"
found=0

kill_group() {
    local pid="$1"
    [ -n "$pid" ] || return 0
    kill -0 "$pid" 2>/dev/null || return 0
    found=1
    pkill -TERM -P "$pid" 2>/dev/null || true
    kill -TERM "$pid" 2>/dev/null || true
    for _ in $(seq 1 30); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done
    pkill -KILL -P "$pid" 2>/dev/null || true
    kill -KILL "$pid" 2>/dev/null || true
}

# 1. По pid-файлу
if [ -f "$pid_file" ]; then
    kill_group "$(cat "$pid_file" 2>/dev/null || true)"
    rm -f "$pid_file"
fi

# 2. По порту
if command -v fuser >/dev/null 2>&1 && fuser -s "${port}/tcp" 2>/dev/null; then
    found=1
    fuser -k "${port}/tcp" >/dev/null 2>&1 || true
fi

# 3. По имени процесса этого venv
if command -v pgrep >/dev/null 2>&1; then
    while read -r p; do
        [ -n "$p" ] || continue
        kill_group "$p"
    done < <(pgrep -f "$venv_py -m uvicorn app:app" 2>/dev/null || true)
fi

if [ "$found" = 1 ]; then
    echo "Сервер остановлен."
else
    echo "Работающий сервер не найден."
fi
