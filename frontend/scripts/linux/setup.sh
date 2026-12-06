#!/usr/bin/env bash
# setup.sh - первый запуск на новом устройстве.
# Проверяет Python, создаёт .venv, ставит зависимости.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"

echo "== Python =="
python=""
if command -v python3 >/dev/null 2>&1; then
    python="$(command -v python3)"
elif command -v python >/dev/null 2>&1; then
    python="$(command -v python)"
fi
if [ -z "$python" ]; then
    echo "Python не найден. Установите Python 3.11+ и повторите." >&2
    exit 1
fi
if ! "$python" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)'; then
    echo "Нужен Python 3.11+, найден $("$python" --version 2>&1)." >&2
    exit 1
fi
echo "Python: $("$python" --version 2>&1)"

echo "== venv =="
venv_py="$root/.venv/bin/python"
if [ ! -x "$venv_py" ]; then
    "$python" -m venv .venv
fi

echo "== Зависимости =="
"$venv_py" -m pip install --upgrade pip
"$venv_py" -m pip install -r requirements.txt

echo "Готово. Запуск: scripts/linux/run.sh"
