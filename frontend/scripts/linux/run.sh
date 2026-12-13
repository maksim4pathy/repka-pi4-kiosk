#!/usr/bin/env bash
# run.sh - запустить dev-сервер и открыть страницу в браузере.
# Использование: scripts/linux/run.sh [--port N] [--no-browser]
#
# Запускать можно и из терминала, и двойным кликом (Dolphin).
# При закрытии терминала / Ctrl+C / SIGTERM скрипт гасит весь процесс
# uvicorn вместе с дочерними (--reload создаёт второй процесс).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"

port=8000
open_browser=1

while [ $# -gt 0 ]; do
    case "$1" in
        --port|-p)
            port="${2:?--port требует номер}"
            shift 2
            ;;
        --no-browser)
            open_browser=0
            shift
            ;;
        -h|--help)
            echo "Использование: $0 [--port N] [--no-browser]"
            exit 0
            ;;
        *)
            echo "Неизвестный аргумент: $1" >&2
            echo "Использование: $0 [--port N] [--no-browser]" >&2
            exit 2
            ;;
    esac
done

venv_py="$root/.venv/bin/python"
if [ ! -x "$venv_py" ]; then
    echo "Нет .venv. Сначала запустите scripts/linux/setup.sh" >&2
    exit 1
fi

url="http://127.0.0.1:$port/"

pid_file="$root/.run-uvicorn.pid"

# Прибить группу процессов uvicorn по PID родителя-наблюдателя:
# дети (дочерний uvicorn при --reload) + сам родитель.
kill_group() {
    local pid="$1"
    [ -n "$pid" ] || return 0
    kill -0 "$pid" 2>/dev/null || return 0
    pkill -TERM -P "$pid" 2>/dev/null || true
    kill -TERM "$pid" 2>/dev/null || true
    for _ in $(seq 1 30); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done
    pkill -KILL -P "$pid" 2>/dev/null || true
    kill -KILL "$pid" 2>/dev/null || true
}

# Добить предыдущий экземпляр (например, после закрытия Dolphin без HUP).
# Три источника: pid-файл, порт и «сироты» по имени процесса.
if [ -f "$pid_file" ]; then
    old_pid="$(cat "$pid_file" 2>/dev/null || true)"
    kill_group "$old_pid"
    rm -f "$pid_file"
fi

# Подстраховка: если pid-файла нет/устарел, гасим любой uvicorn на этом порту.
if command -v fuser >/dev/null 2>&1; then
    if fuser -s "${port}/tcp" 2>/dev/null; then
        fuser -k "${port}/tcp" >/dev/null 2>&1 || true
        sleep 0.3
    fi
fi
# И любые «осиротевшие» процессы этого приложения (запущенные из этого venv).
if command -v pgrep >/dev/null 2>&1; then
    pgrep -f "$venv_py -m uvicorn app:app" 2>/dev/null | while read -r p; do
        [ "$p" = "$$" ] && continue
        kill_group "$p"
    done
fi

server_pid=""

# Погасить uvicorn и всех его детей. --reload запускает процесс-наблюдатель
# и дочерний uvicorn, поэтому мало убить только $server_pid.
stop_server() {
    [ -n "$server_pid" ] || { rm -f "$pid_file"; return 0; }
    # Дети родителя-наблюдателя (дочерний uvicorn)
    pkill -TERM -P "$server_pid" 2>/dev/null || true
    kill -TERM "$server_pid" 2>/dev/null || true
    # Дать до 3 секунд на корректное завершение
    for _ in $(seq 1 30); do
        if kill -0 "$server_pid" 2>/dev/null; then
            sleep 0.1
        else
            break
        fi
    done
    pkill -KILL -P "$server_pid" 2>/dev/null || true
    kill -KILL "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
    rm -f "$pid_file"
    server_pid=""
}

# При выходе из любого места скрипта (в т.ч. при закрытии терминала)
trap 'stop_server' EXIT INT TERM HUP

"$venv_py" -m uvicorn app:app --host 127.0.0.1 --port "$port" --reload &
server_pid=$!
echo "$server_pid" > "$pid_file"

# Дождаться ответа сервера, затем открыть браузер.
# Фоновый цикл не должен пережить скрипт: на выходе trap погасит сервер,
# а этот цикл проверяет kill -0 по серверу и завершится сам.
if [ "$open_browser" = 1 ]; then
    (
        for _ in $(seq 1 20); do
            kill -0 "$server_pid" 2>/dev/null || exit 0
            if "$venv_py" - "$url" <<'PY'
import sys, urllib.request
try:
    urllib.request.urlopen(sys.argv[1], timeout=1).read(1)
except Exception:
    sys.exit(1)
PY
            then
                if command -v xdg-open >/dev/null 2>&1; then
                    xdg-open "$url" >/dev/null 2>&1 || true
                fi
                break
            fi
            sleep 0.5
        done
    ) &
fi

echo "Киоск:   $url"
echo "Кабинет: http://127.0.0.1:$port/teachers"
echo "Стоп:    Ctrl+C или закройте это окно"

# Ждём сервер. Если он умер сам — trap на EXIT всё равно отработает.
wait "$server_pid" || true
