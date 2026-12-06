#!/usr/bin/env bash
# check.sh - проверить, что сервер отвечает и статика отдаётся.
# Использование: scripts/linux/check.sh [--port N]
set -euo pipefail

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
            exit 2
            ;;
    esac
done

base="http://127.0.0.1:$port"
urls=(
    "/"
    "/teachers"
    "/static/css/tokens.css"
    "/static/css/base.css"
    "/static/css/kiosk.css"
    "/static/css/teachers.css"
    "/static/js/config.js"
    "/static/js/api.js"
    "/static/fonts/oranienbaum.woff2"
    "/static/img/crest_blue.png"
)

fail=0
for u in "${urls[@]}"; do
    status="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$base$u" || echo FAIL)"
    if [ "$status" != "200" ]; then
        fail=1
    fi
    printf '%-45s %s\n' "$u" "$status"
done

if [ "$fail" = 0 ]; then
    echo "All OK."
else
    echo "Errors found." >&2
    exit 1
fi
